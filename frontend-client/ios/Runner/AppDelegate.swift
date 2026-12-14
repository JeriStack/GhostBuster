import UIKit
import Flutter

private final class ProximityStreamHandler: NSObject, FlutterStreamHandler {
  private var eventSink: FlutterEventSink?
  private var isObserverRegistered = false
  private var lastReportedNear = false

  deinit {
    removeProximityObserverIfNeeded()
  }

  private func removeProximityObserverIfNeeded() {
    guard isObserverRegistered else { return }
    NotificationCenter.default.removeObserver(
      self,
      name: UIDevice.proximityStateDidChangeNotification,
      object: UIDevice.current
    )
    isObserverRegistered = false
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    self.eventSink = events
    if UIDevice.current.isProximityMonitoringEnabled {
      let isNear = UIDevice.current.proximityState
      lastReportedNear = isNear
      events(isNear)
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    self.eventSink = nil
    _ = setMonitoringEnabled(false)
    return nil
  }

  func setMonitoringEnabled(_ enabled: Bool) -> Bool {
    if enabled {
      UIDevice.current.isProximityMonitoringEnabled = true
      let isMonitoringActive = UIDevice.current.isProximityMonitoringEnabled
      if isMonitoringActive {
        if !isObserverRegistered {
          NotificationCenter.default.addObserver(
            self,
            selector: #selector(proximityStateDidChange(_:)),
            name: UIDevice.proximityStateDidChangeNotification,
            object: UIDevice.current
          )
          isObserverRegistered = true
        }
        let isNear = UIDevice.current.proximityState
        lastReportedNear = isNear
        eventSink?(isNear)
      } else {
        removeProximityObserverIfNeeded()
      }
      return isMonitoringActive == enabled
    }

    removeProximityObserverIfNeeded()
    UIDevice.current.isProximityMonitoringEnabled = false
    if lastReportedNear {
      lastReportedNear = false
      eventSink?(false)
    }
    return UIDevice.current.isProximityMonitoringEnabled == enabled
  }

  @objc private func proximityStateDidChange(_ notification: Notification) {
    let emit = { [weak self] in
      guard let self = self else { return }
      let isNear = UIDevice.current.proximityState
      self.lastReportedNear = isNear
      self.eventSink?(isNear)
    }
    if Thread.isMainThread {
      emit()
    } else {
      DispatchQueue.main.async(execute: emit)
    }
  }
}

@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  private let proximityHandler = ProximityStreamHandler()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let screenChannel = FlutterMethodChannel(
        name: "ghostbuster/screen",
        binaryMessenger: controller.binaryMessenger
      )
      screenChannel.setMethodCallHandler { [weak self] call, result in
        switch call.method {
        case "setKeepScreenOn":
          let enabled = (call.arguments as? Bool) ?? false
          UIApplication.shared.isIdleTimerDisabled = enabled
          result(nil)
        case "setProximityMonitoringEnabled":
          let enabled = (call.arguments as? Bool) ?? false
          let applied = self?.proximityHandler.setMonitoringEnabled(enabled) ?? false
          result(applied)
        default:
          result(FlutterMethodNotImplemented)
        }
      }

      let proximityChannel = FlutterEventChannel(
        name: "ghostbuster/proximity",
        binaryMessenger: controller.binaryMessenger
      )
      proximityChannel.setStreamHandler(proximityHandler)
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationWillResignActive(_ application: UIApplication) {
    _ = proximityHandler.setMonitoringEnabled(false)
    super.applicationWillResignActive(application)
  }
}
