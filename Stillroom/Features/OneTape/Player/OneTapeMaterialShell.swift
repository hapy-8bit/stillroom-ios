import SwiftUI

/// Unified 393×852 logical-point body material pipeline.
/// Layer 1: GPU Metal / precision industrial material surface.
/// Layer 2: Shared 3D iPhone chassis molding overlay (`OneTapeBodyMoldOverlay`).
/// The caller masks out the cassette pocket and LCD viewport cleanly.
struct OneTapeMaterialShell: View {
    let material: OneTapeBodyMaterial
    var color: OneTapeAppearance.BodyColor = .black
    var tilt: CGSize = OneTapeTiltMonitor.restingTilt
    var energy: Double = 0
    var animatePulse: Bool = false
    var form: OneTapePlayerForm = .phone

    var body: some View {
        ZStack {
            surfaceLayer
            OneTapeBodyMoldOverlay(
                isDarkShell: material.isDarkShell,
                tilt: tilt,
                form: form
            )
        }
        .frame(width: form.canvas.width, height: form.canvas.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var surfaceLayer: some View {
        switch material {
        case .holoFoil, .silverFoil, .circuitGlow, .disco, .seeThrough,
             .copper, .copperDark, .darkGlow, .mintGlow:
            OneTapeFoilAndOpticBodyRenderer.view(
                for: material,
                tilt: tilt,
                energy: energy,
                animatePulse: animatePulse,
                canvasSize: form.canvas
            )
        case .greyTracks, .cleanPlates, .camoStealth, .camoDigital, .linen, .stickerBomb:
            OneTapeTactileBodyRenderer.view(
                for: material,
                tilt: tilt,
                canvasSize: form.canvas
            )
        case .frostedGlass, .smokedGlass, .brushedAluminum, .darkTitanium:
            material.palette(color: color).shell.materialColor
                .frame(width: form.canvas.width, height: form.canvas.height)
        }
    }
}

extension OneTapeTransportMaterial.RGB {
    var materialColor: Color { Color(red: red, green: green, blue: blue) }
}
