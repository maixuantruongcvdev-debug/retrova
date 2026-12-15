import Flutter
import GameKit
import UIKit

/// Leaderboards and achievements for the games that come with Retrova.
enum GameCenter {
  private static var started = false
  private static var signInPage: UIViewController?
  private static var waiting: [FlutterResult] = []

  static func register(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "orbit/gamecenter", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        switch call.method {
        case "signIn":
          signIn(ask: call.arguments as? Bool ?? false, result: result)
        case "show":
          // Without any board Game Center would open on an empty page.
          GKLeaderboard.loadLeaderboards(IDs: nil) { boards, _ in
            DispatchQueue.main.async {
              let any = !(boards ?? []).isEmpty
              if any { GKAccessPoint.shared.trigger(state: .leaderboards) {} }
              result(any)
            }
          }
        case "score":
          guard let a = call.arguments as? [String: Any],
                let board = a["board"] as? String, let score = a["score"] as? Int
          else { return result(FlutterMethodNotImplemented) }
          GKLeaderboard.submitScore(
            score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board]
          ) { answer(result, $0) }
        case "achieve":
          guard let id = call.arguments as? String else { return result(FlutterMethodNotImplemented) }
          let achievement = GKAchievement(identifier: id)
          achievement.percentComplete = 100
          achievement.showsCompletionBanner = true
          GKAchievement.report([achievement]) { answer(result, $0) }
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }

  private static func answer(_ result: @escaping FlutterResult, _ error: Error?) {
    DispatchQueue.main.async {
      result(error.map { FlutterError(code: "gamecenter", message: $0.localizedDescription, details: nil) })
    }
  }

  private static func signIn(ask: Bool, result: @escaping FlutterResult) {
    let player = GKLocalPlayer.local
    if player.isAuthenticated { return result(player.displayName) }
    if started {
      guard ask, let page = signInPage, let top = topController() else { return result(nil) }
      signInPage = nil
      waiting.append(result)
      return top.present(page, animated: true)
    }
    started = true
    waiting.append(result)
    var asked = ask
    player.authenticateHandler = { page, error in
      if let page {
        if asked, let top = topController() {
          asked = false
          top.present(page, animated: true)
        } else {
          signInPage = page
          finish(nil)
        }
        return
      }
      if let error { NSLog("Game Center: %@", error.localizedDescription) }
      finish(player.isAuthenticated ? player.displayName : nil)
    }
  }

  private static func finish(_ name: String?) {
    let all = waiting
    waiting.removeAll()
    all.forEach { $0(name) }
  }

  private static func topController() -> UIViewController? {
    let windows = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState != .unattached && $0.activationState != .background }
      .flatMap(\.windows)
    var top = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }
}
