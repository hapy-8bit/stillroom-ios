import SwiftUI
import UniformTypeIdentifiers

struct OneTapeRoot: View {
    @StateObject var store = OneTapeStore()
    @StateObject var music: OneTapeMusicStore
    @StateObject private var orientation = OneTapeOrientationMonitor()
    @StateObject var opening = OneTapeOpeningStore()
    @StateObject var purchases = OneTapePurchaseStore()
    @StateObject var drawingStore = OneTapeDrawingStore()
    @StateObject var artworkStore = OneTapeArtworkStore()
    @ObservedObject var duoCoordinator = OneTapeDuoOrientationCoordinator.shared
    @State private var hasOpenedLibrary = false
    @State private var hasOpenedInsights = false
    @State private var albumCoverPickerVisible = false
    @State private var albumCoverTargetID: String?
    @State var bodyArtworkColor: OneTapeTransportMaterial.RGB?
    @State var drawingRequest: OneTapeDrawingWorkflowRequest?
    @State var halftoneRequest: OneTapeHalftoneWorkflowRequest?
    @State var drawingOperationNotice: String?
    @State var viewportSize: CGSize = CGSize(width: 393, height: 852)
    @State private var rootSafeAreaInsets: EdgeInsets = EdgeInsets(top: 59, leading: 0, bottom: 34, trailing: 0)
    @State var isTapeFlipped = false
    @State var duoFullCustomiseGridVisible = false
    @State private var flipAudioTask: Task<Void, Never>?
    @State private var sourcesDetent: PresentationDetent = .medium

    @MainActor
    init(music: OneTapeMusicStore? = nil) {
        let resolved = music ?? OneTapeMusicStore()
        _music = StateObject(wrappedValue: resolved)
        OneTapeWidgetCommandBridge.shared.attach(resolved)
    }
    // Held via @State rather than @StateObject so 30Hz tilt updates only
    // invalidate leaf foil/body views instead of re-evaluating root chrome.
    @State var tiltMonitor = OneTapeTiltMonitor()
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var menuAnimation: Animation? { reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.86) }
    private var pageCrossfadeAnimation: Animation? { reduceMotion ? nil : .easeOut(duration: 0.20) }

    var body: some View {
        GeometryReader { geometry in
            let rootReserved = OneTapeDuoReservedRegionReader.snapshot(from: geometry)
            let coverTopAvoid = rootReserved.topBarHorizontalAvoidance(
                in: geometry.size,
                barTopY: 20,
                barHeight: 50,
                baseInset: 24,
                clearanceGap: 14
            )
            let topControlsTrailingPadding: CGFloat = {
                if duoShape.isDuoFront {
                    return rootReserved.occlusionFrames.isEmpty ? 76 : coverTopAvoid.trailing
                }
                return 27
            }()

            ZStack(alignment: .bottomLeading) {
                Color.black.ignoresSafeArea()
                if opening.isVisible {
                    OneTapeOpeningBackdrop(opening: opening, reducedMotion: reduceMotion)
                }
                Group {
                    if duoShape.isDuoOpen {
                        duoOpenPlayer(in: geometry)
                    } else {
                        OneTapePlayerFace(
                            appearance: store.appearance,
                            readout: readout,
                            lyricsState: music.lyricsService.state,
                            cassetteReadout: cassetteReadout,
                            customPrint: resolvedCustomPrint,
                            artwork: currentArtwork,
                            artworkColor: bodyArtworkColor,
                            visualization: music.player.visualization,
                            tiltMonitor: tiltMonitor,
                            tapeProgress: OneTapeTapeGeometry.progress(queueIDs: music.player.queue.ids,
                                tracks: music.player.tracks, currentID: music.player.currentTrack?.id,
                                position: music.player.position),
                            quarterTurns: duoShape.isDuoFront ? 0 : orientation.quarterTurns,
                            trackChangeMotionRate: music.player.tapeTrackMotionRate,
                            openingPose: opening.playerPose(reducedMotion: reduceMotion),
                            playbackMode: music.player.playbackMode,
                            glassInteractionEnabled: !opening.isVisible && !store.presentation.customizationVisible && store.panel == nil,
                            onGlass: {
                                if store.presentation.customizationVisible {
                                    withAnimation(menuAnimation) { store.toggleMenu() }
                                } else {
                                    store.toggleMenu()
                                }
                            },
                            onLCD: {
                                if readout.hasTrack { store.cycleScreen() }
                                else { store.present(.studio) }
                            },
                            onTransport: transport,
                            onSetGlassOpen: store.setGlassOpen,
                            onBeginWind: music.beginWindingForTape,
                            onEndWind: { music.endWindingForTape(resume: $0) },
                            onPlaybackMode: music.cyclePlaybackModeForTape,
                            onPlayPressBegan: music.player.warmForUpcomingPlay,
                            onQuickCustomise: { tab in
                                isTapeFlipped = false
                                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.75)
                                let resolved = (!activePlayerHasLCD && tab == .screen) ? .tape : tab
                                withAnimation(menuAnimation) { store.openCustomization(tab: resolved) }
                            },
                            isTapeFlipped: store.appearance.tapeStyle.supports3DFlip && isTapeFlipped,
                            customizingTab: (!opening.isVisible && store.presentation.customizationVisible)
                                ? store.customizationTab : nil,
                            safeAreaTop: geometry.safeAreaInsets.top,
                            form: duoShape.playerForm,
                            onCustomisePartTap: { tab in
                                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84)) {
                                    store.customizationTab = tab
                                }
                            }
                        )
                    }
                }
                .ignoresSafeArea(.container)
                    .opacity(opening.isVisible || store.presentation.destination == .player ? 1 : 0)
                    .allowsHitTesting(store.presentation.destination == .player)
                    .accessibilityHidden(store.presentation.destination != .player)
                    // Keep visual reel and screen animation running behind the
                    // translucent customization sheet while the player owns the scene.
                    .environment(\.scenePhase,
                        !opening.isVisible && store.presentation.destination == .player
                            ? scenePhase : .inactive)

                if hasOpenedLibrary || store.presentation.destination == .library {
                    OneTapeLibraryView(
                        layout: $store.libraryLayout,
                        albums: music.albums, playlists: music.playlists,
                        tracks: music.player.libraryTracks, artworks: music.artworks,
                        currentTrackID: music.player.currentTrack?.id,
                        isPlaying: music.player.isPlaying,
                        isActive: store.presentation.destination == .library,
                        favourites: music.player.favorites,
                        recentlyPlayedTrackIDs: music.player.recentlyPlayedTrackIDs,
                        onSelect: { collection, index, shuffle in
                            let id = collection.trackIDs.indices.contains(index) ? collection.trackIDs[index] : nil
                            music.selectTrack(in: collection, startAt: id, shuffle: shuffle)
                        },
                        onToggleFavourite: music.toggleFavoriteWithSync,
                        onSetAlbumCover: { collection in
                            // Capture a durable local song identity before opening the system
                            // picker. Playback/remote refresh cannot change the cover's target.
                            guard let id = collection.trackIDs.first,
                                  !music.player.importCoordinator.busy else { return }
                            albumCoverTargetID = id
                            albumCoverPickerVisible = true
                        },
                        onTogglePlayback: music.togglePlaybackForTape,
                        onLoadArtwork: { collection in Task { await music.loadArtwork(for: collection) } },
                        onBrowse: music.handleLibraryBrowse,
                        offlineStatusFor: music.offlineStatus,
                        onDownloadOffline: music.cacheRemoteAlbum,
                        onCancelOffline: music.cancelRemoteAlbumCache,
                        onRemoveOffline: music.removeRemoteAlbumCache,
                        windowShape: duoShape,
                        duoAppearance: store.appearance,
                        onSettings: { store.present(.settings) }
                    )
                    .opacity(!opening.isVisible && store.presentation.destination == .library ? 1 : 0)
                    .allowsHitTesting(store.presentation.destination == .library)
                    .accessibilityHidden(store.presentation.destination != .library)
                }

                if hasOpenedInsights || store.presentation.destination == .insights {
                    OneTapeInsightsView(
                        ledger: music.player.listeningLedger,
                        liveEvent: music.player.liveListeningEvent,
                        appearance: store.appearance,
                        albums: music.albums,
                        tracks: music.player.libraryTracks,
                        artworks: music.artworks,
                        favorites: music.player.favorites,
                        isPlaying: music.player.isPlaying,
                        isActive: !opening.isVisible && store.presentation.destination == .insights,
                        onLoadArtwork: { collection in Task { await music.loadArtwork(for: collection) } },
                        onPlayAlbum: playInsightAlbum,
                        onPlayTrack: playInsightTrack
                    )
                    .opacity(!opening.isVisible && store.presentation.destination == .insights ? 1 : 0)
                    .allowsHitTesting(store.presentation.destination == .insights)
                    .accessibilityHidden(store.presentation.destination != .insights)
                }

                if !opening.isVisible, store.presentation.customizationVisible, !duoShape.isDuoOpen {
                    customiseOverlay(in: geometry)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .zIndex(1)
                }

            }
            // The dock belongs to the window's safe viewport. Page content
            // may draw outside that viewport without moving its screen edges.
            .frame(width: geometry.size.width, height: geometry.size.height)
            .animation(pageCrossfadeAnimation, value: store.presentation.destination)
            .overlay(alignment: .bottom) {
                // Keep mounted while player owns the scene on phone/cover; on unfolded Duo
                // the dual-screen player already exposes shelf/display/lyrics/customise
                // directly, so only show the floating dock when viewing Insights/Library.
                if !opening.isVisible && (!duoShape.isDuoOpen || store.presentation.destination != .player) {
                    navigation
                        .padding(.horizontal, duoShape.isDuoOpen ? 24 : 16)
                        .padding(.bottom, duoShape.isDuoOpen ? 10 : 4)
                }
            }
            .overlay(alignment: .topTrailing) {
                if !opening.isVisible && !duoShape.isDuoOpen {
                    let showHUD = store.presentation.menuVisible
                        && store.presentation.destination == .player
                        && !store.presentation.customizationVisible
                    OneTapePlayerTopControls(
                        isVisible: showHUD,
                        isTapeFlipped: isTapeFlipped,
                        supportsFlip: store.appearance.tapeStyle.supports3DFlip,
                        hasTrack: readout.hasTrack,
                        reducedMotion: reduceMotion,
                        onLyrics: {
                            music.loadLyricsForCurrentTrack()
                            store.present(.lyrics)
                        },
                        onFlipTape: performPhysicalTapeFlip,
                        onSettings: { store.present(.settings) }
                    )
                    // Dynamically clears hardware `.occlusion` camera cutouts in every
                    // rotation on iOS 27.1+ (falling back to 76pt on Duo cover if unavailable).
                    .padding(.trailing, topControlsTrailingPadding)
                    .offset(y: -geometry.safeAreaInsets.top + (duoShape.isDuoFront ? 22 : 9)
                        + (showHUD || reduceMotion ? 0 : -10))
                }
            }
            #if DEBUG && targetEnvironment(simulator)
            .overlay(alignment: (duoShape.isDuoFront || duoShape.isDuoOpen) ? .topLeading : .topTrailing) {
                if !opening.isVisible, store.presentation.destination == .player {
                    OneTapeSimulatorFPSOverlay()
                        .padding(.leading, duoShape.isDuoFront ? 16 : (duoShape.isDuoOpen ? 18 : 0))
                        .padding(.trailing, (duoShape.isDuoFront || duoShape.isDuoOpen) ? 0 : 78)
                        .offset(y: duoShape.isDuoOpen ? 64 : -geometry.safeAreaInsets.top + (duoShape.isDuoFront ? 22 : 20))
                }
            }
            #endif
            .allowsHitTesting(!opening.isAnyOverlayVisible)
            .accessibilityHidden(opening.isAnyOverlayVisible)
            .overlay {
                Color.clear
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
                    .modifier(OneTapeHalftoneWorkflowModifier(
                        artworkStore: artworkStore,
                        appearance: $store.appearance,
                        cassetteReadout: cassetteReadout,
                        request: $halftoneRequest,
                        notice: $drawingOperationNotice
                    ))
            }
            .modifier(OneTapeDrawingWorkflowModifier(
                drawingStore: drawingStore,
                appearance: $store.appearance,
                cassetteReadout: cassetteReadout,
                request: $drawingRequest,
                notice: $drawingOperationNotice
            ))
            .onAppear {
                viewportSize = geometry.size
                rootSafeAreaInsets = geometry.safeAreaInsets
            }
            .onChange(of: geometry.size) { _, newSize in
                viewportSize = newSize
                rootSafeAreaInsets = geometry.safeAreaInsets
            }
            .background {
                ZStack {
                    OneTapeTouchActivityObserver { store.noteUserInteraction() }
                    OneTapeDuoWindowObserver()
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
        .overlay {
            if opening.isVisible {
                OneTapeOpeningScene(
                    opening: opening,
                    safeAreaInsets: rootSafeAreaInsets,
                    reducedMotion: reduceMotion,
                    onCommitUnwrap: { opening.commitUnwrap(reducedMotion: reduceMotion) },
                    onSkip: opening.finish
                )
                .ignoresSafeArea()
            }
        }
        .overlay {
            if opening.isSplashVisible {
                OneTapeLaunchSplashView(
                    opening: opening,
                    reducedMotion: reduceMotion
                )
                .ignoresSafeArea()
            }
        }
        .ignoresSafeArea(.keyboard)
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
        .onOpenURL { url in
            guard url.scheme == OneTapeWidgetConstants.deepLinkScheme else { return }
            store.panel = nil
            store.closeCustomization()
            store.navigate(to: .player)
        }
        .onChange(of: store.panel) { _, panel in
            if panel == .sources {
                sourcesDetent = music.player.importCoordinator.phase == .preview ? .large : .medium
            }
        }
        .sheet(item: modalSheetPanelBinding) { panel in
            panelContent(panel)
        }
        .sheet(isPresented: $duoFullCustomiseGridVisible) {
            duoFullCustomiseGridSheetContent
        }
        .onChange(of: duoShape.display) { _, _ in
            duoFullCustomiseGridVisible = false
            if !activePlayerHasLCD && store.customizationTab == .screen {
                store.customizationTab = .tape
            }
        }
        .fileImporter(isPresented: $albumCoverPickerVisible,
                      allowedContentTypes: [.jpeg, .png], allowsMultipleSelection: false) { result in
            let target = albumCoverTargetID
            albumCoverTargetID = nil
            switch result {
            case .success(let urls):
                guard let target, !urls.isEmpty else { return }
                Task {
                    await music.player.importCoordinator.prepareReplacement(
                        urls: urls, trackID: target, kind: .cover, album: true)
                    store.present(.localImport)
                }
            case .failure(let error):
                if (error as NSError).code != NSUserCancelledError {
                    music.message = "封面图片未能读取，请重新选择。"
                }
            }
        }
        .alert(store.appearanceNotice == nil ? "音乐" : "外观设置", isPresented: Binding(
            get: { activeNotice != nil }, set: { if !$0 { clearNotice() } }
        )) {
            Button("知道了", role: .cancel, action: clearNotice)
        } message: {
            Text(activeNotice ?? "")
        }
        .task {
            // Empty UI fixtures never restore real music or a saved server.
            guard !ProcessInfo.processInfo.arguments.contains("--one-tape-empty") else { return }
            await music.restore()
            #if DEBUG && targetEnvironment(simulator)
            let env = ProcessInfo.processInfo.environment
            if let rawURL = env["ONE_TAPE_SIM_NAVIDROME_URL"],
               let user = env["ONE_TAPE_SIM_NAVIDROME_USER"],
               let pass = env["ONE_TAPE_SIM_NAVIDROME_PASS"],
               !rawURL.isEmpty,
               music.connection?.baseURL.absoluteString != rawURL {
                let connected = await music.connect(address: rawURL, username: user, password: pass)
                if connected, music.player.currentTrack == nil, let firstAlbum = music.albums.first {
                    music.selectTrack(in: firstAlbum, startAt: firstAlbum.trackIDs.first, shuffle: false)
                }
            }
            if let styleArg = env["ONE_TAPE_SIM_BODY_MATERIAL"] {
                if let material = OneTapeBodyMaterial(rawValue: styleArg) {
                    store.appearance.selectBodyMaterial(material)
                } else if let color = OneTapeAppearance.BodyColor(rawValue: styleArg) {
                    store.appearance.selectBodyColor(color)
                } else if let style = OneTapeAppearance.BodyStyle(rawValue: styleArg) {
                    store.appearance.selectBodyStyle(style)
                }
            }
            #endif
        }
        .task(id: scenePhase) {
            if scenePhase == .active {
                purchases.start()
                await purchases.refreshEntitlements()
            }
        }
        .onChange(of: store.presentation.destination) { _, destination in
            // Keep the opened crate & insights alive so switching tabs glides at
            // 120 FPS without tearing down view state or scroll position.
            if destination == .library { hasOpenedLibrary = true }
            if destination == .insights { hasOpenedInsights = true }
            if destination != .player { isTapeFlipped = false }
            syncTiltMonitor()
        }
        .onChange(of: store.presentation.customizationVisible) { _, visible in
            if visible { isTapeFlipped = false }
            if !visible { duoFullCustomiseGridVisible = false }
        }
        .onChange(of: store.appearance.tapeStyle) { _, style in
            if !style.supports3DFlip {
                flipAudioTask?.cancel()
                flipAudioTask = nil
                isTapeFlipped = false
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { opening.suspend() }
            music.setTransportFeedbackActive(phase == .active)
            if phase == .active {
                store.activate(); orientation.start()
                music.player.prepareForForeground()
            } else {
                store.suspend()
                orientation.stop()
                music.player.cancelWinding()
                music.player.flushListeningLedger()
            }
            syncWidget(force: phase != .active)
            syncTiltMonitor()
        }
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if opening.isVisible {
                store.navigate(to: .player)
            } else if args.contains("--one-tape-appearance-fixture"), args.contains("--open-insights-fixture") {
                store.navigate(to: .insights)
            }
            bodyArtworkColor = OneTapeArtworkColorSampler.color(from: currentArtwork)
            OneTapeWidgetCommandBridge.shared.attach(music)
            syncWidget(force: true)
            music.setTransportFeedbackActive(scenePhase == .active)
            store.activate(); orientation.start()
            syncTiltMonitor()
            syncVisualizationDemand()
        }
        .onDisappear {
            flipAudioTask?.cancel()
            flipAudioTask = nil
            opening.suspend()
            music.setTransportFeedbackActive(false)
            music.player.setVisualizationDemand(false)
            music.player.flushListeningLedger()
            syncWidget(force: true)
            store.suspend(); orientation.stop(); music.cancel()
            tiltMonitor.stop()
        }
        .onChange(of: currentArtwork) { _, image in
            bodyArtworkColor = OneTapeArtworkColorSampler.color(from: image)
            syncWidget(force: true)
        }
        .onChange(of: widgetSyncTrigger) { _, _ in
            syncWidget(force: false)
        }
        .onChange(of: reduceMotion) { _, reduced in
            // Switching the accessibility setting mid-flight cancels the motion.
            if reduced, opening.isVisible { opening.suspend() }
            syncTiltMonitor()
            syncVisualizationDemand()
        }
        .onChange(of: opening.isVisible) { _, visible in
            if !visible, let notice = opening.notice {
                music.message = notice
                opening.notice = nil
            }
            syncTiltMonitor()
            syncVisualizationDemand()
        }
        .onChange(of: store.appearance.needsMotionTilt) { _, _ in
            syncTiltMonitor()
        }
        .onChange(of: needsAudioVisualization) { _, _ in
            syncVisualizationDemand()
        }
        .task(id: lyricsLoadTrigger) {
            guard needsLyrics else { return }
            music.loadLyricsForCurrentTrack()
        }
        .task(id: music.player.currentTrack?.id) {
            // A cold restore may show the player without opening the crate.
            // Load the real current cover through the existing cancelable cache.
            guard let track = music.player.currentTrack,
                  let album = music.albums.first(where: { $0.trackIDs.contains(track.id) }) else { return }
            await music.loadArtwork(for: album)
        }
    }

    private var navigation: some View {
        OneTapeNavigation(
            destination: store.presentation.destination,
            isVisible: store.presentation.menuVisible && !store.presentation.customizationVisible,
            customizationVisible: store.presentation.customizationVisible,
            tapeStyle: store.appearance.tapeStyle,
            readout: readout,
            hasPlayedCurrentTrack: music.player.recentlyPlayedTrackIDs.contains(
                music.player.currentTrack?.id ?? ""),
            onPlayer: { store.navigate(to: .player) },
            onLibrary: { store.navigate(to: .library) },
            onInsights: { store.navigate(to: .insights) },
            onCustomize: { withAnimation(menuAnimation) { store.toggleCustomization() } },
            onImport: { store.present(.sources) },
            onSettings: { store.present(.settings) },
            isDuoOpen: duoShape.isDuoOpen
        )
    }

    private func customiseOverlay(in geometry: GeometryProxy) -> some View {
        OneTapeCustomiseOverlay(
            appearance: $store.appearance,
            tab: $store.customizationTab,
            geometry: geometry,
            readout: readout,
            lyricsState: music.lyricsService.state,
            cassetteReadout: cassetteReadout,
            customPrint: resolvedCustomPrint,
            drawings: drawingStore.drawings,
            artworks: artworkStore.artworks,
            thumbnailForDrawing: { drawingStore.thumbnail(for: $0) },
            titleForDrawing: { drawingStore.displayTitle(for: $0) },
            thumbnailForArtwork: { artworkStore.thumbnail(for: $0) },
            titleForArtwork: { artworkStore.displayTitle(for: $0) },
            visualization: music.player.visualization,
            reducedMotion: reduceMotion,
            hasLCD: activePlayerHasLCD,
            isDuoOpen: duoShape.isDuoOpen,
            onDone: { withAnimation(menuAnimation) { store.closeCustomization() } },
            onStudio: { store.present(.studio) },
            onStartNewDrawing: { drawingRequest = .startNewDrawing },
            onStartHalftone: { halftoneRequest = .startNewArtwork },
            onEditDrawing: { drawingRequest = .editDrawing($0) },
            onToggleInkMode: toggleInkMode,
            onDeleteDrawing: deleteDrawing,
            onEditArtwork: { halftoneRequest = .editArtwork($0) },
            onReprintArtwork: reprintArtwork,
            onDeleteArtwork: deleteArtwork,
            onGetPaper: { drawingRequest = .exportPaper },
            onImportFromPhotos: { drawingRequest = .importFromPhotos },
            onImportFromFiles: { drawingRequest = .importFromFiles }
        )
    }

    @ViewBuilder
    private func panelContent(_ panel: OneTapePanel) -> some View {
        switch panel {
        case .settings:
            settingsViewContent
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(30)
        case .studio:
            OneTapeStudioView(product: purchases.product, isPro: purchases.isPro,
                isPurchasing: purchases.operation == .purchase, isLoadingProduct: purchases.isLoadingProduct,
                canPurchase: purchases.canPurchase, productIssue: purchases.productIssue,
                entitlementIssue: purchases.entitlementIssue, onPurchase: purchases.buy,
                onReload: { Task { await purchases.refreshEntitlements(); await purchases.loadProduct() } })
                .task { await purchases.refreshEntitlements(); await purchases.loadProduct() }
            .alert(item: $purchases.notice, content: purchaseAlert)
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
                .presentationCornerRadius(30)
        case .sources:
            let localTracks = music.player.libraryTracks.filter { $0.remote == nil }
            let localAlbums = music.albums.filter { $0.remoteID.isEmpty }
            OneTapeSourcesView(
                importCoordinator: music.player.importCoordinator,
                connection: music.connection,
                localAlbumCount: localAlbums.count,
                localTrackCount: localTracks.count,
                albumCount: music.sourceAlbumCount,
                trackCount: music.sourceTrackCount,
                offlineCacheBytes: music.offlineCache.totalBytes,
                isLoading: music.isLoading, isDisconnecting: music.isDisconnecting,
                progressText: music.progress ?? "", message: music.message,
                onConnect: { address, username, password in
                    Task { await music.connect(address: address, username: username, password: password) }
                },
                onRefresh: { Task { await music.refresh() } },
                onDisconnect: { Task { await music.disconnect() } },
                onCancel: music.cancel,
                onOpenLibrary: { store.panel = nil; store.navigate(to: duoShape.isDuoOpen ? .player : .library) },
                onPlayImported: playImportedTracks,
                onClearOfflineCache: music.clearAllRemoteCache,
                onExpandSheet: { sourcesDetent = .large }
            )
            .presentationDetents([.medium, .large], selection: $sourcesDetent)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(30)
        case .localImport:
            MusicImportScreen(
                coordinator: music.player.importCoordinator,
                presentation: .oneTape,
                onPlayImported: playImportedTracks,
                onOpenLibrary: { store.panel = nil; store.navigate(to: .library) }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        case .lyrics:
            OneTapeJCardLyricsView(
                track: music.player.currentTrack,
                artwork: currentArtwork,
                position: music.player.position,
                duration: music.player.duration,
                isPlaying: music.player.isPlaying,
                trackIndex: readout.trackIndex,
                trackCount: readout.trackCount,
                lyricsService: music.lyricsService,
                isLCDLyricsActive: store.appearance.screenStyle.resolvedStyle == .lyrics,
                onPinToLCD: {
                    store.appearance.screenStyle = .lyrics
                    store.navigate(to: .player)
                },
                onSeek: { music.player.seek($0) },
                onTogglePlayback: { transport(.play) }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(30)
        }
    }

    func purchaseAlert(_ notice: OneTapePurchaseNotice) -> Alert {
        Alert(title: Text(notice.title), message: Text(notice.message), dismissButton: .default(Text("知道了")))
    }

    private var needsAudioVisualization: Bool {
        guard !opening.isVisible, !reduceMotion, scenePhase == .active,
              store.presentation.destination == .player else { return false }
        let style = store.appearance.screenStyle.resolvedStyle
        if activePlayerHasLCD && style != .lcd && style != .lyrics { return true }
        return store.appearance.bodyMaterial?.usesAudio == true
    }

    private func syncVisualizationDemand() {
        music.player.setVisualizationDemand(needsAudioVisualization)
    }

    private func syncTiltMonitor() {
        let shouldRun = !opening.isVisible
            && store.presentation.destination == .player
            && scenePhase == .active
            && store.appearance.needsMotionTilt
        tiltMonitor.setActive(shouldRun, reducedMotion: reduceMotion)
    }

    var cassetteReadout: OneTapeCassetteReadout {
        OneTapeCassetteReadout(
            queueIDs: music.player.queue.ids,
            tracks: music.player.tracks,
            currentTrackID: music.player.currentTrack?.id
        )
    }

    var currentArtwork: UIImage? {
        music.player.currentTrack.flatMap { music.artwork(for: $0) }
    }

    var widgetSnapshot: OneTapeWidgetSnapshot {
        OneTapeWidgetCommandBridge.makeSnapshot(
            from: music,
            hasArtwork: currentArtwork != nil,
            tint: bodyArtworkColor
        )
    }

    private var widgetSyncTrigger: String {
        let trackID = music.player.currentTrack?.id ?? ""
        let bucket = Int(music.player.position / 3)
        return "\(trackID)|\(music.player.isPlaying)|\(music.player.queue.ids.count)|\(bucket)"
    }

    func performPhysicalTapeFlip() {
        guard store.appearance.tapeStyle.supports3DFlip else { return }
        flipAudioTask?.cancel()
        let needsGlassOpen = !store.appearance.glassOpen
        if needsGlassOpen { store.setGlassOpen(true) }
        let nextSideIsB = !isTapeFlipped
        let wasPlaying = music.player.isPlaying || music.player.snapshot.isPreparing
        // Follow Cassette's Side A/B rule (A: [0, floor(n/2)), B: [floor(n/2), n)):
        // cue the opposite side's opening track mid-flip, then land with a crisp seat click.
        let tracks = currentQueueTracks
        let targetTrack: Track?
        if tracks.count >= 2 {
            let split = tracks.count / 2
            let currentIdx = music.player.currentTrack.flatMap { cur in tracks.firstIndex(where: { $0.id == cur.id }) }
            if nextSideIsB, (currentIdx ?? 0) < split {
                targetTrack = tracks[split]
            } else if !nextSideIsB, (currentIdx ?? split) >= split {
                targetTrack = tracks[0]
            } else {
                targetTrack = nil
            }
        } else {
            targetTrack = nil
        }
        flipAudioTask = Task { @MainActor in
            if needsGlassOpen, !reduceMotion {
                try? await Task.sleep(for: .milliseconds(260))
                guard !Task.isCancelled else { return }
            }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.65)
            music.playFlipSound(isLanding: false)
            isTapeFlipped = nextSideIsB
            if let targetTrack {
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 80 : 680))
                guard !Task.isCancelled else { return }
                music.player.choose(targetTrack, autoplay: wasPlaying)
            }
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 100 : (targetTrack == nil ? 1_240 : 560)))
            guard !Task.isCancelled else { return }
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.78)
            music.playFlipSound(isLanding: true)
        }
    }

    var currentQueueTracks: [Track] {
        let lookup = Dictionary(music.player.tracks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return music.player.queue.ids.compactMap { lookup[$0] }
    }

    private func syncWidget(force: Bool) {
        guard !ProcessInfo.processInfo.arguments.contains("--one-tape-empty") else { return }
        let snap = widgetSnapshot
        OneTapeWidgetSyncCoordinator.shared.sync(
            snapshot: snap,
            artwork: currentArtwork,
            force: force
        )
        OneTapeLiveActivityService.shared.sync(
            track: music.player.currentTrack,
            queueCount: max(1, music.player.queue.ids.count),
            trackIndex: readout.trackIndex,
            position: music.player.position,
            duration: music.player.duration,
            progress: snap.progress,
            isPlaying: music.player.isPlaying
        )
    }

    var readout: OneTapePlaybackReadout {
        guard let track = music.player.currentTrack else { return .empty }
        let ids = music.player.queue.ids
        return OneTapePlaybackReadout(
            title: track.title, artist: track.artist,
            positionSeconds: music.player.position, durationSeconds: music.player.duration,
            isPlaying: music.player.isPlaying, isPreparing: music.player.snapshot.isPreparing,
            trackIndex: ids.firstIndex(of: track.id) ?? 0, trackCount: max(1, ids.count),
            trackID: track.id
        )
    }

    func transport(_ action: OneTapeTransportAction) {
        guard music.player.currentTrack != nil else { return }
        switch action {
        case .previous: music.stepTrackForTape(-1)
        case .play: music.togglePlaybackForTape()
        case .next: music.stepTrackForTape(1)
        }
    }

    var resolvedCustomPrint: OneTapeResolvedPrint? {
        drawingStore.resolvedPrint(for: store.appearance)
            ?? artworkStore.resolvedPrint(for: store.appearance)
    }

    private var activeNotice: String? {
        store.appearanceNotice
            ?? drawingOperationNotice
            ?? drawingStore.notice
            ?? artworkStore.notice
            ?? (store.panel == .sources ? nil : music.message)
            ?? music.player.message
    }

    private func clearNotice() {
        store.appearanceNotice = nil
        drawingOperationNotice = nil
        drawingStore.notice = nil
        artworkStore.notice = nil
        music.message = nil
        music.player.message = nil
    }
}
