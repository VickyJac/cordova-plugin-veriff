import Foundation
import UIKit
import Veriff

/// Cordova bridge for the Veriff iOS SDK (v8+ : MainActor-isolated API).
/// JS: cordova.plugins.Veriff.start(callback, sessionUrl, configuration)
/// Native args: [sessionUrl: String, configuration: Object?]
@objc(VeriffSDKCDV)
class VeriffSDKCDV: CDVPlugin {

    private var proxy: AnyObject?   // keeps the MainActor delegate alive during a session

    @objc(start:)
    func start(_ command: CDVInvokedUrlCommand) {
        let callbackId = command.callbackId ?? ""

        guard let urlString = command.argument(at: 0) as? String,
              let sessionUrl = URL(string: urlString) else {
            sendError("SESSION_ERROR", callbackId: callbackId)
            return
        }
        let config = command.argument(at: 1) as? [String: Any] ?? [:]

        Task { @MainActor [weak self] in
            guard let self = self else { return }
            guard let presenter = self.viewController else {
                self.sendError("UNKNOWN_ERROR", callbackId: callbackId)
                return
            }

            let delegate = VeriffDelegateProxy { [weak self] payload in
                guard let self = self else { return }
                let result = CDVPluginResult(status: CDVCommandStatus_OK, messageAs: payload)
                self.commandDelegate.send(result, callbackId: callbackId)
                self.proxy = nil
            }
            self.proxy = delegate

            let veriff = VeriffSdk.shared
            veriff.delegate = delegate
            veriff.startAuthentication(
                sessionUrl: sessionUrl,
                configuration: VeriffSDKCDV.makeConfiguration(config),
                presentingFrom: presenter
            )
        }
    }

    // MARK: - Configuration

    @MainActor
    private static func makeConfiguration(_ config: [String: Any]) -> VeriffSdk.Configuration {
        let branding = VeriffSdk.Branding()
        let b = config["branding"] as? [String: Any] ?? [:]

        if let c = color(b["background"])            { branding.background = c }
        if let c = color(b["onBackground"])          { branding.onBackground = c }
        if let c = color(b["onBackgroundSecondary"]) { branding.onBackgroundSecondary = c }
        if let c = color(b["onBackgroundTertiary"])  { branding.onBackgroundTertiary = c }
        if let c = color(b["primary"] ?? b["themeColor"]) { branding.primary = c }
        if let c = color(b["onPrimary"])             { branding.onPrimary = c }
        if let c = color(b["secondary"])             { branding.secondary = c }
        if let c = color(b["outline"])               { branding.outline = c }
        if let c = color(b["cameraOverlay"])         { branding.cameraOverlay = c }
        if let c = color(b["onCameraOverlay"])       { branding.onCameraOverlay = c }
        if let r = b["buttonRadius"] as? Double      { branding.buttonRadius = CGFloat(r) }
        if let name = b["logo"] as? String, let img = UIImage(named: name) { branding.logo = img }

        var locale: Locale? = nil
        if let id = config["locale"] as? String, !id.isEmpty { locale = Locale(identifier: id) }

        return VeriffSdk.Configuration(branding: branding, languageLocale: locale)
    }

    /// "#RRGGBB" or "#RRGGBBAA"
    private static func color(_ value: Any?) -> UIColor? {
        guard var hex = value as? String else { return nil }
        hex = hex.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        guard hex.count == 6 || hex.count == 8, let v = UInt64(hex, radix: 16) else { return nil }
        let hasAlpha = hex.count == 8
        let r = CGFloat((v >> (hasAlpha ? 24 : 16)) & 0xFF) / 255
        let g = CGFloat((v >> (hasAlpha ? 16 : 8)) & 0xFF) / 255
        let b = CGFloat((v >> (hasAlpha ? 8 : 0)) & 0xFF) / 255
        let a = hasAlpha ? CGFloat(v & 0xFF) / 255 : 1
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }

    private func sendError(_ code: String, callbackId: String) {
        let payload: [String: Any] = ["status": "STATUS_ERROR", "error": code]
        let result = CDVPluginResult(status: CDVCommandStatus_OK, messageAs: payload)
        commandDelegate.send(result, callbackId: callbackId)
    }
}

// MARK: - Delegate (MainActor-isolated, matches Veriff SDK 8+)

@MainActor
final class VeriffDelegateProxy: NSObject, VeriffSdkDelegate {
    private let onFinish: ([String: Any]) -> Void

    init(onFinish: @escaping ([String: Any]) -> Void) {
        self.onFinish = onFinish
    }

    func sessionDidEndWithResult(_ result: VeriffSdk.Result) {
        switch result.status {
        case .done:
            onFinish(["status": "STATUS_DONE"])
        case .canceled:
            onFinish(["status": "STATUS_CANCELED"])
        case .error(let error):
            onFinish(["status": "STATUS_ERROR", "error": Self.code(for: error)])
        @unknown default:
            onFinish(["status": "STATUS_ERROR", "error": "UNKNOWN_ERROR"])
        }
    }

    /// Mapped by description so it compiles across SDK versions that add/rename error cases.
    private static func code(for error: Any) -> String {
        let d = String(describing: error).lowercased()
        if d.contains("camera")      { return "UNABLE_TO_ACCESS_CAMERA" }
        if d.contains("microphone")  { return "UNABLE_TO_ACCESS_MICROPHONE" }
        if d.contains("network")     { return "NETWORK_ERROR" }
        if d.contains("deprecated") || d.contains("version") { return "UNSUPPORTED_SDK_VERSION" }
        if d.contains("session") || d.contains("server")     { return "SESSION_ERROR" }
        return "UNKNOWN_ERROR"
    }
}
