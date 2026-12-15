import SwiftUI
import WidgetKit

struct Best: Decodable, Identifiable {
  let id: String
  let title: String
  let score: Int

  var link: URL { URL(string: "retrova://run/\(id)")! }
}

struct LastGame: Decodable {
  var id: String?
  var name: String?
  var system: String?
  var bests: [Best] = []

  static let empty = LastGame(bests: [
    Best(id: "signal", title: "Signal", score: 0),
    Best(id: "comet", title: "Comet", score: 0),
    Best(id: "echo", title: "Echo", score: 0),
  ])

  var link: URL {
    guard let id, let safe = id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) else {
      return URL(string: "retrova://run/signal")!
    }
    return URL(string: "retrova://continue/\(safe)")!
  }
}

struct Entry: TimelineEntry {
  let date = Date()
  var game = LastGame.empty
  var picture: UIImage?

  static func read() -> Entry {
    guard let folder = FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: "group.com.mxt.retroGameEmulator"
    ), let data = try? Data(contentsOf: folder.appendingPathComponent("last.json")),
      let game = try? JSONDecoder().decode(LastGame.self, from: data)
    else { return Entry() }
    return Entry(
      game: game,
      picture: UIImage(contentsOfFile: folder.appendingPathComponent("picture.png").path)
    )
  }
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry() }
  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(.read()) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    completion(Timeline(entries: [.read()], policy: .never))
  }
}

private let purple = Color(red: 0.56, green: 0.36, blue: 1)
private let night = LinearGradient(
  colors: [Color(red: 0.16, green: 0.09, blue: 0.34), Color(red: 0.05, green: 0.03, blue: 0.12)],
  startPoint: .top, endPoint: .bottom
)

private struct Picture: View {
  let image: UIImage?

  var body: some View {
    if let image {
      Color.clear.overlay(
        Image(uiImage: image).resizable().interpolation(.none).aspectRatio(contentMode: .fill)
      ).clipped()
    } else {
      ZStack {
        night
        Image(systemName: "gamecontroller.fill").font(.system(size: 34)).foregroundColor(purple)
      }
    }
  }
}

private struct Caption: View {
  let game: LastGame

  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(game.name == nil ? "60 seconds" : "Continue")
        .font(.caption2.weight(.semibold)).foregroundColor(.white.opacity(0.8))
      Text(game.name ?? "Play Signal")
        .font(.subheadline.weight(.bold)).foregroundColor(.white).lineLimit(2)
        .minimumScaleFactor(0.8)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(12)
    .padding(.top, 26)
    .background(LinearGradient(colors: [.clear, .black.opacity(0.7), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom))
  }
}

private struct SmallView: View {
  let entry: Entry

  var body: some View {
    Picture(image: entry.picture)
      .overlay(Caption(game: entry.game), alignment: .bottom)
      .widgetURL(entry.game.link)
  }
}

private struct MediumView: View {
  let entry: Entry

  var body: some View {
    GeometryReader { box in
      HStack(spacing: 0) {
        Link(destination: entry.game.link) {
          Picture(image: entry.picture).overlay(Caption(game: entry.game), alignment: .bottom)
        }
        .frame(width: box.size.width * 0.46)
        VStack(alignment: .leading, spacing: 6) {
          Text("60-Second Games").font(.caption2.weight(.semibold)).foregroundColor(.white.opacity(0.7))
          ForEach(entry.game.bests.prefix(3)) { best in
            Link(destination: best.link) {
              HStack {
                Text(best.title).font(.footnote.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 4)
                if best.score > 0 {
                  Text("\(best.score)").font(.footnote.weight(.bold).monospacedDigit())
                } else {
                  Image(systemName: "play.fill").font(.caption2)
                }
              }
              .foregroundColor(.white)
              .padding(.horizontal, 10)
              .frame(maxWidth: .infinity, maxHeight: .infinity)
              .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
          }
        }
        .padding(12)
      }
    }
    .background(night)
  }
}

private struct LockView: View {
  let entry: Entry

  var body: some View {
    HStack(spacing: 8) {
      Image(systemName: "play.circle.fill").font(.title2)
      VStack(alignment: .leading) {
        Text(entry.game.name == nil ? "60 seconds" : "Continue").font(.caption)
        Text(entry.game.name ?? "Play Signal").font(.headline).lineLimit(1)
      }
      Spacer(minLength: 0)
    }
    .widgetURL(entry.game.link)
  }
}

private struct RetrovaWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: Entry

  var body: some View {
    let content = Group {
      switch family {
      case .accessoryRectangular: LockView(entry: entry)
      case .accessoryCircular:
        ZStack {
          AccessoryWidgetBackground()
          Image(systemName: "gamecontroller.fill").font(.title3)
        }
        .widgetURL(entry.game.link)
      case .systemMedium: MediumView(entry: entry)
      default: SmallView(entry: entry)
      }
    }
    if #available(iOS 17.0, *) {
      content.containerBackground(for: .widget) { night }
    } else {
      content
    }
  }
}

struct ContinueWidget: Widget {
  var body: some WidgetConfiguration {
    let config = StaticConfiguration(kind: "Continue", provider: Provider()) {
      RetrovaWidgetView(entry: $0)
    }
    .configurationDisplayName("Continue Playing")
    .description("Your last game and your best 60-second scores.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    if #available(iOS 17.0, *) {
      return config.contentMarginsDisabled()
    }
    return config
  }
}

@main
struct RetrovaWidgets: WidgetBundle {
  var body: some Widget { ContinueWidget() }
}
