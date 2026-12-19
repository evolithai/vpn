import Flutter
import NetworkExtension
import UIKit
#if canImport(Core)
import Core
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let appGroupId = "group.com.vpn.evolith"
  private let tunnelBundleId = "com.vpn.evolith.tunnel"
  private var connectionMode = "vpn"
  private var showSpeed = false
  private var coreStarted = false
  private var lastStartError = ""

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "app/android",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }
  }

  private func dataDirectoryPath() -> String {
    if let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupId) {
      let dir = groupURL.appendingPathComponent("evolith", isDirectory: true)
      try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
      return dir.path
    }
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
    let dir = support.appendingPathComponent("evolith", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.path
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "dataDir":
      result(dataDirectoryPath())

    case "startCore":
      startCore(result: result)

    case "isRunning":
      #if canImport(Core)
      result(MobileRunning())
      #else
      result(coreStarted)
      #endif

    case "dashboardAddress":
      #if canImport(Core)
      result(MobileDashboardAddress())
      #else
      result("")
      #endif

    case "lastError":
      #if canImport(Core)
      result(MobileLastError())
      #else
      result(lastStartError)
      #endif

    case "setOn":
      let args = call.arguments as? [String: Any]
      let on = args?["on"] as? Bool ?? false
      setVpnOn(on, result: result)

    case "connectionMode":
      result(connectionMode)

    case "setConnectionMode":
      let args = call.arguments as? [String: Any]
      if let mode = args?["mode"] as? String {
        connectionMode = mode
      }
      result(nil)

    case "showSpeed":
      result(showSpeed)

    case "setShowSpeed":
      let args = call.arguments as? [String: Any]
      showSpeed = args?["on"] as? Bool ?? false
      result(nil)

    case "isTv":
      result(false)

    case "routingCountries":
      let code: String
      if #available(iOS 16.0, *) {
        code = Locale.current.region?.identifier ?? ""
      } else {
        code = Locale.current.regionCode ?? ""
      }
      result([
        "network_country": code.uppercased(),
        "sim_country": code.uppercased(),
      ])

    case "openUrl":
      if let args = call.arguments as? [String: Any],
         let raw = args["url"] as? String,
         let url = URL(string: raw) {
        DispatchQueue.main.async {
          UIApplication.shared.open(url)
        }
      }
      result(nil)

    default:
      result(nil)
    }
  }

  private func startCore(result: @escaping FlutterResult) {
    let dir = dataDirectoryPath()
    #if canImport(Core)
    if MobileRunning() {
      result(nil)
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      var err: NSError?
      let ok = MobileStart(dir, false, &err)
      if ok {
        // Wait until the core's local API has bound its port and written its token.
        for _ in 0..<40 {
          if !MobileDashboardAddress().isEmpty { break }
          Thread.sleep(forTimeInterval: 0.1)
        }
      }
      DispatchQueue.main.async {
        if ok {
          self.coreStarted = true
          self.lastStartError = ""
          result(nil)
        } else {
          self.lastStartError = err?.localizedDescription ?? "core start failed"
          result(FlutterError(code: "core_start_failed", message: self.lastStartError, details: nil))
        }
      }
    }
    #else
    coreStarted = false
    lastStartError = "Core.xcframework is not linked in this build"
    result(nil)
    #endif
  }

  private func setVpnOn(_ on: Bool, result: @escaping FlutterResult) {
    #if canImport(Core)
    if on {
      MobileConnect()
      if !MobileIsOn() { MobileSetOn(true) }
    } else {
      MobileSetOn(false)
    }
    #endif
    NETunnelProviderManager.loadAllFromPreferences { managers, error in
      if let error = error {
        result(FlutterError(code: "vpn_error", message: error.localizedDescription, details: nil))
        return
      }
      let manager = managers?.first ?? NETunnelProviderManager()
      if !on {
        manager.connection.stopVPNTunnel()
        result(nil)
        return
      }
      let proto = (manager.protocolConfiguration as? NETunnelProviderProtocol) ?? NETunnelProviderProtocol()
      proto.providerBundleIdentifier = self.tunnelBundleId
      proto.serverAddress = "Evolith VPN"
      proto.providerConfiguration = ["dataDir": self.dataDirectoryPath()]
      manager.protocolConfiguration = proto
      manager.localizedDescription = "Evolith VPN"
      manager.isEnabled = true
      manager.saveToPreferences { saveErr in
        if let saveErr = saveErr {
          result(FlutterError(code: "vpn_denied", message: saveErr.localizedDescription, details: nil))
          return
        }
        manager.loadFromPreferences { loadErr in
          if let loadErr = loadErr {
            result(FlutterError(code: "vpn_error", message: loadErr.localizedDescription, details: nil))
            return
          }
          do {
            try manager.connection.startVPNTunnel()
            result(nil)
          } catch {
            result(FlutterError(code: "vpn_start_failed", message: error.localizedDescription, details: nil))
          }
        }
      }
    }
  }
}
