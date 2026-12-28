import Cocoa
import FlutterMacOS

/// Receives macOS 27 direct-touch contacts from the Erhai touchscreen.
/// AppKit only hands direct touches to a gesture recognizer; FlutterView itself
/// opts into indirect (trackpad) touches only.
final class DirectTouchRecognizer: NSGestureRecognizer {
  var onTouches: ((String, Int, CGPoint) -> Void)?

  private func send(_ event: NSEvent, _ phase: String, _ mask: NSTouch.Phase) {
    guard let view = view else { return }
    for touch in event.touches(matching: mask, in: view) {
      let location = touch.location(in: view)
      // AppKit views are bottom-left based, Flutter pointer coordinates are
      // logical pixels from the top-left of the Flutter view.
      let point = CGPoint(x: location.x, y: view.bounds.height - location.y)
      onTouches?(phase, (touch.identity as! NSObject).hash, point)
    }
  }

  override func touchesBegan(with event: NSEvent) {
    send(event, "began", .began)
    state = .began
  }

  override func touchesMoved(with event: NSEvent) {
    send(event, "moved", .moved)
  }

  override func touchesEnded(with event: NSEvent) {
    send(event, "ended", .ended)
    if event.touches(matching: .touching, in: view).isEmpty {
      state = .ended
    }
  }

  override func touchesCancelled(with event: NSEvent) {
    send(event, "cancelled", .cancelled)
    state = .cancelled
  }
}

class MainFlutterWindow: NSWindow {
  private var directTouchChannel: FlutterMethodChannel?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController.init()
    // 先不显示窗口
    self.isReleasedWhenClosed = false
    self.contentViewController = flutterViewController
    self.setFrame(self.frame, display: true)

    // Keep a system material base beneath Flutter's Apple glass layout.
    self.isOpaque = true
    self.backgroundColor = .windowBackgroundColor

    RegisterGeneratedPlugins(registry: flutterViewController)

    // Bridge direct touchscreen contacts into Dart. The Dart side turns these
    // into PointerDeviceKind.touch events, preserving multi-touch semantics.
    directTouchChannel = FlutterMethodChannel(
      name: "com.piliplus.badapple/direct_touch",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    )
    directTouchChannel?.setMethodCallHandler { call, result in
      result(nil)
    }
    let directTouch = DirectTouchRecognizer(target: nil, action: nil)
    directTouch.allowedTouchTypes = .direct
    directTouch.onTouches = { [weak self] phase, id, point in
      self?.directTouchChannel?.invokeMethod("touch", arguments: [
        "phase": phase,
        "id": id,
        "x": point.x,
        "y": point.y,
      ])
    }
    flutterViewController.view.addGestureRecognizer(directTouch)

    // 监听首帧渲染完成再显示窗口
    NotificationCenter.default.addObserver(
      forName: NSNotification.Name("io.flutter.embedding.engine.firstFrame"),
      object: flutterViewController.engine, queue: .main
    ) { [weak self] _ in
      self?.makeKeyAndOrderFront(nil)
      NSApp.activate(ignoringOtherApps: true)
    }
    // 不在这里调用 makeKeyAndOrderFront
    super.awakeFromNib()
  }
}
