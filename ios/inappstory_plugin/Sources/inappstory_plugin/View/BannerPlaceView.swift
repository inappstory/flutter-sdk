import Flutter
@_spi(QAApp) import InAppStorySDK
@_spi(IAS_API) import InAppStorySDK
import UIKit

class BannerPlaceView: NSObject, FlutterPlatformView, BannerViewHostApi {

    private var _bannersView: IASBannersView?

    private weak var bannerPlaceManagerAdaptor: BannerPlaceManagerAdaptor?
    private var callbackFlutterApi: BannerPlaceCallbackFlutterApi?

    private weak var registrar: FlutterPluginRegistrar?

    private var _view: UIView?

    private var placeId: String
    private var bannerWidgetId: String
    private var isGrid = false
    private var isList = false

    private var bannersAppearance: IASBannersAppearance?

    private var loadBannerPlaceToken: UUID?
    private var reloadBannerPlaceToken: UUID?
    private var preloadBannerPlaceToken: UUID?
    private var showNextToken: UUID?
    private var showPreviousToken: UUID?
    private var showByIndexToken: UUID?
    private var pauseAutoscrollToken: UUID?
    private var resumeAutoscrollToken: UUID?
    private var setInteractionToken: UUID?
    private var onActionWith: UUID?
    private var onBannerHide: UUID?
    private var loadErrorToken: UUID?
    private var preloadErrorToken: UUID?
    private var isInteractionEnabled: Bool = true

    init(
        frame: CGRect,
        viewIdentifier viewId: Int64,
        arguments args: Any?,
        bannerPlaceManager bannerManager: BannerPlaceManagerAdaptor,
        pluginRegistrar registrar: FlutterPluginRegistrar
    ) {
        _view = UIView()

        self.placeId = (args as! [String: Any])["placeId"] as! String
        bannerWidgetId =
            (args as! [String: Any])["bannerWidgetId"] as! String

        self.bannerPlaceManagerAdaptor = bannerManager

        self.registrar = registrar

        super.init()
        // iOS views can be created here

        BannerViewHostApiSetup.setUp(
            binaryMessenger: registrar.messenger(),
            api: self,
            messageChannelSuffix: bannerWidgetId
        )

        self.loadBannerPlaceToken = self.bannerPlaceManagerAdaptor?.subscribe(
            LoadBannerPlace()
        ) {
            [weak self]
            payload in
            guard let self else { return }
            if payload == self.placeId {
                self._bannersView?.create()
            }
        }

        self.reloadBannerPlaceToken = self.bannerPlaceManagerAdaptor?.subscribe(
            ReloadBannerPlace()
        ) {
            [weak self]
            payload in
            guard let self else { return }
            if payload == self.placeId {
                self._bannersView?.refresh()
            }
        }
        self.preloadBannerPlaceToken = self.bannerPlaceManagerAdaptor?
            .subscribe(
                PreloadBannerPlace()
            ) {
                [weak self]
                payload in
                guard let self else { return }
                if payload == self.placeId {
                    DispatchQueue.main.async {
                        InAppStory.shared
                            .preloadBanners(placeID: self.placeId) {
                                [weak self]
                                result in
                                guard let self else { return }
                                do {
                                    if try result.get() {
                                        self.callbackFlutterApi?
                                            .onBannerPlacePreloaded(
                                                completion: { _ in }
                                            )
                                    } else {
                                        self.callbackFlutterApi?
                                            .onBannerPlacePreloadedError(
                                                completion: { _ in }
                                            )
                                    }
                                } catch {
                                    self.callbackFlutterApi?
                                        .onBannerPlacePreloadedError(
                                            completion: { _ in }
                                        )
                                    print(
                                        "Failed to preload banner for placeId: \(self.placeId), error: \(error)"
                                    )
                                }
                            }
                    }
                }
            }
        self.showNextToken = self.bannerPlaceManagerAdaptor?
            .subscribe(ShowNext()) {
                [weak self]
                payload in
                guard let self else { return }
                if payload == self.placeId {
                    self._bannersView?.showNext()
                }
            }
        self.showPreviousToken = self.bannerPlaceManagerAdaptor?
            .subscribe(ShowPrevious()) {
                [weak self]
                payload in
                guard let self else { return }
                if payload == self.placeId {
                    self._bannersView?.showPrevious()
                }
            }
        self.showByIndexToken = self.bannerPlaceManagerAdaptor?
            .subscribe(ShowByIndex()) {
                [weak self]
                payload in
                guard let self else { return }
                if payload.placeId == self.placeId {
                    self._bannersView?.showBannerWith(index: Int(payload.index))
                }
            }
        self.pauseAutoscrollToken = self.bannerPlaceManagerAdaptor?.subscribe(
            PauseAutoscroll()
        ) {
            [weak self]
            payload in
            guard let self else { return }
            if payload == self.placeId {
                self._bannersView?.pause()
            }
        }
        self.resumeAutoscrollToken = self.bannerPlaceManagerAdaptor?.subscribe(
            ResumeAutoscroll()
        ) {
            [weak self]
            payload in
            guard let self else { return }
            if payload == self.placeId {
                self._bannersView?.resume()
            }
        }
        self.setInteractionToken = self.bannerPlaceManagerAdaptor?.subscribe(
            SetInteraction()
        ) {
            [weak self]
            payload in
            guard let self else { return }
            if payload.placeId == self.placeId {
                self.updateInteraction(payload.isInteractionEnabled)
            }
        }
        self.onActionWith = self.bannerPlaceManagerAdaptor?.subscribe(
            OnActionWith()
        ) {
            [weak self]
            payload in
            guard let self else { return }
            if payload.bannerData.bannerPlace != self.placeId {
                return
            }
            DispatchQueue.main.async {
                [weak self] in
                guard let self else { return }
                self.callbackFlutterApi?.onActionWith(
                    bannerData: payload.bannerData,
                    widgetEventName: payload.name,
                    widgetData: payload.data,
                    completion: { _ in }
                )
            }
        }
        self.onBannerHide = self.bannerPlaceManagerAdaptor?.subscribe(
            OnBannerHide()
        ) {
            [weak self]
            payload in
            guard let self else { return }
            if payload.bannerPlace != self.placeId {
                return
            }
            DispatchQueue.main.async {
                [weak self] in
                guard let self else { return }
                self.callbackFlutterApi?.onBannerHide(
                    bannerData: payload,
                    completion: { _ in }
                )
            }
        }
        self.loadErrorToken = self.bannerPlaceManagerAdaptor?.subscribe(
            BannerPlaceLoadError()
        ) {
            [weak self] payload in
            guard let self else { return }
            if payload.placeId == nil || payload.placeId == self.placeId {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.callbackFlutterApi?.onBannerPlaceLoadError(
                        message: payload.message,
                        completion: { _ in }
                    )
                }
            }
        }
        self.preloadErrorToken = self.bannerPlaceManagerAdaptor?.subscribe(
            BannerPlacePreloadError()
        ) {
            [weak self] payload in
            guard let self else { return }
            if payload == self.placeId {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.callbackFlutterApi?.onBannerPlacePreloadedError(
                        completion: { _ in }
                    )
                }
            }
        }
        self.callbackFlutterApi = BannerPlaceCallbackFlutterApi(
            binaryMessenger: registrar.messenger(),
            messageChannelSuffix: bannerWidgetId
        )
        if let _view {
            createNativeView(view: _view, args: args! as! [String: Any])
        } else {
            _view = UIView()
            createNativeView(view: _view!, args: args! as! [String: Any])
        }
        if let args = args as? [String: Any] {
            let autoLoad = args["autoLoad"] as? Bool ?? true
            if autoLoad {
                self._bannersView?.create()
            }
        }
    }

    func view() -> UIView {
        return _view ?? UIView()
    }

    func createNativeView(view _view: UIView, args _args: [String: Any]) {
        isGrid = (_args["layoutType"] as? String) == "grid"
        isList = (_args["layoutType"] as? String) == "list"

        let shouldLoop = _args["loop"] as? Bool
        let sideInset = _args["bannerOffset"] as? NSNumber
        let interItemSpacing = _args["bannersGap"] as? NSNumber
        let cornerRadius = _args["cornerRadius"] as? NSNumber

        if isList {
            self.bannersAppearance = IASBannersAppearance(
                layoutType: .verticalList,
                sideInset: CGFloat(
                    (_args["listEdgePadding"] as? NSNumber)?.doubleValue ?? 0
                ),
                interItemSpacing: CGFloat(
                    (_args["listVerticalGap"] as? NSNumber)?.doubleValue ?? 8
                ),
                cornerRadius: CGFloat(
                    (_args["listCornerRadius"] as? NSNumber)?.doubleValue ?? 16
                )
            )
        } else if isGrid {
            let horizontalGap = _args["gridHorizontalGap"] as? NSNumber
            let verticalGap = _args["gridVerticalGap"] as? NSNumber
            let gridCornerRadius = _args["gridCornerRadius"] as? NSNumber
            let columnCount = (_args["gridColumns"] as? NSNumber)?.intValue
                ?? (_args["gridColumnCount"] as? NSNumber)?.intValue
                ?? 2
            self.bannersAppearance = IASBannersAppearance(
                layoutType: .tilesList,
                cornerRadius: CGFloat(gridCornerRadius?.doubleValue ?? 16),
                columnSpacing: CGFloat(horizontalGap?.doubleValue ?? 8),
                rowSpacing: CGFloat(verticalGap?.doubleValue ?? 8),
                columnCount: columnCount
            )
        } else if shouldLoop != nil && sideInset != nil && interItemSpacing != nil
            && cornerRadius != nil
        {
            self.bannersAppearance = IASBannersAppearance(
                shouldLoop: shouldLoop!,
                sideInset: CGFloat(sideInset!),
                interItemSpacing: CGFloat(interItemSpacing!),
                cornerRadius: CGFloat(cornerRadius!)
            )
        }

        createBannerView()

        _view.addSubview(_bannersView!)

        var allConstraints: [NSLayoutConstraint] = []  // настройка констрайнов
        let horConstraint = NSLayoutConstraint.constraints(
            withVisualFormat: "H:|-(0)-[_bannersView]-(0)-|",
            options: [.alignAllLeading, .alignAllTrailing],
            metrics: nil,
            views: ["_bannersView": _bannersView!]
        )
        allConstraints += horConstraint
        let vertConstraint = NSLayoutConstraint.constraints(
            withVisualFormat: "V:|-(0)-[_bannersView]-(0)-|",
            options: [.alignAllTop, .alignAllBottom],
            metrics: nil,
            views: ["_bannersView": _bannersView!]
        )
        allConstraints += vertConstraint
        NSLayoutConstraint.activate(allConstraints)
    }

    func createBannerView() {
        if self._bannersView != nil {
            self._bannersView?.removeFromSuperview()
            self._bannersView = nil
        }
        if self.bannersAppearance != nil {

            self._bannersView = IASBannersView(
                placeID: self.placeId,
                appearance: self.bannersAppearance!,
                frame: .zero
            )
        } else {
            self._bannersView = IASBannersView(
                placeID: self.placeId,
                appearance: .init(),
                frame: .zero
            )
        }
        self._bannersView?.translatesAutoresizingMaskIntoConstraints = false
        self._bannersView?.bannersDidUpdated = {
            [weak self] isContent, count, listHeight in
            guard let self else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                let finalCount = (isContent && count > 0) ? count : 0
                let finalHeight = (isContent && count > 0) ? listHeight : 0
                self.callbackFlutterApi?.onBannerPlaceLoaded(
                    size: Int64(finalCount),
                    widgetHeight: Int64(finalHeight),
                    completion: { _ in }
                )
            }
        }

        self._bannersView?.isUserInteractionEnabled = self.isInteractionEnabled
        self._bannersView?.bannersDidScroll = { [weak self] index in
            guard let self else { return }
            guard !self.isGrid && !self.isList else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.callbackFlutterApi?.onBannerScroll(
                    index: Int64(index),
                    completion: { _ in }
                )
            }
        }
    }

    func setInteraction(isInteractionEnabled: Bool) throws {
        updateInteraction(isInteractionEnabled)
    }

    private func updateInteraction(_ isInteractionEnabled: Bool) {
        self.isInteractionEnabled = isInteractionEnabled
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self._view?.isUserInteractionEnabled = isInteractionEnabled
            self._bannersView?.isUserInteractionEnabled = isInteractionEnabled
        }
    }

    func changeBannerPlaceId(newPlaceId: String) throws {
        self.placeId = newPlaceId
        createBannerView()
        guard let bannersView = _bannersView, let view = _view else { return }
        _view?.addSubview(_bannersView!)
        NSLayoutConstraint.activate([
            bannersView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bannersView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bannersView.topAnchor.constraint(equalTo: view.topAnchor),
            bannersView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        _bannersView?.create()
    }

    func deInitBannerPlace() throws {
        clearBannerPlaceView()
        if let registrar = self.registrar {
            BannerViewHostApiSetup.setUp(
                binaryMessenger: registrar.messenger(),
                api: nil,
                messageChannelSuffix: self.bannerWidgetId
            )
        }
    }

    deinit {
        clearBannerPlaceView()
    }

    func clearBannerPlaceView() {
        if _bannersView != nil {
            self._bannersView?.bannersDidUpdated = nil
            self._bannersView?.bannersDidScroll = nil
            self._bannersView?.removeFromSuperview()
            _bannersView = nil
        }
        self._view?.removeFromSuperview()

        self._view = nil

        self.callbackFlutterApi = nil

        if let loadBannerPlaceToken = self.loadBannerPlaceToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(loadBannerPlaceToken)
        }
        if let reloadBannerPlaceToken = self.reloadBannerPlaceToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(reloadBannerPlaceToken)
        }
        if let pauseAutoscrollToken = self.pauseAutoscrollToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(pauseAutoscrollToken)
        }
        if let resumeAutoscrollToken = self.resumeAutoscrollToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(resumeAutoscrollToken)
        }
        if let setInteractionToken = self.setInteractionToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(setInteractionToken)
        }
        if let preloadBannerPlaceToken = self.preloadBannerPlaceToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(preloadBannerPlaceToken)
        }
        if let showNextToken = self.showNextToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(showNextToken)
        }
        if let showPreviousToken = self.showPreviousToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(showPreviousToken)
        }
        if let showByIndexToken = self.showByIndexToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(showByIndexToken)
        }
        if let onActionWith = self.onActionWith {
            self.bannerPlaceManagerAdaptor?.unsubscribe(onActionWith)
        }
        if let onBannerHide = self.onBannerHide {
            self.bannerPlaceManagerAdaptor?.unsubscribe(onBannerHide)
        }
        if let loadErrorToken = self.loadErrorToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(loadErrorToken)
        }
        if let preloadErrorToken = self.preloadErrorToken {
            self.bannerPlaceManagerAdaptor?.unsubscribe(preloadErrorToken)
        }
        self.bannerPlaceManagerAdaptor = nil
    }
}
