import SwiftUI

extension OneTapeRoot {
    var duoShape: OneTapeDuoWindowShape {
        duoCoordinator.shape
    }

    var activePlayerHasLCD: Bool {
        // Straight iPhone mounts LCD on the chassis; unfolded iPhone Duo hosts the
        // full OneTapeDisplay suite inside its left companion stage. Only the compact
        // 466×678 cover screen omits the LCD.
        duoShape.display != .front
    }

    private var currentDuoCollectionID: String? {
        guard let currentID = music.player.currentTrack?.id else { return nil }
        return (music.albums + music.playlists).first(where: { $0.trackIDs.contains(currentID) })?.id
    }

    func duoOpenPlayer(in geometry: GeometryProxy) -> some View {
        OneTapeDuoOpenPlayerView(
            appearance: store.appearance,
            windowShape: duoShape,
            readout: readout,
            lyricsState: music.lyricsService.state,
            cassetteReadout: cassetteReadout,
            customPrint: resolvedCustomPrint,
            artwork: currentArtwork,
            artworkColor: bodyArtworkColor,
            visualization: music.player.visualization,
            tiltMonitor: tiltMonitor,
            tapeProgress: OneTapeTapeGeometry.progress(
                queueIDs: music.player.queue.ids,
                tracks: music.player.tracks,
                currentID: music.player.currentTrack?.id,
                position: music.player.position
            ),
            trackChangeMotionRate: music.player.tapeTrackMotionRate,
            playbackMode: music.player.playbackMode,
            albums: music.albums,
            playlists: music.playlists,
            libraryTracks: music.player.libraryTracks,
            queueTracks: currentQueueTracks,
            artworks: music.artworks,
            currentCollectionID: currentDuoCollectionID,
            isTapeFlipped: store.appearance.tapeStyle.supports3DFlip && isTapeFlipped,
            customizingTab: (!opening.isVisible && store.presentation.customizationVisible)
                ? store.customizationTab : nil,
            glassInteractionEnabled: !opening.isVisible
                && !store.presentation.customizationVisible
                && store.panel == nil,
            safeAreaTop: geometry.safeAreaInsets.top,
            onTapFace: {
                if store.presentation.customizationVisible {
                    withAnimation(menuAnimation) { store.closeCustomization() }
                } else {
                    store.toggleMenu()
                }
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
                withAnimation(menuAnimation) { store.openCustomization(tab: tab) }
            },
            onCustomisePartTap: { tab in
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84)) {
                    store.customizationTab = tab
                }
            },
            onToggleCustomise: {
                isTapeFlipped = false
                withAnimation(menuAnimation) { store.toggleCustomization() }
            },
            onFlipTape: performPhysicalTapeFlip,
            onOpenSettings: { store.present(.settings) },
            onCycleScreen: {
                if readout.hasTrack { store.cycleScreen() }
                else { store.present(.studio) }
            },
            onPinLyricsToLCD: {
                store.appearance.screenStyle = .lyrics
            },
            onRequestLyrics: {
                music.loadLyricsForCurrentTrack()
            },
            onSelectCollection: { collection, trackIndex in
                let startID: String?
                if let trackIndex, collection.trackIDs.indices.contains(trackIndex) {
                    startID = collection.trackIDs[trackIndex]
                } else {
                    startID = collection.trackIDs.first
                }
                music.selectTrack(in: collection, startAt: startID, shuffle: false)
            },
            onSelectQueueTrack: { track in
                music.player.choose(track, autoplay: true)
            },
            onLoadArtwork: { collection in
                Task { await music.loadArtwork(for: collection) }
            },
            onSeek: { music.player.seek($0) },
            onInsights: { store.navigate(to: .insights) },
            onImport: { store.present(.sources) }
        ) {
            OneTapeCustomiseTrayView(
                appearance: $store.appearance,
                tab: $store.customizationTab,
                drawings: drawingStore.drawings,
                artworks: artworkStore.artworks,
                thumbnailForDrawing: { drawingStore.thumbnail(for: $0) },
                titleForDrawing: { drawingStore.displayTitle(for: $0) },
                thumbnailForArtwork: { artworkStore.thumbnail(for: $0) },
                titleForArtwork: { artworkStore.displayTitle(for: $0) },
                safeAreaTop: geometry.safeAreaInsets.top,
                safeAreaBottom: geometry.safeAreaInsets.bottom,
                hasLCD: activePlayerHasLCD,
                isDuoOpen: true,
                readout: readout,
                lyricsState: music.lyricsService.state,
                visualization: music.player.visualization,
                artworkColor: bodyArtworkColor,
                onOpenAll: {
                    withAnimation(menuAnimation) { duoFullCustomiseGridVisible = true }
                },
                onDone: {
                    duoFullCustomiseGridVisible = false
                    withAnimation(menuAnimation) { store.closeCustomization() }
                }
            )
        }
    }

    @ViewBuilder
    func duoFullCustomiseGridOverlay(in size: CGSize) -> some View {
        if duoShape.isDuoOpen && store.presentation.customizationVisible && duoFullCustomiseGridVisible {
            ZStack {
                Color.black.opacity(0.48)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(menuAnimation) { duoFullCustomiseGridVisible = false }
                    }

                OneTapeCustomizationView(
                    appearance: $store.appearance,
                    tab: $store.customizationTab,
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
                    onClose: {
                        withAnimation(menuAnimation) { duoFullCustomiseGridVisible = false }
                    },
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
                .frame(width: min(size.width - 36, 460),
                       height: min(size.height - 56, 620))
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .shadow(color: .black.opacity(0.68), radius: 30, y: 12)
            }
            .transition(.opacity)
            .zIndex(2.8)
        }
    }

    @ViewBuilder
    func duoFloatingSettingsOverlay(in size: CGSize) -> some View {
        if duoShape.isDuoOpen && store.panel == .settings {
            ZStack {
                Color.black.opacity(0.42)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(menuAnimation) { store.panel = nil }
                    }
                    .accessibilityLabel("关闭设置")
                    .accessibilityIdentifier("duoOpen.settingsScrim")

                settingsViewContent
                    .frame(width: min(size.width - 40, 400),
                           height: min(size.height - 64, 660))
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 30, style: .continuous)
                            .strokeBorder(.white.opacity(0.14), lineWidth: 0.8)
                    }
                    .shadow(color: .black.opacity(0.65), radius: 32, y: 14)
                    .accessibilityIdentifier("duoOpen.settingsPanel")
            }
            .transition(.opacity)
            .zIndex(3)
        }
    }

    var settingsViewContent: some View {
        OneTapeSettingsView(
            connectionName: music.connection?.baseURL.host,
            onStudio: { store.present(.studio) },
            onAddMusic: { store.present(.sources) },
            onReplayOpening: {
                store.panel = nil
                store.navigate(to: .player)
                opening.replay()
            },
            onReplaySplash: {
                store.panel = nil
                store.navigate(to: .player)
                opening.replaySplash(reducedMotion: reduceMotion)
            },
            splashEnabled: $opening.splashEnabled,
            isPro: purchases.isPro,
            proPrice: purchases.product?.displayPrice,
            proStatus: purchases.statusLabel,
            purchaseIssue: purchases.entitlementIssue,
            purchasesBusy: purchases.isBusy,
            isRestoringPurchases: purchases.operation == .restore,
            onRestorePurchases: purchases.restorePurchases,
            keepAwake: $store.keepAwake,
            widgetSnapshot: widgetSnapshot,
            widgetArtwork: currentArtwork,
            screenSize: viewportSize,
            onTogglePlayback: { transport(.play) },
            onNextTrack: { transport(.next) }
        )
        .task { if purchases.product == nil { await purchases.loadProduct() } }
        .alert(item: $purchases.notice, content: purchaseAlert)
    }

    /// Presents non-settings sheets normally, and presents settings as a native
    /// sheet only on portrait phone / Duo cover screen (unfolded uses the 400pt overlay).
    var modalSheetPanelBinding: Binding<OneTapePanel?> {
        Binding(
            get: {
                guard let panel = store.panel else { return nil }
                if duoShape.isDuoOpen && panel == .settings { return nil }
                return panel
            },
            set: { newValue in
                if newValue == nil, duoShape.isDuoOpen, store.panel == .settings {
                    return
                }
                store.panel = newValue
            }
        )
    }
}
