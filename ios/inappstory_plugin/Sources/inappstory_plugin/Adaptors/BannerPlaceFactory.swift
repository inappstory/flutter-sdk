import Flutter
import Foundation
@_spi(QAApp) import InAppStorySDK
@_spi(IAS_API) import InAppStorySDK
import UIKit

class BannerPlaceFactory: NSObject, FlutterPlatformViewFactory {
    private var registrar: FlutterPluginRegistrar

    private var bannerManager: BannerPlaceManagerAdaptor
    private var ctaAdaptor: CallToActionCallbackAdaptor

    init(
        registrar: FlutterPluginRegistrar,
        ctaAdaptor: CallToActionCallbackAdaptor
    ) {
        self.registrar = registrar

        self.bannerManager = BannerPlaceManagerAdaptor(
            binaryMessenger: self.registrar.messenger()
        )

        self.ctaAdaptor = ctaAdaptor
        super.init()

        InAppStory.shared.iasBannerEvent = {
            [weak self] in
            guard let self else { return }
            switch $0 {
            case .bannersLoaded(let placeID):
                print(
                    "Banners loaded with place id: \(String(describing: placeID))"
                )
                break
            case .widgetEvent(let bannerData, let name, let data):
                do {
                    try self.bannerManager.onActionWith(
                        bannerData: self.bannerDataToDto(data: bannerData),
                        name: name,
                        data: data
                    )
                } catch {
                    print("Failed to handle widgetEvent: \(error)")
                }
                break
            case .preloaded(_, _):
                break
            case .show(_):
                break
            case .hide(let bannerData):
                do {
                    try self.bannerManager.onBannerHide(
                        bannerData: self.bannerDataToDto(data: bannerData)
                    )
                } catch {
                    print("Failed to handle banner hide event: \(error)")
                }
                break
            case .clickOnButton(let bannerData, let link):
                print("clickOnButton: \(bannerData), \(link)")
                self.ctaAdaptor.callToActionCallbackFlutterApi.callToAction(
                    slideData: nil,
                    url: link,
                    clickAction: nil,
                    completion: { _ in }
                )

                break
            @unknown default:
                print("default")
            }
        }

    }

    func create(
        withFrame frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?
    ) -> FlutterPlatformView {
        return BannerPlaceView(
            frame: frame,
            viewIdentifier: viewId,
            arguments: args,
            bannerPlaceManager: self.bannerManager,
            pluginRegistrar: self.registrar
        )
    }

    /// Implementing this method is only necessary when the `arguments` in `createWithFrame` is not `nil`.
    public func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
        return FlutterStandardMessageCodec.sharedInstance()
    }

    private func bannerDataToDto(data: IASBannerData) -> BannerData {
        return BannerData(
            id: data.id,
            bannerPlace: data.placeID,
            payload: nil,
            extraFields: data.extraFields
        )
    }
}
