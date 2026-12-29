import CoreNFC
import Darwin
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let deviceSecurityChannelName = "prro/device_security"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)

    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: deviceSecurityChannelName,
        binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        guard call.method == "collect" else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard let self = self else {
          result(
            FlutterError(
              code: "unavailable",
              message: "AppDelegate is no longer available",
              details: nil
            )
          )
          return
        }
        result(self.collectDeviceSecurity())
      }
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func collectDeviceSecurity() -> [String: Any] {
    return [
      "platform": "ios",
      "osVersion": UIDevice.current.systemVersion,
      "hasNfc": NFCNDEFReaderSession.readingAvailable,
      "isCompromised": isJailbroken(),
      "isDeveloperModeEnabled": isDeveloperModeEnabled(),
      "isDebugModeEnabled": isDebuggerAttached(),
    ]
  }

  private func isJailbroken() -> Bool {
    if let dyld = ProcessInfo.processInfo.environment["DYLD_INSERT_LIBRARIES"],
      !dyld.isEmpty
    {
      return true
    }

    let suspiciousPaths = [
      "/Applications/Cydia.app",
      "/Applications/Sileo.app",
      "/Applications/Zebra.app",
      "/Library/MobileSubstrate/MobileSubstrate.dylib",
      "/Library/MobileSubstrate/DynamicLibraries",
      "/usr/sbin/sshd",
      "/usr/bin/ssh",
      "/usr/libexec/sftp-server",
      "/etc/apt",
      "/etc/ssh/sshd_config",
      "/private/var/lib/apt",
      "/private/var/lib/cydia",
      "/private/var/lib/dpkg/status",
      "/var/lib/cydia",
      "/var/jb",
      "/bin/bash",
    ]
    for path in suspiciousPaths where FileManager.default.fileExists(atPath: path) {
      return true
    }

    let jailbreakSchemes = [
      "cydia://package/com.example.package",
      "sileo://package/com.example.package",
      "zbra://packages/com.example.package",
    ]
    for scheme in jailbreakSchemes {
      if let url = URL(string: scheme), UIApplication.shared.canOpenURL(url) {
        return true
      }
    }

    if access("/private/var/mobile/Library/Preferences", W_OK) == 0 {
      return true
    }

    return false
  }

  private func isDeveloperModeEnabled() -> Bool {
    var value: Int32 = 0
    var size = MemoryLayout<Int32>.size
    let result = sysctlbyname(
      "security.mac.amfi.developer_mode_status",
      &value,
      &size,
      nil,
      0
    )
    return result == 0 && value == 1
  }

  private func isDebuggerAttached() -> Bool {
    var info = kinfo_proc()
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
    var size = MemoryLayout<kinfo_proc>.stride
    let result = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
    return result == 0 && (info.kp_proc.p_flag & P_TRACED) != 0
  }
}
