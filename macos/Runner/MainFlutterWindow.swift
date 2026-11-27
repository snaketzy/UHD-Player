import Cocoa
import FlutterMacOS
import VLCKit

class MainFlutterWindow: NSWindow {
  private var seekThumbnailChannel: SeekThumbnailChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    seekThumbnailChannel = SeekThumbnailChannel(
      messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }
}

/// 进度条预览缩略图通道。
///
/// vlc_player 插件的 takeSnapshot 只能截取正在播放的当前帧，
/// 这里用独立的 VLCMediaThumbnailer 截取任意时间点的画面，不影响正在播放的 player。
final class SeekThumbnailChannel {
  private let channel: FlutterMethodChannel
  private var jobs = Set<SeekThumbnailJob>()
  // 同一文件复用 VLCMedia，避免每次请求都重新解析媒体。
  private var mediaPath: String?
  private var media: VLCMedia?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "uhd_player/seek_thumbnail", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "thumbnail" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let args = call.arguments as? [String: Any],
      let path = args["path"] as? String,
      var position = (args["position"] as? NSNumber)?.floatValue
    else {
      result(FlutterError(code: "bad_args", message: "缺少 path / position", details: nil))
      return
    }
    let width = (args["width"] as? NSNumber)?.doubleValue ?? 480
    let height = (args["height"] as? NSNumber)?.doubleValue ?? 270
    let hwDecode = (args["hwDecode"] as? NSNumber)?.boolValue ?? true

    if path != mediaPath || media == nil {
      let newMedia = VLCMedia(path: path)
      newMedia.addOption(":no-spu")
      newMedia.addOption(":avcodec-hw=\(hwDecode ? "any" : "none")")
      media = newMedia
      mediaPath = path
    }
    guard let media = media else {
      result(nil)
      return
    }

    // 0.3 是 VLCMediaThumbnailer 的默认位置，避开它以免走到默认位置的特殊处理。
    position = min(max(position, 0), 1)
    if position == 0.3 { position = 0.3001 }

    var job: SeekThumbnailJob?
    job = SeekThumbnailJob(
      media: media, position: position, width: CGFloat(width), height: CGFloat(height)
    ) { [weak self] data in
      // 回调来自 thumbnailer 自身：切回主线程应答，并延后一拍再释放。
      DispatchQueue.main.async {
        result(data.map { FlutterStandardTypedData(bytes: $0) })
        if let job = job { self?.jobs.remove(job) }
        job = nil
      }
    }
    jobs.insert(job!)
    job!.start()
  }
}

/// 单次缩略图请求。
private final class SeekThumbnailJob: NSObject, VLCMediaThumbnailerDelegate {
  private var thumbnailer: VLCMediaThumbnailer?
  private var completion: ((Data?) -> Void)?

  init(
    media: VLCMedia, position: Float, width: CGFloat, height: CGFloat,
    completion: @escaping (Data?) -> Void
  ) {
    self.completion = completion
    super.init()
    let thumbnailer = VLCMediaThumbnailer(media: media, andDelegate: self)
    thumbnailer.thumbnailWidth = width
    thumbnailer.thumbnailHeight = height
    thumbnailer.snapshotPosition = position
    self.thumbnailer = thumbnailer
  }

  func start() {
    thumbnailer?.fetchThumbnail()
  }

  private func finish(_ data: Data?) {
    let completion = self.completion
    self.completion = nil
    completion?(data)
  }

  func mediaThumbnailerDidTimeOut(_ mediaThumbnailer: VLCMediaThumbnailer) {
    finish(nil)
  }

  func mediaThumbnailer(
    _ mediaThumbnailer: VLCMediaThumbnailer, didFinishThumbnail thumbnail: CGImage
  ) {
    let rep = NSBitmapImageRep(cgImage: thumbnail)
    finish(rep.representation(using: .jpeg, properties: [.compressionFactor: 0.8]))
  }
}
