import AVFoundation
import AVKit
import AuthenticationServices
import Flutter
import Photos
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ application: UIApplication,
    configurationForConnecting connectingSceneSession: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    if #unavailable(iOS 27.0), connectingSceneSession.role.rawValue.contains("ExternalDisplay") {
      let config = UISceneConfiguration(name: "External Display", sessionRole: connectingSceneSession.role)
      config.delegateClass = ExternalSceneDelegate.self
      return config
    }
    let activity = options.userActivities.first { $0.activityType == OrbitWindow.activityType }
    OrbitWindow.pending = (connectingSceneSession, activity?.userInfo?["gameId"] as? String)
    return UISceneConfiguration(name: "flutter", sessionRole: connectingSceneSession.role)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "OrbitNative") {
      let pending = OrbitWindow.pending
      OrbitWindow.pending = (nil, nil)
      OrbitWindow.register(messenger: registrar.messenger(), session: pending.0, gameId: pending.1)
      OrbitHandoff.register(registrar: registrar, main: pending.1 == nil)
      OrbitHinge.register(registrar: registrar)
      registrar.register(GlassPanelFactory(messenger: registrar.messenger()), withId: "orbit/glass_panel")
      registrar.register(GlassKeyFactory(messenger: registrar.messenger()), withId: "orbit/glass_key")
      OrbitAuth.register(registrar: registrar)
      OrbitPdf.register(messenger: registrar.messenger())
      AppIcons.register(messenger: registrar.messenger())
      PhotoSaver.register(messenger: registrar.messenger())
      ClipWriter.register(messenger: registrar.messenger())
      LinkFinder.register(messenger: registrar.messenger())
      if pending.1 == nil {
        ExternalDisplay.shared.register(messenger: registrar.messenger())
        HomeShortcuts.shared.register(messenger: registrar.messenger())
        OrbitLinks.shared.register(messenger: registrar.messenger())
        SyncFolder.shared.register(messenger: registrar.messenger())
      }
      FlutterMethodChannel(name: "orbit/pasteboard", binaryMessenger: registrar.messenger())
        .setMethodCallHandler { call, result in
          guard call.method == "image" else { return result(FlutterMethodNotImplemented) }
          guard let png = UIPasteboard.general.image?.pngData() else { return result(nil) }
          result(FlutterStandardTypedData(bytes: png))
        }
      var task = UIBackgroundTaskIdentifier.invalid
      FlutterMethodChannel(name: "orbit/background", binaryMessenger: registrar.messenger())
        .setMethodCallHandler { call, result in
          switch call.method {
          case "begin":
            if task == .invalid {
              task = UIApplication.shared.beginBackgroundTask(withName: "Online Play") {
                UIApplication.shared.endBackgroundTask(task)
                task = .invalid
              }
            }
            result(UIApplication.shared.backgroundTimeRemaining)
          case "end":
            if task != .invalid {
              UIApplication.shared.endBackgroundTask(task)
              task = .invalid
            }
            result(nil)
          default:
            result(FlutterMethodNotImplemented)
          }
        }
    }
  }
}

final class OrbitWindow {
  static let activityType = "com.mxt.retroGameEmulator.play"
  static var pending: (UISceneSession?, String?) = (nil, nil)
  private static var all: [OrbitWindow] = []

  weak var session: UISceneSession?
  let gameId: String?
  var cores: Set<String> = []

  private init(session: UISceneSession?, gameId: String?) {
    self.session = session
    self.gameId = gameId
  }

  static func register(messenger: FlutterBinaryMessenger, session: UISceneSession?, gameId: String?) {
    let window = OrbitWindow(session: session, gameId: gameId)
    all.append(window)
    let channel = FlutterMethodChannel(name: "orbit/window", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "info":
        result(["supported": UIApplication.shared.supportsMultipleScenes, "gameId": window.gameId as Any,
                "windows": UIApplication.shared.connectedScenes.count])
      case "open":
        guard let args = call.arguments as? [String: Any], let id = args["gameId"] as? String else {
          return result(nil)
        }
        let activity = NSUserActivity(activityType: activityType)
        activity.title = args["title"] as? String
        activity.userInfo = ["gameId": id]
        UIApplication.shared.requestSceneSessionActivation(nil, userActivity: activity, options: nil) { error in
          NSLog("Retrova: new window failed: \(error)")
        }
        result(nil)
      case "close":
        if let session = window.session {
          UIApplication.shared.requestSceneSessionDestruction(session, options: nil)
        }
        result(nil)
      case "claim":
        let core = call.arguments as? String ?? ""
        let busy = all.contains { $0 !== window && $0.cores.contains(core) }
        if !busy { window.cores.insert(core) }
        result(!busy)
      case "release":
        window.cores.remove(call.arguments as? String ?? "")
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  static func closed(_ session: UISceneSession) {
    all.removeAll { $0.session == nil || $0.session === session }
  }
}

final class OrbitHandoff: NSObject, NSUserActivityDelegate {
  static let activityType = "com.mxt.retroGameEmulator.continue"
  private(set) static var main: OrbitHandoff?
  private static var pending: [String: Any]?

  private let channel: FlutterMethodChannel
  private weak var viewController: UIViewController?
  private var activity: NSUserActivity?

  private init(channel: FlutterMethodChannel, viewController: UIViewController?) {
    self.channel = channel
    self.viewController = viewController
  }

  static func register(registrar: FlutterPluginRegistrar, main isMain: Bool) {
    let channel = FlutterMethodChannel(name: "orbit/handoff", binaryMessenger: registrar.messenger())
    let handoff = OrbitHandoff(channel: channel, viewController: registrar.viewController)
    if isMain { main = handoff }
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "advertise":
        guard let args = call.arguments as? [String: Any], let key = args["key"] as? String else { return result(nil) }
        handoff.advertise(key: key, name: args["name"] as? String ?? "Game")
        result(nil)
      case "stop":
        handoff.activity?.invalidate()
        handoff.activity = nil
        result(nil)
      case "pending":
        result(pending)
        pending = nil
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func advertise(key: String, name: String) {
    activity?.invalidate()
    let a = NSUserActivity(activityType: Self.activityType)
    a.title = name
    a.userInfo = ["key": key, "name": name]
    a.isEligibleForHandoff = true
    a.supportsContinuationStreams = true
    a.delegate = self
    activity = a
    viewController?.userActivity = a
    a.becomeCurrent()
  }

  func userActivity(_ userActivity: NSUserActivity, didReceive inputStream: InputStream, outputStream: OutputStream) {
    DispatchQueue.main.async {
      self.channel.invokeMethod("snapshot", arguments: nil) { reply in
        let data = (reply as? FlutterStandardTypedData)?.data ?? Data()
        DispatchQueue.global(qos: .userInitiated).async {
          inputStream.open()
          outputStream.open()
          var length = UInt32(data.count).bigEndian
          let header = Data(bytes: &length, count: 4)
          Self.write(header + data, to: outputStream)
          outputStream.close()
          inputStream.close()
        }
      }
    }
  }

  private static func write(_ data: Data, to stream: OutputStream) {
    data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
      guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return }
      var sent = 0
      let deadline = Date().addingTimeInterval(20)
      while sent < data.count && Date() < deadline {
        let n = stream.write(base + sent, maxLength: data.count - sent)
        if n < 0 { return }
        if n == 0 { Thread.sleep(forTimeInterval: 0.01) }
        sent += n
      }
    }
  }

  private static func readAll(_ stream: InputStream) -> Data {
    stream.open()
    defer { stream.close() }
    var out = Data()
    var buffer = [UInt8](repeating: 0, count: 64 * 1024)
    let deadline = Date().addingTimeInterval(20)
    while Date() < deadline {
      if out.count >= 4 {
        let length = out.prefix(4).withUnsafeBytes { Int(UInt32(bigEndian: $0.loadUnaligned(as: UInt32.self))) }
        if out.count >= 4 + length { return out.subdata(in: 4..<(4 + length)) }
      }
      if stream.streamStatus == .atEnd || stream.streamStatus == .error { break }
      let n = stream.read(&buffer, maxLength: buffer.count)
      if n > 0 { out.append(buffer, count: n) } else { Thread.sleep(forTimeInterval: 0.01) }
    }
    return out.count > 4 ? out.subdata(in: 4..<out.count) : Data()
  }

  static func continueActivity(_ activity: NSUserActivity) -> Bool {
    guard activity.activityType == activityType, let info = activity.userInfo,
          let key = info["key"] as? String else { return false }
    let name = info["name"] as? String ?? "Game"
    activity.getContinuationStreams { input, output, _ in
      var state = Data()
      if let input, let output {
        output.open()
        state = readAll(input)
        output.close()
      }
      let args: [String: Any] = ["key": key, "name": name, "state": FlutterStandardTypedData(bytes: state)]
      DispatchQueue.main.async {
        guard let main else { pending = args; return }
        main.channel.invokeMethod("continue", arguments: args) { reply in
          if reply is FlutterError || (reply as? NSObject) === FlutterMethodNotImplemented { pending = args }
        }
      }
    }
    return true
  }
}

enum OrbitPdf {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "orbit/pdf", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "render",
            let args = call.arguments as? [String: Any],
            let path = args["path"] as? String,
            let out = args["out"] as? String,
            let width = args["width"] as? Double,
            let height = args["height"] as? Double
      else { return result(FlutterMethodNotImplemented) }
      DispatchQueue.global(qos: .userInitiated).async {
        let ok = render(path: path, out: out, size: CGSize(width: width, height: height))
        DispatchQueue.main.async { result(ok) }
      }
    }
  }

  static func render(path: String, out: String, size: CGSize) -> Bool {
    guard size.width > 0, size.height > 0,
          let doc = CGPDFDocument(URL(fileURLWithPath: path) as CFURL),
          let page = doc.page(at: 1)
    else { return false }
    let box = page.getBoxRect(.mediaBox)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = false
    let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
      let cg = ctx.cgContext
      cg.translateBy(x: 0, y: size.height)
      cg.scaleBy(x: size.width / box.width, y: -size.height / box.height)
      cg.translateBy(x: -box.minX, y: -box.minY)
      cg.drawPDFPage(page)
    }
    guard let data = image.pngData() else { return false }
    return (try? data.write(to: URL(fileURLWithPath: out))) != nil
  }
}

final class HomeShortcuts {
  static let shared = HomeShortcuts()
  static let type = "com.mxt.retroGameEmulator.play"

  private var channel: FlutterMethodChannel?
  private var pending: String?

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "orbit/shortcuts", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "set":
        let games = call.arguments as? [[String: String]] ?? []
        UIApplication.shared.shortcutItems = games.compactMap { g in
          guard let id = g["id"], let title = g["title"] else { return nil }
          return UIApplicationShortcutItem(
            type: HomeShortcuts.type, localizedTitle: title, localizedSubtitle: g["subtitle"],
            icon: UIApplicationShortcutIcon(systemImageName: "gamecontroller.fill"),
            userInfo: ["id": id as NSString])
        }
        result(nil)
      case "pending":
        result(self?.pending)
        self?.pending = nil
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  @discardableResult
  func handle(_ item: UIApplicationShortcutItem) -> Bool {
    guard item.type == HomeShortcuts.type, let id = item.userInfo?["id"] as? String else { return false }
    if let channel {
      channel.invokeMethod("open", arguments: id)
    }
    pending = id
    return true
  }
}

enum AppIcons {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "orbit/icon", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "set":
        let name = call.arguments as? String
        guard UIApplication.shared.supportsAlternateIcons else { return result(false) }
        UIApplication.shared.setAlternateIconName(name.map { "AppIcon-\($0)" }) { error in
          result(error == nil)
        }
      case "current":
        result(UIApplication.shared.alternateIconName?.replacingOccurrences(of: "AppIcon-", with: ""))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

enum PhotoSaver {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "orbit/photos", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "save", let a = call.arguments as? [String: Any],
            let path = a["path"] as? String
      else { return result(FlutterMethodNotImplemented) }
      let album = a["album"] as? String
      let level: PHAccessLevel = album == nil ? .addOnly : .readWrite
      PHPhotoLibrary.requestAuthorization(for: level) { status in
        guard status == .authorized || status == .limited else {
          return DispatchQueue.main.async { result(false) }
        }
        save(url: URL(fileURLWithPath: path), album: status == .authorized ? album : nil) { ok in
          DispatchQueue.main.async { result(ok) }
        }
      }
    }
  }

  private static func save(url: URL, album: String?, done: @escaping (Bool) -> Void) {
    var collection: PHAssetCollection?
    if let album {
      let options = PHFetchOptions()
      options.predicate = NSPredicate(format: "title = %@", album)
      collection = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: options).firstObject
    }
    PHPhotoLibrary.shared().performChanges({
      let video = ["mp4", "mov", "m4v"].contains(url.pathExtension.lowercased())
      let created = video
        ? PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
        : PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
      guard let asset = created?.placeholderForCreatedAsset else { return }
      guard let album else { return }
      let request: PHAssetCollectionChangeRequest?
      if let collection {
        request = PHAssetCollectionChangeRequest(for: collection)
      } else {
        request = PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: album)
      }
      request?.addAssets([asset] as NSArray)
    }) { ok, _ in done(ok) }
  }
}

final class OrbitLinks {
  static let shared = OrbitLinks()
  private var channel: FlutterMethodChannel?
  private var pending: [String] = []

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "orbit/links", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pending" else { return result(FlutterMethodNotImplemented) }
      result(self?.pending ?? [])
      self?.pending.removeAll()
    }
    self.channel = channel
  }

  @discardableResult
  func handle(_ url: URL) -> Bool {
    let hosts: Set<String> = ["gameinfo", "challenge", "skin", "link"]
    guard url.scheme?.lowercased() == "retrova", hosts.contains(url.host?.lowercased() ?? "") else { return false }
    if let channel {
      channel.invokeMethod("open", arguments: url.absoluteString)
    } else {
      pending.append(url.absoluteString)
    }
    return true
  }
}

final class SyncFolder: NSObject, UIDocumentPickerDelegate {
  static let shared = SyncFolder()
  private var pickResult: FlutterResult?
  private var open: URL?

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "orbit/folder", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "pick": self.pick(result)
      case "open": self.open(bookmark: call.arguments as? String, result)
      case "prepare":
        let path = call.arguments as? String ?? ""
        DispatchQueue.global(qos: .userInitiated).async {
          let n = SyncFolder.materialize(URL(fileURLWithPath: path))
          DispatchQueue.main.async { result(n) }
        }
      case "close":
        self.open?.stopAccessingSecurityScopedResource()
        self.open = nil
        result(nil)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private func pick(_ result: @escaping FlutterResult) {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard var top = scenes.first(where: { $0.session.role == .windowApplication })?
      .windows.first(where: { $0.isKeyWindow })?.rootViewController
    else { return result(nil) }
    while let presented = top.presentedViewController { top = presented }
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder])
    picker.delegate = self
    pickResult = result
    top.present(picker, animated: true)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    defer { pickResult = nil }
    guard let url = urls.first else { pickResult?(nil); return }
    let ok = url.startAccessingSecurityScopedResource()
    defer { if ok { url.stopAccessingSecurityScopedResource() } }
    guard let data = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
    else { pickResult?(nil); return }
    let name = (try? url.resourceValues(forKeys: [.localizedNameKey]).localizedName)
      ?? FileManager.default.displayName(atPath: url.path)
    pickResult?(["bookmark": data.base64EncodedString(), "name": name])
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pickResult?(nil)
    pickResult = nil
  }

  private func open(bookmark: String?, _ result: FlutterResult) {
    guard let bookmark, let data = Data(base64Encoded: bookmark) else { return result(nil) }
    var stale = false
    guard let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale)
    else { return result(nil) }
    self.open?.stopAccessingSecurityScopedResource()
    guard url.startAccessingSecurityScopedResource() else { return result(nil) }
    self.open = url
    var refreshed: String?
    if stale, let fresh = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
      refreshed = fresh.base64EncodedString()
    }
    result(["path": url.path, "bookmark": refreshed as Any])
  }

  static func materialize(_ root: URL) -> Int {
    let fm = FileManager.default
    guard let walker = fm.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey]) else { return 0 }
    var count = 0
    let coordinator = NSFileCoordinator()
    for case let url as URL in walker {
      var target = url
      let name = url.lastPathComponent
      if name.hasPrefix("."), name.hasSuffix(".icloud") {
        target = url.deletingLastPathComponent()
          .appendingPathComponent(String(name.dropFirst().dropLast(".icloud".count)))
        try? fm.startDownloadingUbiquitousItem(at: target)
      }
      if (try? target.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true { continue }
      var error: NSError?
      coordinator.coordinate(readingItemAt: target, options: [], error: &error) { _ in }
      if error == nil { count += 1 }
    }
    return count
  }
}

final class OrbitHinge: NSObject {
  private static var all: [OrbitHinge] = []
  private let channel: FlutterMethodChannel
  private weak var viewController: UIViewController?
  private var interaction: AnyObject?
  private var status = 0
  private var angle = 0.0

  private init(channel: FlutterMethodChannel, viewController: UIViewController?) {
    self.channel = channel
    self.viewController = viewController
  }

  static func register(registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "orbit/hinge", binaryMessenger: registrar.messenger())
    let hinge = OrbitHinge(channel: channel, viewController: registrar.viewController)
    all.append(hinge)
    channel.setMethodCallHandler { call, result in
      guard call.method == "get" else { return result(FlutterMethodNotImplemented) }
      hinge.attach()
      result(hinge.snapshot())
    }
    hinge.attach()
  }

  private func snapshot() -> [String: Any] {
    var out: [String: Any] = ["status": status, "angle": angle]
    if #available(iOS 27.1, *), let view = viewController?.view,
       let fold = view.reservedRegions(kind: .division, options: .includeInactive).first {
      let f = fold.frame
      out["fold"] = [f.minX, f.minY, f.width, f.height].map { Double($0) }
    }
    return out
  }

  private func attach() {
    guard interaction == nil, let view = viewController?.view else { return }
    if #available(iOS 27.1, *) {
      let i = UIHingeInteraction { [weak self] _, update in
        guard let self, let h = update.hinge else { return }
        let status: Int
        switch h.status {
        case .closed: status = 1
        case .partiallyOpen: status = 2
        case .fullyOpen: status = 3
        default: status = 0
        }
        let angle = Double(h.angle)
        if status == self.status && abs(angle - self.angle) < 5 { return }
        self.status = status
        self.angle = angle
        self.channel.invokeMethod("update", arguments: self.snapshot())
      }
      view.addInteraction(i)
      interaction = i
    }
  }
}

final class OrbitAuth: NSObject, ASWebAuthenticationPresentationContextProviding {
  private static var all: [OrbitAuth] = []
  private weak var viewController: UIViewController?
  private var session: ASWebAuthenticationSession?

  static func register(registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "orbit/auth", binaryMessenger: registrar.messenger())
    let auth = OrbitAuth()
    auth.viewController = registrar.viewController
    all.append(auth)
    channel.setMethodCallHandler { call, result in
      guard call.method == "start",
            let args = call.arguments as? [String: Any],
            let page = (args["url"] as? String).flatMap(URL.init(string:)),
            let scheme = args["scheme"] as? String
      else { return result(FlutterMethodNotImplemented) }
      auth.start(page: page, scheme: scheme, result: result)
    }
  }

  private func start(page: URL, scheme: String, result: @escaping FlutterResult) {
    session?.cancel()
    let session = ASWebAuthenticationSession(url: page, callbackURLScheme: scheme) {
      [weak self] url, error in
      self?.session = nil
      if let url { return result(url.absoluteString) }
      if let error = error as? ASWebAuthenticationSessionError, error.code == .canceledLogin {
        return result(nil)
      }
      result(FlutterError(code: "auth", message: error?.localizedDescription, details: nil))
    }
    session.presentationContextProvider = self
    self.session = session
    if !session.start() {
      self.session = nil
      result(FlutterError(code: "auth", message: "Couldn't open the sign-in page.", details: nil))
    }
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    viewController?.view.window ?? ASPresentationAnchor()
  }
}

final class ClipWriter {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "orbit/clip", binaryMessenger: messenger)
    let writer = ClipWriter()
    channel.setMethodCallHandler { call, result in writer.handle(call, result) }
  }

  private let width = 1080, height = 1920
  private var writer: AVAssetWriter?
  private var video: AVAssetWriterInput?
  private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
  private var fps = 30.0
  private var index: Int64 = 0
  private var pcm = Data()
  private var sampleRate = 48000.0
  private var output: URL?
  private var error: String?
  private let queue = DispatchQueue(label: "orbit.clip")

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let a = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "begin":
      queue.async {
        let ok = self.begin(
          path: a["path"] as? String ?? "",
          fps: a["fps"] as? Double ?? 30,
          sampleRate: a["sampleRate"] as? Double ?? 48000,
          pcm: (a["pcm"] as? FlutterStandardTypedData)?.data ?? Data())
        DispatchQueue.main.async { result(ok) }
      }
    case "frame":
      guard let data = (a["rgba"] as? FlutterStandardTypedData)?.data,
            let w = a["width"] as? Int, let h = a["height"] as? Int
      else { return result(false) }
      queue.async {
        let ok = self.frame(data, width: w, height: h)
        let failure = self.error ?? self.writer?.error?.localizedDescription
        DispatchQueue.main.async {
          if ok { return result(true) }
          result(FlutterError(code: "clip", message: failure ?? "frame not written", details: nil))
        }
      }
    case "finish":
      queue.async {
        self.finish { path in DispatchQueue.main.async { result(path) } }
      }
    case "cancel":
      queue.async {
        self.writer?.cancelWriting()
        self.writer = nil
        DispatchQueue.main.async { result(nil) }
      }
    case "preview":
      guard let path = a["path"] as? String else { return result(nil) }
      let player = AVPlayerViewController()
      player.player = AVPlayer(url: URL(fileURLWithPath: path))
      let top = UIApplication.shared.connectedScenes
        .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
      var presenter = top
      while let next = presenter?.presentedViewController { presenter = next }
      presenter?.present(player, animated: true) { player.player?.play() }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func temp(_ name: String) -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("retrova-clip-\(name)")
  }

  private func begin(path: String, fps: Double, sampleRate: Double, pcm: Data) -> Bool {
    let url = temp("video.mp4")
    try? FileManager.default.removeItem(at: url)
    guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return false }
    let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: width,
      AVVideoHeightKey: height,
    ])
    video.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: width,
      kCVPixelBufferHeightKey as String: height,
    ])
    writer.add(video)
    guard writer.startWriting() else { return false }
    writer.startSession(atSourceTime: .zero)
    self.writer = writer
    self.video = video
    self.adaptor = adaptor
    self.fps = fps
    self.index = 0
    self.pcm = pcm
    self.sampleRate = sampleRate
    self.output = URL(fileURLWithPath: path)
    self.error = nil
    return true
  }

  private func wait(for input: AVAssetWriterInput, in writer: AVAssetWriter) -> Bool {
    for _ in 0..<2500 {
      if input.isReadyForMoreMediaData { return true }
      if writer.status != .writing { return false }
      usleep(2000)
    }
    error = "the writer stopped taking frames"
    return false
  }

  private func time(_ frame: Int64) -> CMTime {
    CMTime(seconds: Double(frame) / fps, preferredTimescale: 90000)
  }

  private func frame(_ rgba: Data, width w: Int, height h: Int) -> Bool {
    guard let writer, let video, let adaptor, rgba.count >= w * h * 4 else { return false }
    guard let pool = adaptor.pixelBufferPool else {
      error = "no pixel buffers"
      return false
    }
    var buffer: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
    guard let buffer else { return false }
    CVPixelBufferLockBaseAddress(buffer, [])
    let space = CGColorSpaceCreateDeviceRGB()
    if let ctx = CGContext(
      data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height,
      bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space,
      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
      let provider = CGDataProvider(data: rgba as CFData),
      let image = CGImage(
        width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
        space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
        provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) {
      ctx.setFillColor(UIColor.black.cgColor)
      ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
      let scale = min(Double(width) / Double(w), Double(height) / Double(h))
      let dw = Double(w) * scale, dh = Double(h) * scale
      ctx.interpolationQuality = .high
      ctx.draw(image, in: CGRect(x: (Double(width) - dw) / 2, y: (Double(height) - dh) / 2, width: dw, height: dh))
    }
    CVPixelBufferUnlockBaseAddress(buffer, [])
    guard wait(for: video, in: writer) else { return false }
    let ok = adaptor.append(buffer, withPresentationTime: time(index))
    index += 1
    return ok
  }

  private func writeAudio(to url: URL, frames: Int) -> Bool {
    try? FileManager.default.removeItem(at: url)
    guard frames > 0, let writer = try? AVAssetWriter(outputURL: url, fileType: .m4a) else { return false }
    let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
      AVFormatIDKey: kAudioFormatMPEG4AAC,
      AVNumberOfChannelsKey: 2,
      AVSampleRateKey: sampleRate,
      AVEncoderBitRateKey: 128_000,
    ])
    input.expectsMediaDataInRealTime = false
    writer.add(input)
    guard writer.startWriting() else { return false }
    writer.startSession(atSourceTime: .zero)
    var asbd = AudioStreamBasicDescription(
      mSampleRate: sampleRate, mFormatID: kAudioFormatLinearPCM,
      mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
      mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4,
      mChannelsPerFrame: 2, mBitsPerChannel: 16, mReserved: 0)
    var format: CMAudioFormatDescription?
    CMAudioFormatDescriptionCreate(
      allocator: kCFAllocatorDefault, asbd: &asbd, layoutSize: 0, layout: nil,
      magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &format)
    guard let format else { return false }
    var done = 0
    while done < frames {
      let count = min(4096, frames - done)
      let bytes = count * 4
      var block: CMBlockBuffer?
      CMBlockBufferCreateWithMemoryBlock(
        allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: bytes,
        blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0,
        dataLength: bytes, flags: 0, blockBufferOut: &block)
      guard let block else { return false }
      pcm.withUnsafeBytes { raw in
        _ = CMBlockBufferReplaceDataBytes(
          with: raw.baseAddress! + done * 4, blockBuffer: block,
          offsetIntoDestination: 0, dataLength: bytes)
      }
      var sample: CMSampleBuffer?
      CMAudioSampleBufferCreateReadyWithPacketDescriptions(
        allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format,
        sampleCount: count,
        presentationTimeStamp: CMTime(value: CMTimeValue(done), timescale: CMTimeScale(sampleRate)),
        packetDescriptions: nil, sampleBufferOut: &sample)
      guard let sample, wait(for: input, in: writer), input.append(sample) else { return false }
      done += count
    }
    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()
    return writer.status == .completed
  }

  private func finish(_ done: @escaping (String?) -> Void) {
    guard let writer, let output else { return done(nil) }
    video?.markAsFinished()
    writer.endSession(atSourceTime: time(index))
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()
    self.writer = nil
    guard writer.status == .completed else { return done(nil) }
    let videoURL = writer.outputURL
    let audioURL = temp("audio.m4a")
    let hasAudio = writeAudio(to: audioURL, frames: pcm.count / 4)
    pcm = Data()
    try? FileManager.default.removeItem(at: output)
    if !hasAudio {
      do { try FileManager.default.moveItem(at: videoURL, to: output) } catch { return done(nil) }
      return done(output.path)
    }
    Task {
      let comp = AVMutableComposition()
      let videoAsset = AVURLAsset(url: videoURL), audioAsset = AVURLAsset(url: audioURL)
      do {
        let length = try await videoAsset.load(.duration)
        let range = CMTimeRange(start: .zero, duration: length)
        if let v = try await videoAsset.loadTracks(withMediaType: .video).first,
           let track = comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) {
          try track.insertTimeRange(range, of: v, at: .zero)
        }
        if let a = try await audioAsset.loadTracks(withMediaType: .audio).first,
           let track = comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) {
          let audioLength = try await audioAsset.load(.duration)
          try track.insertTimeRange(
            CMTimeRange(start: .zero, duration: CMTimeMinimum(length, audioLength)), of: a, at: .zero)
        }
        guard let export = AVAssetExportSession(asset: comp, presetName: AVAssetExportPresetPassthrough)
        else { return done(nil) }
        export.outputURL = output
        export.outputFileType = .mp4
        await withCheckedContinuation { (go: CheckedContinuation<Void, Never>) in
          export.exportAsynchronously { go.resume() }
        }
        guard export.status == .completed else { return done(nil) }
        try? FileManager.default.removeItem(at: videoURL)
        try? FileManager.default.removeItem(at: audioURL)
        done(output.path)
      } catch {
        done(nil)
      }
    }
  }
}

final class LinkFinder: NSObject, NetServiceDelegate, NetServiceBrowserDelegate {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "orbit/link", binaryMessenger: messenger)
    let finder = LinkFinder()
    channel.setMethodCallHandler { call, result in finder.handle(call, result) }
    objc_setAssociatedObject(channel, "finder", finder, .OBJC_ASSOCIATION_RETAIN)
  }

  private static let type = "_orbitlink._tcp."
  private var published: NetService?
  private var browser: NetServiceBrowser?
  private var resolving: [NetService] = []
  private var wanted = ""
  private var pending: FlutterResult?
  private var timer: Timer?

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let a = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "advertise":
      published?.stop()
      let service = NetService(domain: "local.", type: Self.type,
                               name: "Retrova-\(a["code"] as? String ?? "")",
                               port: Int32(a["port"] as? Int ?? 0))
      service.delegate = self
      service.publish()
      published = service
      result(true)
    case "find":
      finish(nil)
      wanted = "Retrova-\(a["code"] as? String ?? "")"
      pending = result
      let b = NetServiceBrowser()
      b.delegate = self
      b.searchForServices(ofType: Self.type, inDomain: "local.")
      browser = b
      timer = Timer.scheduledTimer(withTimeInterval: 12, repeats: false) { [weak self] _ in
        self?.finish(nil)
      }
    case "stop":
      published?.stop()
      published = nil
      finish(nil)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func finish(_ found: [String: Any]?) {
    timer?.invalidate()
    timer = nil
    browser?.stop()
    browser = nil
    resolving.forEach { $0.stop() }
    resolving.removeAll()
    pending?(found)
    pending = nil
  }

  func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
    guard service.name == wanted else { return }
    service.delegate = self
    resolving.append(service)
    service.resolve(withTimeout: 8)
  }

  func netServiceDidResolveAddress(_ sender: NetService) {
    guard pending != nil, sender.name == wanted else { return }
    var v6: String?
    for data in sender.addresses ?? [] {
      let host = data.withUnsafeBytes { raw -> (String, Bool)? in
        guard let sa = raw.baseAddress?.assumingMemoryBound(to: sockaddr.self) else { return nil }
        var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        guard getnameinfo(sa, socklen_t(data.count), &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST) == 0
        else { return nil }
        return (String(cString: buf), sa.pointee.sa_family == sa_family_t(AF_INET))
      }
      guard let (name, isV4) = host else { continue }
      if isV4 { return finish(["host": name, "port": sender.port]) }
      v6 = v6 ?? name
    }
    if let v6 { finish(["host": v6, "port": sender.port]) }
  }
}

final class GlassPanelFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    let p = args as? [String: Any] ?? [:]
    return GlassPanel(
      frame: frame,
      radius: CGFloat(p["radius"] as? Double ?? 28),
      delay: p["delay"] as? Double ?? 0,
      distance: CGFloat(p["distance"] as? Double ?? 0),
      backdrop: p["backdrop"] as? Bool ?? false,
      channel: FlutterMethodChannel(
        name: "orbit/glass_panel/\(viewId)", binaryMessenger: messenger)
    )
  }
}

final class GlassPanel: NSObject, FlutterPlatformView {
  private let effectView = UIVisualEffectView(effect: nil)
  private let channel: FlutterMethodChannel

  init(frame: CGRect, radius: CGFloat, delay: Double, distance: CGFloat,
       backdrop: Bool, channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
    effectView.frame = frame
    effectView.isUserInteractionEnabled = false
    if backdrop {
      setUpBackdrop()
      return
    }
    effectView.layer.cornerRadius = radius
    effectView.layer.cornerCurve = .continuous
    effectView.clipsToBounds = true
    let glass: UIVisualEffect
    if #available(iOS 26.0, *) {
      glass = UIGlassEffect(style: .regular)
    } else {
      glass = UIBlurEffect(style: .systemThinMaterialDark)
    }
    let view = effectView
    if distance > 0 {
      view.transform = CGAffineTransform(translationX: 0, y: distance).scaledBy(x: 0.9, y: 0.9)
      DispatchQueue.main.async {
        UIView.animate(
          withDuration: 0.52, delay: delay, usingSpringWithDamping: 0.8,
          initialSpringVelocity: 0, options: [.allowUserInteraction]
        ) { view.transform = .identity }
        UIView.animate(withDuration: 0.32, delay: delay, options: [.curveEaseOut]) {
          view.effect = glass
        }
      }
    } else {
      view.effect = glass
    }
    channel.setMethodCallHandler { call, result in
      guard call.method == "hide" else { return result(FlutterMethodNotImplemented) }
      let d = CGFloat((call.arguments as? Double) ?? 60)
      UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseIn]) {
        view.transform = CGAffineTransform(translationX: 0, y: d).scaledBy(x: 0.94, y: 0.94)
        view.effect = nil
      }
      result(nil)
    }
  }

  deinit { channel.setMethodCallHandler(nil) }

  private func setUpBackdrop() {
    let view = effectView
    let dim = UIView(frame: view.bounds)
    dim.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    dim.backgroundColor = UIColor.black.withAlphaComponent(0.28)
    dim.alpha = 0
    view.contentView.addSubview(dim)
    let blur = UIBlurEffect(style: .systemUltraThinMaterialDark)
    DispatchQueue.main.async {
      UIView.animate(withDuration: 0.34, delay: 0, options: [.curveEaseOut]) {
        view.effect = blur
        dim.alpha = 1
      }
    }
    channel.setMethodCallHandler { call, result in
      guard call.method == "hide" else { return result(FlutterMethodNotImplemented) }
      UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseIn]) {
        view.effect = nil
        dim.alpha = 0
      }
      result(nil)
    }
  }

  func view() -> UIView { effectView }
}

final class GlassKeyFactory: NSObject, FlutterPlatformViewFactory {
  private let messenger: FlutterBinaryMessenger
  init(messenger: FlutterBinaryMessenger) { self.messenger = messenger }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?)
    -> FlutterPlatformView
  {
    GlassKey(
      frame: frame, args: args as? [String: Any] ?? [:],
      channel: FlutterMethodChannel(
        name: "orbit/glass_key/\(viewId)", binaryMessenger: messenger))
  }
}

final class GlassKey: NSObject, FlutterPlatformView {
  private let button = UIButton(type: .system)
  private let channel: FlutterMethodChannel

  init(frame: CGRect, args: [String: Any], channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
    let active = args["active"] as? Bool ?? false
    let tint = UIColor(argb: args["tint"] as? Int ?? 0xFF9B6BFF)
    let image = UIImage(
      systemName: args["symbol"] as? String ?? "circle",
      withConfiguration: UIImage.SymbolConfiguration(
        pointSize: CGFloat(args["iconSize"] as? Double ?? 20), weight: .semibold))
    var config: UIButton.Configuration
    if #available(iOS 26.0, *) {
      config = active ? .prominentGlass() : .glass()
    } else {
      config = active ? .filled() : .gray()
    }
    config.image = image
    config.cornerStyle = .capsule
    config.baseForegroundColor = .white
    if active { config.baseBackgroundColor = tint }
    button.configuration = config
    if active { button.tintColor = tint }
    button.frame = frame
    button.addAction(UIAction { [weak self] _ in
      self?.channel.invokeMethod("tap", arguments: nil)
    }, for: .primaryActionTriggered)

    let delay = args["delay"] as? Double ?? 0
    let distance = CGFloat(args["distance"] as? Double ?? 0)
    let view = button
    if distance > 0 {
      view.transform = CGAffineTransform(translationX: 0, y: distance).scaledBy(x: 0.6, y: 0.6)
      view.alpha = 0
      DispatchQueue.main.async {
        UIView.animate(
          withDuration: 0.56, delay: delay + 0.04, usingSpringWithDamping: 0.72,
          initialSpringVelocity: 0, options: [.allowUserInteraction]
        ) { view.transform = .identity }
        UIView.animate(withDuration: 0.22, delay: delay + 0.04, options: [.curveEaseOut]) {
          view.alpha = 1
        }
      }
    }
    channel.setMethodCallHandler { call, result in
      guard call.method == "hide" else { return result(FlutterMethodNotImplemented) }
      let d = CGFloat((call.arguments as? Double) ?? 60)
      UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseIn]) {
        view.transform = CGAffineTransform(translationX: 0, y: d).scaledBy(x: 0.9, y: 0.9)
        view.alpha = 0
      }
      result(nil)
    }
  }

  deinit { channel.setMethodCallHandler(nil) }

  func view() -> UIView { button }
}

extension UIColor {
  fileprivate convenience init(argb: Int) {
    self.init(
      red: CGFloat((argb >> 16) & 0xFF) / 255, green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255, alpha: CGFloat((argb >> 24) & 0xFF) / 255)
  }
}
