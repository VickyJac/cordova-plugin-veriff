import Veriff

@objc(VeriffSDKCDV)
class VeriffSDKCDV: CDVPlugin {
    private static let statusKey = "status"
    private static let statusDone = "STATUS_DONE"
    private static let statusCanceled = "STATUS_CANCELED"
    private static let statusError = "STATUS_ERROR"
    
    private static let errorKey = "error"
    private static let errorUnableToAccessCamera = "UNABLE_TO_ACCESS_CAMERA"
    private static let errorUnableToAccessMicrophone = "UNABLE_TO_ACCESS_MICROPHONE"
    private static let errorNetwork = "NETWORK_ERROR"
    private static let errorSession = "SESSION_ERROR"
    private static let errorUnknown = "UNKNOWN_ERROR"
    private static let deprecatedSDKVersion = "UNSUPPORTED_SDK_VERSION"
    
    fileprivate var veriff: VeriffSdk?
    fileprivate var callbackId: String?
    fileprivate var veriffBranding: VeriffSdk.Branding?
    fileprivate var useCustomIntro: Bool?
    fileprivate var configuration: VeriffSdk.Configuration?

    @objc(start:)
    func start(_ command: CDVInvokedUrlCommand) {
        callbackId = command.callbackId
        // Check if the required VeriffSDK session url is available
        guard let sessionUrl = command.arguments[0] as? String else {
            returnError(message: VeriffSDKCDV.errorUnknown)
            return
        }
        // Check if any configuration is provided
        if let config = command.arguments[1] as? [String: Any] {
            // Check if Branding is provided
            if let brandingDict = config["branding"] as? [String: Any] {
                let branding = VeriffSdk.Branding()
                branding.logo = loadImage(name: brandingDict["logo"] as? String)
                branding.background = brandingDict.color(for: "background")
                branding.onBackground = brandingDict.color(for: "onBackground")
                branding.onBackgroundSecondary = brandingDict.color(for: "onBackgroundSecondary")
                branding.onBackgroundTertiary = brandingDict.color(for: "onBackgroundTertiary")
                branding.primary = brandingDict.color(for: "primary")
                branding.onPrimary = brandingDict.color(for: "onPrimary")
                branding.secondary = brandingDict.color(for: "secondary")
                branding.onSecondary = brandingDict.color(for: "onSecondary")
                branding.cameraOverlay = brandingDict.color(for: "cameraOverlay")
                branding.onCameraOverlay = brandingDict.color(for: "onCameraOverlay")
                branding.onCameraOverlaySecondary = brandingDict.color(for: "onCameraOverlaySecondary")
                branding.outline = brandingDict.color(for: "outline")
                branding.error = brandingDict.color(for: "error")
                branding.success = brandingDict.color(for: "success")
                branding.feedbackSuccessBackground = brandingDict.color(for: "feedbackSuccess")
                branding.onFeedbackSuccess = brandingDict.color(for: "onFeedbackSuccess")
                branding.feedbackErrorBackground = brandingDict.color(for: "feedbackError")
                branding.onFeedbackError = brandingDict.color(for: "onFeedbackError")
                branding.buttonRadius = (brandingDict["buttonRadius"] as? Double).map { CGFloat($0) }
                if
                    let font = brandingDict["iOSFont"] as? [String: Any],
                    let regular = font["regular"] as? String,
                    let medium = font["medium"] as? String,
                    let bold = font["bold"] as? String
                {
                    branding.font = Veriff.VeriffSdk.Branding.Font(regular: regular,
                                                                   medium: medium,
                                                                   bold: bold)
                }
                veriffBranding = branding
            }
            var locale: Locale?
            if let localeIdentifier = config["locale"] as? String {
                locale = Locale(identifier: localeIdentifier)
            }
            configuration = VeriffSdk.Configuration(
                branding: veriffBranding,
                languageLocale: locale
            )
            if let useCustomIntro = config["customIntroScreen"] as? Bool {
                configuration?.customIntroScreen = useCustomIntro
            }
            configuration?.vendorDataProvider = { _ in config["vendorData"] as? String }
        } else {
            // no config provided, proceeding with empty configuration
        }

        DispatchQueue.main.async { [configuration] in
            let veriff = VeriffSdk.shared
            veriff.delegate = self
            veriff.implementationType = .cordova
            veriff.startAuthentication(sessionUrl: sessionUrl, configuration: configuration)
        }
    }
    
    fileprivate func loadImage(name: String?) -> UIImage? {
        guard let id = name else {
            return nil
        }
        return UIImage(named:id)
    }
}

extension VeriffSDKCDV: @preconcurrency VeriffSdkDelegate{
    
    func sessionDidEndWithResult(_ result: VeriffSdk.Result) {
        switch result.status {
        case .done:
            returnResult(message: VeriffSDKCDV.statusDone)
            break
        case .canceled:
            returnResult(message: VeriffSDKCDV.statusCanceled)
            break
        case .error(let error):
            switch error {
            case .cameraUnavailable:
                returnError(message:VeriffSDKCDV.errorUnableToAccessCamera)
                break
            case .microphoneUnavailable:
                returnError(message:VeriffSDKCDV.errorUnableToAccessMicrophone)
                break
            case .networkError, .uploadError:
                returnError(message:VeriffSDKCDV.errorNetwork)
                break
            case .serverError, .videoFailed, .localError:
                returnError(message:VeriffSDKCDV.errorSession)
                break
            case .unknown:
                returnError(message:VeriffSDKCDV.errorUnknown)
                break
            case .deprecatedSDKVersion:
                returnError(message:VeriffSDKCDV.deprecatedSDKVersion)
                break
            default:
                returnError(message:VeriffSDKCDV.errorUnknown)
                break
            }
            break
        }
    }
    
    private func returnError(message: String) {
        let errorObject = [VeriffSDKCDV.errorKey: message]
        let pluginResult = CDVPluginResult(status: CDVCommandStatus_ERROR, messageAs: errorObject)
        commandDelegate.send(pluginResult, callbackId: callbackId)
    }
    private func returnResult(message: String){
        let resultObject = [VeriffSDKCDV.statusKey: message]
        let pluginResult = CDVPluginResult(status: CDVCommandStatus_OK, messageAs: resultObject)
        commandDelegate.send(pluginResult, callbackId: callbackId)
    }
    // Required by VeriffSDK 9+ protocol. NFC not used, so these are empty.
   func nfcDataExtracted(_ data: VeriffSdk.NFCData) { }
   func nfcDataExtractionFailed() { }

}

private extension Dictionary where Key == String, Value == Any {

    func color(for key: String) -> UIColor? {
        guard var hexcolor = self[key] as? String else { return nil }
        if hexcolor.starts(with: "#") {
            hexcolor = String(hexcolor.dropFirst())
        }
        var color: UInt64 = 0
        Scanner(string: hexcolor).scanHexInt64(&color)
        var a: CGFloat = 1
        if hexcolor.count > 7 {
            // #rrggbbaa
            a = CGFloat(color & 0xff) / 255.0
            color = color >> 8
        }
        let r = CGFloat((color >> 16) & 0xff) / 255.0
        let g = CGFloat((color >> 8) & 0xff) / 255.0
        let b = CGFloat(color & 0xff) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: a)
    }
}
