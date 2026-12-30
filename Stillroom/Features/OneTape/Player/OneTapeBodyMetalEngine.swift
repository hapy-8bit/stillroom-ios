import CoreGraphics
import Metal
import QuartzCore
import SwiftUI
import UIKit

enum OneTapeBodyShaderProgram: Hashable {
    case graphite
    case holoFoil
    case silverFoil
    case disco
    case stealthCamo
    case digitalCamo
    case circuitGlow
    case seeThrough
    case directionalRelief
    case copper
    case copperDark
    case darkGlow
    case mintGlow

    var fragmentFunctionName: String {
        switch self {
        case .graphite: "graphiteFragment"
        case .holoFoil: "holoFoilFragment"
        case .silverFoil: "silverFoilFragment"
        case .disco: "discoFragment"
        case .stealthCamo: "stealthCamoFragment"
        case .digitalCamo: "digitalCamoFragment"
        case .circuitGlow: "circuitBodyFragment"
        case .seeThrough: "seeThroughFragment"
        case .directionalRelief: "directionalReliefFragment"
        case .copper: "copperFragment"
        case .copperDark: "copperDarkFragment"
        case .darkGlow: "darkGlowFragment"
        case .mintGlow: "mintGlowFragment"
        }
    }
}

struct OneTapeBodyUniforms {
    var designSize: SIMD2<Float>
    var uvOffset: SIMD2<Float>
    var uvScale: SIMD2<Float>
    var tilt: SIMD2<Float>
    var phase: Float
    var energy: Float
    var grain: Float
    var reserved: Float = 0
}

/// Shared Metal GPU renderer for body surfaces and offscreen customization previews.
/// Holds a single `MTLDevice`, command queue, compiled pipelines, and cached baked
/// CoreGraphics textures so live tilt/pulse frames perform zero CPU rasterization.
@MainActor
final class OneTapeBodyMetalEngine {
    static let shared = OneTapeBodyMetalEngine()

    let device: MTLDevice?
    private let commandQueue: MTLCommandQueue?
    private let library: MTLLibrary?
    private var pipelines: [OneTapeBodyShaderProgram: MTLRenderPipelineState] = [:]
    private var textures: [String: MTLTexture] = [:]
    private var snapshots: [String: UIImage] = [:]
    private var fallbackTexture: MTLTexture?

    private init() {
        let dev = MTLCreateSystemDefaultDevice()
        self.device = dev
        self.commandQueue = dev?.makeCommandQueue()
        if let dev {
            let source = OneTapeBodyShaderSource.msl + "\n" + OneTapeGlowBodyShaderSource.msl
            self.library = try? dev.makeLibrary(source: source, options: nil)
            self.fallbackTexture = Self.makePlaceholderTexture(device: dev)
        } else {
            self.library = nil
        }
    }

    func pipeline(for program: OneTapeBodyShaderProgram) -> MTLRenderPipelineState? {
        if let cached = pipelines[program] { return cached }
        guard let device, let library,
              let vertexFn = library.makeFunction(name: "bodyFullscreenVertex"),
              let fragmentFn = library.makeFunction(name: program.fragmentFunctionName) else {
            return nil
        }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFn
        descriptor.fragmentFunction = fragmentFn
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let state = try? device.makeRenderPipelineState(descriptor: descriptor) else {
            return nil
        }
        pipelines[program] = state
        return state
    }

    /// Lazily bakes a deterministic CoreGraphics texture (at 2x 393×852 = 786×1704)
    /// once per key and uploads it to GPU memory for fast fragment shader sampling.
    func cachedTexture(
        key: String,
        size: CGSize = CGSize(width: 393, height: 852),
        scale: CGFloat = 2.0,
        draw: (CGContext, CGRect) -> Void
    ) -> MTLTexture? {
        if let existing = textures[key] { return existing }
        guard let device else { return nil }
        let effectiveScale: CGFloat
        #if targetEnvironment(simulator)
        effectiveScale = min(scale, 1.5)
        #else
        effectiveScale = scale
        #endif
        let pixelWidth = max(1, Int(round(size.width * effectiveScale)))
        let pixelHeight = max(1, Int(round(size.height * effectiveScale)))
        let bytesPerRow = pixelWidth * 4
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * pixelHeight)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        let drawn: Bool = buffer.withUnsafeMutableBytes { raw in
            guard let baseAddress = raw.baseAddress,
                  let ctx = CGContext(
                    data: baseAddress,
                    width: pixelWidth,
                    height: pixelHeight,
                    bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo
                  ) else { return false }
            // Flip to SwiftUI top-left logical design coordinates (393×852).
            ctx.translateBy(x: 0, y: CGFloat(pixelHeight))
            ctx.scaleBy(x: effectiveScale, y: -effectiveScale)
            draw(ctx, CGRect(origin: .zero, size: size))
            return true
        }
        guard drawn else { return nil }
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: pixelWidth,
            height: pixelHeight,
            mipmapped: false
        )
        desc.usage = [.shaderRead]
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }
        buffer.withUnsafeBytes { raw in
            if let base = raw.baseAddress {
                tex.replace(
                    region: MTLRegionMake2D(0, 0, pixelWidth, pixelHeight),
                    mipmapLevel: 0,
                    withBytes: base,
                    bytesPerRow: bytesPerRow
                )
            }
        }
        textures[key] = tex
        return tex
    }

    func render(
        to layer: CAMetalLayer,
        program: OneTapeBodyShaderProgram,
        uniforms: OneTapeBodyUniforms,
        texture0: MTLTexture? = nil,
        texture1: MTLTexture? = nil,
        completion: (@Sendable () -> Void)? = nil
    ) -> Bool {
        guard let queue = commandQueue,
              let state = pipeline(for: program),
              let drawable = layer.nextDrawable(),
              let commandBuffer = queue.makeCommandBuffer() else { return false }

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return false }
        encodeQuad(encoder: encoder, state: state, uniforms: uniforms, texture0: texture0, texture1: texture1)
        encoder.endEncoding()
        if let completion {
            commandBuffer.addCompletedHandler { _ in completion() }
        }
        commandBuffer.present(drawable)
        commandBuffer.commit()
        return true
    }

    /// Renders a cached offscreen UIImage snapshot of a Metal body program (used by
    /// `OneTapeMaterialPreview` thumbnails so scrolling stays 120fps without spawning
    /// multiple live `CAMetalLayer` hosts).
    func cachedSnapshot(
        key: String,
        program: OneTapeBodyShaderProgram,
        pixelSize: CGSize,
        uniforms: OneTapeBodyUniforms,
        texture0: MTLTexture? = nil,
        texture1: MTLTexture? = nil
    ) -> UIImage? {
        if let cached = snapshots[key] { return cached }
        guard let device, let queue = commandQueue,
              let state = pipeline(for: program) else { return nil }

        let width = max(1, Int(round(pixelSize.width)))
        let height = max(1, Int(round(pixelSize.height)))
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: width,
            height: height,
            mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .shared
        guard let target = device.makeTexture(descriptor: desc),
              let commandBuffer = queue.makeCommandBuffer() else { return nil }

        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        encodeQuad(encoder: encoder, state: state, uniforms: uniforms, texture0: texture0, texture1: texture1)
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()

        let bytesPerRow = width * 4
        var bytes = [UInt8](repeating: 0, count: bytesPerRow * height)
        target.getBytes(&bytes, bytesPerRow: bytesPerRow,
                        from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let cgImage = CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else { return nil }

        let image = UIImage(cgImage: cgImage, scale: 2.0, orientation: .up)
        snapshots[key] = image
        return image
    }

    private func encodeQuad(
        encoder: MTLRenderCommandEncoder,
        state: MTLRenderPipelineState,
        uniforms: OneTapeBodyUniforms,
        texture0: MTLTexture?,
        texture1: MTLTexture?
    ) {
        var u = uniforms
        encoder.setRenderPipelineState(state)
        encoder.setFragmentBytes(&u, length: MemoryLayout<OneTapeBodyUniforms>.stride, index: 0)
        if let t0 = texture0 ?? fallbackTexture {
            encoder.setFragmentTexture(t0, index: 0)
        }
        if let t1 = texture1 ?? fallbackTexture {
            encoder.setFragmentTexture(t1, index: 1)
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }

    private static func makePlaceholderTexture(device: MTLDevice) -> MTLTexture? {
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: 1, height: 1, mipmapped: false
        )
        desc.usage = [.shaderRead]
        guard let tex = device.makeTexture(descriptor: desc) else { return nil }
        var pixel: [UInt8] = [0, 0, 0, 0]
        tex.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: &pixel, bytesPerRow: 4)
        return tex
    }
}

/// Lightweight `CAMetalLayer`-backed view that redraws only when shader inputs change,
/// or via an internal GPU-only `CADisplayLink` when `animatePulse` is enabled (keeping
/// SwiftUI layout/masking completely idle at 60fps during circuit pulse animation).
struct OneTapeMetalBodyView: UIViewRepresentable {
    let program: OneTapeBodyShaderProgram
    let tilt: CGSize
    var energy: Double = 0
    var animatePulse: Bool = false
    var grain: Double = 0.018
    var designSize: CGSize = CGSize(width: 393, height: 852)
    var texture0: MTLTexture? = nil
    var texture1: MTLTexture? = nil

    func makeUIView(context: Context) -> MetalBodyHostView {
        let view = MetalBodyHostView()
        view.isUserInteractionEnabled = false
        view.isOpaque = true
        return view
    }

    func updateUIView(_ uiView: MetalBodyHostView, context: Context) {
        uiView.configure(
            program: program,
            tilt: tilt,
            energy: energy,
            animatePulse: animatePulse,
            grain: grain,
            designSize: designSize,
            texture0: texture0,
            texture1: texture1
        )
    }

    static func dismantleUIView(_ uiView: MetalBodyHostView, coordinator: ()) {
        uiView.stopDisplayLink()
    }
}

final class MetalBodyHostView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }

    private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    private var lastProgram: OneTapeBodyShaderProgram?
    private var lastTilt: CGSize = .zero
    private var lastEnergy: Double = 0
    private var lastGrain: Double = 0.018
    private var lastDesignSize: CGSize = CGSize(width: 393, height: 852)
    private var lastTexture0: MTLTexture?
    private var lastTexture1: MTLTexture?
    private var animatePulse = false
    private var hasRenderedFrame = false
    private var inFlightFrames = 0
    private var displayLink: CADisplayLink?
    private var startTimestamp: CFTimeInterval = CACurrentMediaTime()
    private var thermalObservers: [NSObjectProtocol] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        configureLayer()
        observeThermalState()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureLayer()
        observeThermalState()
    }

    deinit {
        displayLink?.invalidate()
        thermalObservers.forEach(NotificationCenter.default.removeObserver)
    }

    private func observeThermalState() {
        let center = NotificationCenter.default
        let handler: (Notification) -> Void = { [weak self] _ in
            Task { @MainActor in self?.applyDisplayLinkBudget() }
        }
        thermalObservers.append(center.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main, using: handler))
        thermalObservers.append(center.addObserver(forName: ProcessInfo.thermalStateDidChangeNotification, object: nil, queue: .main, using: handler))
    }

    private func applyDisplayLinkBudget() {
        guard let displayLink else { return }
        let fps = OneTapeThermalPolicy.shared.metalBodyPreferredFPS
        displayLink.preferredFrameRateRange = CAFrameRateRange(
            minimum: fps.min, maximum: fps.max, preferred: fps.preferred
        )
    }

    private func configureLayer() {
        metalLayer.device = OneTapeBodyMetalEngine.shared.device
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = true
        metalLayer.presentsWithTransaction = false
        metalLayer.isOpaque = true
        #if targetEnvironment(simulator)
        metalLayer.contentsScale = 1.5
        #else
        metalLayer.contentsScale = 2.0
        #endif
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        syncDisplayLink()
        if window != nil {
            drawCurrentFrame(phase: currentPhase)
        }
    }

    private var effectiveContentsScale: CGFloat {
        #if targetEnvironment(simulator)
        // Unfolded Duo (951×669) spans ~2× the pixel area of straight iPhone;
        // 1.0× on Simulator cuts virtualized GPU + IOSurface IPC traffic by 2.25×
        // while keeping native 2.0× Retina on physical iPhones.
        return bounds.width > 480 ? 1.0 : 1.5
        #else
        return 2.0
        #endif
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = effectiveContentsScale
        if metalLayer.contentsScale != scale {
            metalLayer.contentsScale = scale
        }
        let target = CGSize(width: max(1, bounds.width * scale), height: max(1, bounds.height * scale))
        if metalLayer.drawableSize != target {
            metalLayer.drawableSize = target
            drawCurrentFrame(phase: currentPhase, force: true)
        }
    }

    func configure(
        program: OneTapeBodyShaderProgram,
        tilt: CGSize,
        energy: Double,
        animatePulse: Bool,
        grain: Double,
        designSize: CGSize = CGSize(width: 393, height: 852),
        texture0: MTLTexture?,
        texture1: MTLTexture?
    ) {
        let structuralChanged = program != lastProgram
            || texture0 !== lastTexture0
            || texture1 !== lastTexture1
            || abs(grain - lastGrain) > 0.0001
            || abs(designSize.width - lastDesignSize.width) > 0.5
            || abs(designSize.height - lastDesignSize.height) > 0.5
        let tiltChanged = abs(tilt.width - lastTilt.width) > 0.0005
            || abs(tilt.height - lastTilt.height) > 0.0005
        let energyChanged = abs(energy - lastEnergy) > 0.004
        let pulseChanged = animatePulse != self.animatePulse

        self.lastProgram = program
        self.lastTilt = tilt
        self.lastEnergy = energy
        self.lastGrain = grain
        self.lastDesignSize = designSize
        self.lastTexture0 = texture0
        self.lastTexture1 = texture1
        self.animatePulse = animatePulse
        syncDisplayLink()

        // When the GPU pulse display-link is already running, let vsync pick up
        // updated tilt/energy on the next tick instead of double-submitting out-of-phase
        // from SwiftUI's updateUIView (which causes nextDrawable() main-thread stalls).
        if hasRenderedFrame && !structuralChanged && !pulseChanged {
            if animatePulse && displayLink != nil {
                return
            }
            if !tiltChanged && !energyChanged {
                return
            }
        }
        drawCurrentFrame(phase: currentPhase, force: structuralChanged || !hasRenderedFrame)
    }

    func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
    }

    private var currentPhase: Float {
        animatePulse ? Float(CACurrentMediaTime() - startTimestamp) : 0.25
    }

    private func syncDisplayLink() {
        let shouldRun = animatePulse && window != nil
        if shouldRun {
            if displayLink == nil {
                startTimestamp = CACurrentMediaTime()
                let link = CADisplayLink(target: self, selector: #selector(handleDisplayLink))
                displayLink = link
                applyDisplayLinkBudget()
                link.add(to: .main, forMode: .common)
            } else {
                applyDisplayLinkBudget()
            }
        } else {
            stopDisplayLink()
        }
    }

    @objc private func handleDisplayLink() {
        drawCurrentFrame(phase: currentPhase, force: false)
    }

    private func drawCurrentFrame(phase: Float, force: Bool = false) {
        guard let program = lastProgram, bounds.width > 0, bounds.height > 0 else { return }
        // Never stall the main thread inside layer.nextDrawable() when 2 GPU frames
        // are already queued; skip this decorative tick so scroll & UI stay at 60 FPS.
        if !force && inFlightFrames >= 2 { return }

        let scale = effectiveContentsScale
        if metalLayer.contentsScale != scale {
            metalLayer.contentsScale = scale
        }
        let target = CGSize(width: max(1, bounds.width * scale), height: max(1, bounds.height * scale))
        if metalLayer.drawableSize != target {
            metalLayer.drawableSize = target
        }
        let uniforms = OneTapeBodyUniforms(
            designSize: SIMD2(Float(lastDesignSize.width), Float(lastDesignSize.height)),
            uvOffset: .zero,
            uvScale: SIMD2(1, 1),
            tilt: SIMD2(Float(lastTilt.width), Float(lastTilt.height)),
            phase: phase,
            energy: Float(min(1, max(0, lastEnergy))),
            grain: Float(lastGrain)
        )
        inFlightFrames += 1
        let submitted = OneTapeBodyMetalEngine.shared.render(
            to: metalLayer,
            program: program,
            uniforms: uniforms,
            texture0: lastTexture0,
            texture1: lastTexture1
        ) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.inFlightFrames = max(0, self.inFlightFrames - 1)
            }
        }
        if submitted {
            hasRenderedFrame = true
        } else {
            inFlightFrames = max(0, inFlightFrames - 1)
        }
    }
}
