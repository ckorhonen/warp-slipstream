import Foundation
import Metal
import MetalKit
#if os(macOS)
import AppKit
private extension MTKView {
    func setNeedsDisplay() { needsDisplay = true }
}
#else
import UIKit
#endif

/// The display may round a 24 Hz request to 20 or 30. Keep the normal display
/// callbacks and draw only when the next 1/24-second scene sample is due.
struct FlightCadence {
    private var elapsed: TimeInterval = 0
    private var lastSample: Int64?

    mutating func step(elapsed delta: TimeInterval) -> TimeInterval? {
        elapsed += max(0, delta)
        // Tolerate floating-point roundoff at exact frame boundaries.
        let sample = Int64((elapsed * 24 + 1e-8).rounded(.down))
        guard sample != lastSample else { return nil }
        defer { lastSample = sample }
        return Double(sample - (lastSample ?? sample)) / 24
    }
}

/// The real-time flight field used by the Apple TV scene.
///
/// The class deliberately keeps time in the renderer instead of deriving it
/// from a wall-clock timestamp. Speed changes therefore alter the slope of the
/// flight without resetting the star field.
public final class FlightRenderer: NSObject, MTKViewDelegate {
    private struct Uniforms {
        var resolution: SIMD2<Float>
        var time: Float
        var epoch: Float
        var speed: Float
        var density: Float
        var glow: Float
        var brightness: Float
        var palette: UInt32
        var nextPalette: UInt32
        var paletteMix: Float
        var mode: UInt32
    }

    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let skyPipeline: MTLRenderPipelineState
    private let starsPipeline: MTLRenderPipelineState
    private let noise: MTLTexture
    private weak var view: MTKView?

    private var flightTime: Double = 0
    private var lastDrawTime: CFTimeInterval?
    private var currentSpeed: Float = 1
    private var targetSpeed: Float = 1
    private var currentDensity: Float = 1
    private var targetDensity: Float = 1
    private var currentGlow: Float = 1
    private var targetGlow: Float = 1
    // Keep the user's choice separate from the transient sleep-timer fade.
    // A zero brightness is a fade command, not a persisted preference.
    private var userBrightness: Float = 1
    private var currentBrightness: Float = 1
    private var targetBrightness: Float = 1
    private var mode: UInt32 = 0
    private var active = true
    private var paused = false
    private var currentPalette = 0
    private var targetPalette = 0
    private var paletteMix: Float = 1
    private var frameRate = 60
    private var cadence = FlightCadence()

    /// Creates the renderer, compiling the bundled Metal source for this device.
    public init?(view: MTKView) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else { return nil }
        self.device = device
        self.commandQueue = queue

        let bundle = Bundle(for: FlightRenderer.self)
        let sourceURL = Self.resourceURL(named: "Flight", fileExtension: "msl", in: bundle)
        guard let sourceURL,
              let source = try? String(contentsOf: sourceURL, encoding: .utf8),
              let library = try? device.makeLibrary(source: source, options: nil),
              let skyVertex = library.makeFunction(name: "skyVertex"),
              let skyFragment = library.makeFunction(name: "skyFragment"),
              let starsVertex = library.makeFunction(name: "starVertex"),
              let starsFragment = library.makeFunction(name: "starFragment") else {
            return nil
        }

        let skyDescriptor = MTLRenderPipelineDescriptor()
        skyDescriptor.vertexFunction = skyVertex
        skyDescriptor.fragmentFunction = skyFragment
        skyDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        guard let skyPipeline = try? device.makeRenderPipelineState(descriptor: skyDescriptor) else {
            return nil
        }
        self.skyPipeline = skyPipeline

        let starsDescriptor = MTLRenderPipelineDescriptor()
        starsDescriptor.vertexFunction = starsVertex
        starsDescriptor.fragmentFunction = starsFragment
        starsDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        let attachment = starsDescriptor.colorAttachments[0]
        attachment?.isBlendingEnabled = true
        attachment?.sourceRGBBlendFactor = .one
        attachment?.destinationRGBBlendFactor = .oneMinusSourceAlpha
        attachment?.sourceAlphaBlendFactor = .one
        attachment?.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let starsPipeline = try? device.makeRenderPipelineState(descriptor: starsDescriptor) else {
            return nil
        }
        self.starsPipeline = starsPipeline

        let noiseDescriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg8Unorm,
                                                                         width: 256,
                                                                         height: 256,
                                                                         mipmapped: false)
        noiseDescriptor.usage = .shaderRead
        guard let noiseTexture = device.makeTexture(descriptor: noiseDescriptor) else { return nil }
        var randomField = [UInt8](repeating: 0, count: 256 * 256 * 2)
        var state: UInt32 = 2_987_123
        for index in randomField.indices {
            state ^= state << 13
            state ^= state >> 17
            state ^= state << 5
            randomField[index] = UInt8(truncatingIfNeeded: state >> 24)
        }
        randomField.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            noiseTexture.replace(region: MTLRegionMake2D(0, 0, 256, 256),
                                 mipmapLevel: 0,
                                 withBytes: base,
                                 bytesPerRow: 256 * 2)
        }
        self.noise = noiseTexture
        self.view = view
        super.init()

        view.device = device
        view.delegate = self
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 60
        view.enableSetNeedsDisplay = false
        view.isPaused = false
    }

    /// Update the persisted scene choices. Values are intentionally clamped
    /// here so a restored preference cannot make the shader unstable.
    public func update(speed: Float, density: Float, glow: Float, palette: Int, brightness: Float = 1, mode: Int = 0, frameRate: Int = 60) {
        setFrameRate(frameRate)
        self.mode = UInt32(min(2, max(0, mode)))
        targetSpeed = speed.clamped(to: 0.25...2)
        targetDensity = density.clamped(to: 0.35...1.6)
        targetGlow = glow.clamped(to: 0.4...1.6)
        if brightness > 0 {
            userBrightness = brightness.clamped(to: 0.35...1)
        }
        targetBrightness = active ? userBrightness : 0
        let next = min(max(palette, 0), 4)
        if next != targetPalette {
            currentPalette = effectivePalette
            targetPalette = next
            paletteMix = 0
        }
        if paused {
            currentSpeed = targetSpeed
            currentDensity = targetDensity
            currentGlow = targetGlow
            currentBrightness = targetBrightness
            currentPalette = targetPalette
            paletteMix = 1
            view?.setNeedsDisplay()
        }
    }

    /// Selects the display cadence without changing the flight's physical speed.
    /// Duplicate callbacks are rejected before a drawable or command buffer is allocated.
    private func setFrameRate(_ requested: Int) {
        let next = requested == 24 ? 24 : 60
        guard frameRate != next else { return }
        frameRate = next
        cadence = FlightCadence()
    }

    /// Starts or smoothly fades the field without discarding the saved settings.
    public func setActive(_ active: Bool) {
        self.active = active
        targetBrightness = active ? userBrightness : 0
        if paused {
            currentBrightness = targetBrightness
            view?.setNeedsDisplay()
        }
        if !paused { view?.isPaused = false }
    }

    /// Stops the display link while allowing a settings edit to redraw once.
    public func setPaused(_ paused: Bool) {
        self.paused = paused
        guard let view else { return }
        if paused {
            view.enableSetNeedsDisplay = true
            view.isPaused = true
            view.setNeedsDisplay()
        } else {
            lastDrawTime = CACurrentMediaTime()
            view.enableSetNeedsDisplay = false
            view.isPaused = false
        }
    }

    public func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let elapsed = max(0, now - (lastDrawTime ?? now))
        lastDrawTime = now
        // Paused settings edits need a fresh image at the same point in time.
        if !paused {
            let simulationDelta: Double
            if frameRate == 24 {
                guard let step = cadence.step(elapsed: elapsed) else { return }
                simulationDelta = step
            } else {
                simulationDelta = min(elapsed, 1.0 / 15.0)
            }
            let response = Float(1 - exp(-simulationDelta * 7))
            currentSpeed += (targetSpeed - currentSpeed) * response
            currentDensity += (targetDensity - currentDensity) * response
            currentGlow += (targetGlow - currentGlow) * response
            currentBrightness += (targetBrightness - currentBrightness) * response
            flightTime += simulationDelta * Double(currentSpeed)
            paletteMix = min(1, paletteMix + response * 0.72)
            if paletteMix >= 1 { currentPalette = targetPalette }
        }

        guard let drawable = view.currentDrawable,
              let descriptor = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else { return }
        let total = Float(fmod(flightTime, 64 * 16_777_216))
        let epoch = floor(total / 64)
        var uniforms = Uniforms(resolution: SIMD2(Float(view.drawableSize.width), Float(view.drawableSize.height)),
                                time: total - epoch * 64,
                                epoch: epoch,
                                speed: currentSpeed,
                                density: currentDensity,
                                glow: currentGlow,
                                brightness: currentBrightness,
                                palette: UInt32(currentPalette),
                                nextPalette: UInt32(targetPalette),
                                paletteMix: paletteMix, mode: mode)

        #if os(macOS)
        lastUniforms = uniforms
        #endif
        encode(encoder, uniforms: &uniforms)
        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private func encode(_ encoder: MTLRenderCommandEncoder, uniforms: inout Uniforms) {
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.setFragmentTexture(noise, index: 1)
        encoder.setRenderPipelineState(skyPipeline)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.setRenderPipelineState(starsPipeline)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: 2_400)
        encoder.endEncoding()
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        // MetalKit resizes the drawable automatically. Uniforms read its current dimensions at draw time.
    }

    private static func resourceURL(named name: String, fileExtension: String, in bundle: Bundle) -> URL? {
        let bundles = [bundle, Bundle.main]
        for candidate in bundles {
            if let url = candidate.url(forResource: name, withExtension: fileExtension) {
                return url
            }
            if let url = candidate.url(forResource: name,
                                       withExtension: fileExtension,
                                       subdirectory: "Resources") {
                return url
            }
        }
        return nil
    }

    #if os(macOS)
    // Render an exact copy of the most recent frame, without window decorations.
    // Presentable textures can be recycled immediately after display.
    private var lastUniforms: Uniforms?

    func snapshot() -> CGImage? {
        guard var frame = lastUniforms else { return nil }
        let w = Int(frame.resolution.x), h = Int(frame.resolution.y)
        guard w > 0, h > 0 else { return nil }
        let row = (w * 4 + 255) & ~255
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm,
                                                            width: w, height: h, mipmapped: false)
        desc.storageMode = .private
        desc.usage = .renderTarget
        guard let image = device.makeTexture(descriptor: desc),
              let staging = device.makeBuffer(length: row * h, options: .storageModeShared),
              let cmd = commandQueue.makeCommandBuffer() else { return nil }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = image
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = cmd.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        encode(encoder, uniforms: &frame)
        guard let blit = cmd.makeBlitCommandEncoder() else { return nil }
        blit.copy(from: image, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(),
                  sourceSize: MTLSize(width: w, height: h, depth: 1), to: staging,
                  destinationOffset: 0, destinationBytesPerRow: row, destinationBytesPerImage: row * h)
        blit.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        guard cmd.status == .completed, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(bytes: staging.contents(), count: row * h) as CFData)
        else { return nil }
        let format = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue))
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: row,
                       space: space, bitmapInfo: format, provider: provider, decode: nil,
                       shouldInterpolate: false, intent: .defaultIntent)
    }
    #endif

    private var effectivePalette: Int {
        paletteMix >= 0.5 ? targetPalette : currentPalette
    }
}

private extension Float {
    func clamped(to range: ClosedRange<Float>) -> Float {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
