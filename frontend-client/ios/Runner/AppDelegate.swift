import UIKit
import Flutter

private final class ProximityStreamHandler: NSObject, FlutterStreamHandler {
  private var eventSink: FlutterEventSink?
  private var monitoringDesired = false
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
    if monitoringDesired && UIDevice.current.isProximityMonitoringEnabled {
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
    monitoringDesired = enabled
    if enabled {
      return activateProximityMonitoring()
    }
    pauseProximityMonitoring()
    return !UIDevice.current.isProximityMonitoringEnabled
  }

  func pauseForResignActive() {
    pauseProximityMonitoring()
  }

  func restoreIfDesired() {
    guard monitoringDesired else { return }
    _ = activateProximityMonitoring()
  }

  private func activateProximityMonitoring() -> Bool {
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
      if isNear != lastReportedNear {
        lastReportedNear = isNear
        eventSink?(isNear)
      }
    } else {
      monitoringDesired = false
      removeProximityObserverIfNeeded()
    }
    return isMonitoringActive
  }

  private func pauseProximityMonitoring() {
    removeProximityObserverIfNeeded()
    UIDevice.current.isProximityMonitoringEnabled = false
    if lastReportedNear {
      lastReportedNear = false
      eventSink?(false)
    }
  }

  @objc private func proximityStateDidChange(_ notification: Notification) {
    let emit = { [weak self] in
      guard let self = self else { return }
      guard self.monitoringDesired, self.isObserverRegistered else { return }
      let isNear = UIDevice.current.proximityState
      guard isNear != self.lastReportedNear else { return }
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
    proximityHandler.pauseForResignActive()
    super.applicationWillResignActive(application)
  }

  override func applicationDidBecomeActive(_ application: UIApplication) {
    super.applicationDidBecomeActive(application)
    proximityHandler.restoreIfDesired()
  }
}
