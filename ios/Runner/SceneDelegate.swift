import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    for context in connectionOptions.urlContexts where !Self.importFile(context.url) {
      OrbitLinks.shared.handle(context.url)
    }
    for activity in connectionOptions.userActivities {
      _ = OrbitHandoff.continueActivity(activity)
    }
    if let item = connectionOptions.shortcutItem {
      HomeShortcuts.shared.handle(item)
    }
  }

  override func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    if !OrbitHandoff.continueActivity(userActivity) {
      super.scene(scene, continue: userActivity)
    }
  }

  override func sceneDidDisconnect(_ scene: UIScene) {
    OrbitWindow.closed(scene.session)
    super.sceneDidDisconnect(scene)
  }

  override func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    let rest = contexts.filter { !Self.importFile($0.url) && !OrbitLinks.shared.handle($0.url) }
    if !rest.isEmpty { super.scene(scene, openURLContexts: rest) }
  }

  override func windowScene(
    _ windowScene: UIWindowScene,
    performActionFor shortcutItem: UIApplicationShortcutItem,
    completionHandler: @escaping (Bool) -> Void
  ) {
    if HomeShortcuts.shared.handle(shortcutItem) {
      completionHandler(true)
    } else {
      super.windowScene(windowScene, performActionFor: shortcutItem, completionHandler: completionHandler)
    }
  }

  @discardableResult
  static func importFile(_ url: URL) -> Bool {
    guard url.isFileURL else { return false }
    let fm = FileManager.default
    let docs = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    let docsPath = docs.standardizedFileURL.resolvingSymlinksInPath().path
    let path = url.standardizedFileURL.resolvingSymlinksInPath().path
    if path.hasPrefix(docsPath + "/") { return true }
    let inbox = docs.appendingPathComponent("Inbox", isDirectory: true)
    try? fm.createDirectory(at: inbox, withIntermediateDirectories: true)
    let ext = url.pathExtension
    let base = url.deletingPathExtension().lastPathComponent
    var dest = inbox.appendingPathComponent(url.lastPathComponent)
    var n = 1
    while fm.fileExists(atPath: dest.path) {
      n += 1
      dest = inbox.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
    }
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    var error: NSError?
    NSFileCoordinator().coordinate(readingItemAt: url, options: .withoutChanges, error: &error) { readable in
      try? fm.copyItem(at: readable, to: dest)
    }
    return true
  }
}
