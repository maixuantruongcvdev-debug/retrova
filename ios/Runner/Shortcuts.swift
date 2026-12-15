import AppIntents
import Foundation

@available(iOS 16.0, *)
enum IncludedGame: String, AppEnum {
  case signal, comet, echo

  static var typeDisplayRepresentation: TypeDisplayRepresentation { "Game" }
  static var caseDisplayRepresentations: [IncludedGame: DisplayRepresentation] {
    [.signal: "Signal", .comet: "Comet", .echo: "Echo"]
  }
}

@available(iOS 16.0, *)
struct ContinueGameIntent: AppIntent {
  static var title: LocalizedStringResource { "Continue Game" }
  static var description: IntentDescription { "Opens your last game where you left it." }
  static var openAppWhenRun: Bool { true }

  @MainActor
  func perform() async throws -> some IntentResult {
    OrbitLinks.shared.handle(URL(string: "retrova://continue")!)
    return .result()
  }
}

@available(iOS 16.0, *)
struct PlayMinuteIntent: AppIntent {
  static var title: LocalizedStringResource { "Play for 60 Seconds" }
  static var description: IntentDescription { "Starts a 60-second challenge in one of Retrova's own games." }
  static var openAppWhenRun: Bool { true }

  @Parameter(title: "Game", default: .signal)
  var game: IncludedGame

  static var parameterSummary: some ParameterSummary {
    Summary("Play \(\.$game) for 60 seconds")
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    OrbitLinks.shared.handle(URL(string: "retrova://run/\(game.rawValue)")!)
    return .result()
  }
}

@available(iOS 16.0, *)
struct RetrovaShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: ContinueGameIntent(),
      phrases: ["Continue my game in \(.applicationName)", "Continue \(.applicationName)"],
      shortTitle: "Continue Game",
      systemImageName: "play.fill"
    )
    AppShortcut(
      intent: PlayMinuteIntent(),
      phrases: ["Play \(\.$game) in \(.applicationName)", "Start a \(.applicationName) challenge"],
      shortTitle: "60 Seconds",
      systemImageName: "stopwatch.fill"
    )
  }

  static var shortcutTileColor: ShortcutTileColor { .purple }
}
