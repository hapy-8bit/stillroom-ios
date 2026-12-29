import SwiftUI

extension OneTapeRoot {
    var duoShape: OneTapeDuoWindowShape {
        duoCoordinator.shape
    }

    var activePlayerHasLCD: Bool {
        // Only classic portrait iPhone has an LCD screen; neither Duo cover nor
        // unfolded Duo Open includes an LCD window (matching Cassette 1.0.5).
        duoShape.display == .phone
    }

    var duoOpenPlayer: some View {
        OneTapeDuoOpenPlayerView(
            appearance: store.appearance,
            windowShape: duoShape,
            readout: readout,
            cassetteReadout: cassetteReadout,
            customPrint: resolvedCustomPrint,
            tiltMonitor: tiltMonitor,
            tapeProgress: OneTapeTapeGeometry.progress(
                queueIDs: music.player.queue.ids,
                tracks: music.player.tracks,
                currentID: music.player.currentTrack?.id,
                position: music.player.position
            ),
            trackChangeMotionRate: music.player.tapeTrackMotionRate ?? 0,
            onTapFace: {
                if store.presentation.customizationVisible {
                    withAnimation(menuAnimation) { store.toggleMenu() }
                } else {
                    store.toggleMenu()
                }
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
    var duoOpenFloatingPlayControls: some View {
        if duoShape.isDuoOpen,
           !opening.isVisible,
           store.presentation.destination == .player,
           !store.presentation.customizationVisible,
           !duoBoardMenuVisible,
           store.panel == nil {
            OneTapeDuoOpenPlayControls(
                isPlaying: readout.isPlaying,
                hasTrack: readout.hasTrack,
                isLightBoard: store.appearance.duoBoardColor.isLightBoard,
                onTransport: transport,
                onPlayPressBegan: music.player.warmForUpcomingPlay
            )
            .transition(.opacity.combined(with: .scale(scale: 0.94)))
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
