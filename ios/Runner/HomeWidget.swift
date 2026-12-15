import Flutter
import UIKit
import WidgetKit

/// Leaves the last game and the best scores where the widget can read them.
enum HomeWidget {
  static let group = "group.com.mxt.retroGameEmulator"

  static func register(messenger: FlutterBinaryMessenger) {
    FlutterMethodChannel(name: "orbit/widget", binaryMessenger: messenger)
      .setMethodCallHandler { call, result in
        guard call.method == "set", var info = call.arguments as? [String: Any] else {
          return result(FlutterMethodNotImplemented)
        }
        let picture = (info.removeValue(forKey: "picture") as? FlutterStandardTypedData)?.data
        DispatchQueue.global(qos: .utility).async {
          save(info, picture: picture)
          DispatchQueue.main.async { result(nil) }
        }
      }
  }

  private static func save(_ info: [String: Any], picture: Data?) {
    guard let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group),
          let json = try? JSONSerialization.data(withJSONObject: info)
    else { return }
    let image = folder.appendingPathComponent("picture.png")
    if let png = picture.flatMap(UIImage.init(data:)).flatMap(fitted) {
      try? png.write(to: image, options: .atomic)
    } else {
      try? FileManager.default.removeItem(at: image)
    }
    try? json.write(to: folder.appendingPathComponent("last.json"), options: .atomic)
    WidgetCenter.shared.reloadAllTimelines()
  }

  /// Widgets get little memory. Game pictures stay sharp, photos get smaller.
  private static func fitted(_ image: UIImage) -> Data? {
    guard let cg = image.cgImage, cg.width > 0, cg.height > 0 else { return nil }
    let long = CGFloat(max(cg.width, cg.height))
    let scale = long <= 256 ? (640 / long).rounded(.down) : min(1, 640 / long)
    let size = CGSize(width: CGFloat(cg.width) * scale, height: CGFloat(cg.height) * scale)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
      context.cgContext.interpolationQuality = long <= 256 ? .none : .high
      image.draw(in: CGRect(origin: .zero, size: size))
    }
  }
}
