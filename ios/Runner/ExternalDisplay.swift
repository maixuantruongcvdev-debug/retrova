import Flutter
import UIKit

final class ExternalDisplay {
  static let shared = ExternalDisplay()

  private var channel: FlutterMethodChannel?
  private(set) var connected = false
  private var registration: AnyObject?

  fileprivate var pixels: UnsafeRawPointer?
  fileprivate var width = 0
  fileprivate var height = 0
  fileprivate var rowBytes = 0
  fileprivate var fill = true

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "orbit/display", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "isConnected":
        result(self.connected)
      case "setActive":
        self.setActive((call.arguments as? Bool) ?? false)
        result(nil)
      case "show":
        let a = call.arguments as? [String: Any] ?? [:]
        let address = (a["address"] as? NSNumber)?.uintValue ?? 0
        self.pixels = UnsafeRawPointer(bitPattern: address)
        self.width = a["width"] as? Int ?? 0
        self.height = a["height"] as? Int ?? 0
        self.rowBytes = a["rowBytes"] as? Int ?? self.width * 4
        self.fill = a["fill"] as? Bool ?? true
        result(nil)
      case "hide":
        self.pixels = nil
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.channel = channel
  }

  private func setActive(_ active: Bool) {
    guard #available(iOS 27.0, *) else { return }
    guard let root = Self.rootViewController() else { return }
    if active {
      guard registration == nil else { return }
      let config = UISceneConfiguration(name: "External Display", sessionRole: .windowExternalDisplayNonInteractive)
      config.delegateClass = ExternalSceneDelegate.self
      registration = root.registerSceneAccessory(.externalNonInteractive(sceneConfiguration: config))
    } else if let reg = registration as? UISceneAccessoryRegistration {
      root.unregisterSceneAccessory(reg)
      registration = nil
    }
  }

  private static func rootViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let app = scenes.first { $0.session.role == .windowApplication }
    return app?.windows.first { $0.isKeyWindow }?.rootViewController
      ?? app?.windows.first?.rootViewController
  }

  fileprivate func setConnected(_ value: Bool) {
    connected = value
    channel?.invokeMethod("connected", arguments: value)
  }
}

final class ExternalSceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?
  private var link: CADisplayLink?
  private let picture = UIView()

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
    guard let scene = scene as? UIWindowScene else { return }
    let window = UIWindow(windowScene: scene)
    let root = UIViewController()
    root.view.backgroundColor = .black
    picture.frame = root.view.bounds
    picture.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    picture.layer.contentsGravity = .resizeAspect
    picture.layer.magnificationFilter = .nearest
    root.view.addSubview(picture)
    window.rootViewController = root
    window.isHidden = false
    self.window = window
    let link = CADisplayLink(target: self, selector: #selector(draw))
    link.add(to: .main, forMode: .common)
    self.link = link
    ExternalDisplay.shared.setConnected(true)
  }

  func sceneDidDisconnect(_ scene: UIScene) {
    link?.invalidate()
    link = nil
    window = nil
    ExternalDisplay.shared.setConnected(false)
  }

  @objc private func draw() {
    let d = ExternalDisplay.shared
    guard let pixels = d.pixels, d.width > 0, d.height > 0 else {
      picture.layer.contents = nil
      return
    }
    let data = Data(bytes: pixels, count: d.rowBytes * d.height)
    guard let provider = CGDataProvider(data: data as CFData),
          let image = CGImage(
            width: d.width, height: d.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: d.rowBytes,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    else { return }
    picture.layer.contents = image
    layoutPicture(width: d.width, height: d.height, fill: d.fill)
  }

  private func layoutPicture(width: Int, height: Int, fill: Bool) {
    guard let bounds = window?.rootViewController?.view.bounds, bounds.width > 0 else { return }
    if fill {
      if picture.frame != bounds { picture.frame = bounds }
      return
    }
    let scale = max(1, floor(min(bounds.width / CGFloat(width), bounds.height / CGFloat(height))))
    let size = CGSize(width: CGFloat(width) * scale, height: CGFloat(height) * scale)
    let frame = CGRect(
      x: ((bounds.width - size.width) / 2).rounded(),
      y: ((bounds.height - size.height) / 2).rounded(),
      width: size.width, height: size.height)
    if picture.frame != frame { picture.frame = frame }
  }
}
