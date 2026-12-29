import SwiftUI

extension OneTapeRoot {
    var duoShape: OneTapeDuoWindowShape {
        duoCoordinator.shape
    }

    var activePlayerHasLCD: Bool {
        duoShape.isDuoOpen || duoShape.playerForm.hasLCD
    }

    var duoOpenPlayer: some View {
        OneTapeDuoOpenPlayerView(
            appearance: store.appearance,
            windowShape: duoShape,
            readout: readout,
            lyricsState: music.lyricsService.state,
            cassetteReadout: cassetteReadout,
            customPrint: resolvedCustomPrint,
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
            glassInteractionEnabled: !opening.isVisible
                && !store.presentation.customizationVisible
                && store.panel == nil
                && !duoBoardMenuVisible,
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
                duoBoardMenuVisible = false
                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.75)
                withAnimation(menuAnimation) { store.openCustomization(tab: tab) }
            },
            isTapeFlipped: store.appearance.tapeStyle.supports3DFlip && isTapeFlipped,
            customizingTab: (!opening.isVisible && store.presentation.customizationVisible)
                ? store.customizationTab : nil,
            onCustomisePartTap: { tab in
                withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.84)) {
                    store.customizationTab = tab
                }
            }
        )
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

    @ViewBuilder
    var duoBoardMenuOverlay: some View {
        if duoShape.isDuoOpen && duoBoardMenuVisible {
            ZStack(alignment: .topTrailing) {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(menuAnimation) { duoBoardMenuVisible = false }
                    }

                OneTapeDuoBoardMenu(
                    appearance: $store.appearance,
                    onDismiss: {
                        withAnimation(menuAnimation) { duoBoardMenuVisible = false }
                    }
                )
                .padding(.top, 72)
                .padding(.trailing, 24)
            }
            .transition(.opacity)
            .zIndex(2.5)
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
