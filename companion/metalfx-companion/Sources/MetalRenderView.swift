import AppKit
import Metal
import MetalKit
import CoreVideo

/// The Metal-backed view that displays the upscaled capture.
///
/// Capture frames arrive on a background queue; the render loop runs on the
/// main thread. A lock guards the single "latest frame" slot.
final class MetalRenderView: MTKView, MTKViewDelegate, CaptureFrameConsumer {

    private let upscaler: MetalFXUpscaler
    private let commandQueue: MTLCommandQueue
    private let frameLock = NSLock()

    private var latestTexture: MTLTexture?
    private var latestCVTexture: CVMetalTexture?

    /// Reported after each rendered frame: "in -> out @ scale".
    var onStats: ((String) -> Void)?

    /// Set when the last frame could not be upscaled (fallback blit used).
    private(set) var lastFrameWasUpscaled = false

    init?(frame: CGRect, device: MTLDevice) {
        guard let queue = device.makeCommandQueue() else { return nil }
        self.upscaler = MetalFXUpscaler(device: device)
        self.commandQueue = queue
        super.init(frame: frame, device: device)

        self.colorPixelFormat = .bgra8Unorm
        // MetalFX writes to the drawable with a compute encoder, so the
        // drawable texture must not be framebuffer-only.
        self.framebufferOnly = false
        self.autoResizeDrawable = true
        self.isPaused = false
        self.enableSetNeedsDisplay = false
        self.preferredFramesPerSecond = 60
        self.delegate = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    var upscalerSupported: Bool { upscaler.isSupported }

    /// Lock the drawable so a same-size window can still run a 2x MetalFX
    /// (the drawable is twice the view, the view presents it at game size).
    func forceDrawable(width: Int, height: Int) {
        autoResizeDrawable = false
        drawableSize = CGSize(width: width, height: height)
    }

    // MARK: - CaptureFrameConsumer

    func consume(texture: MTLTexture, retaining cvTexture: CVMetalTexture) {
        frameLock.lock()
        latestTexture = texture
        latestCVTexture = cvTexture
        frameLock.unlock()
    }

    // MARK: - MTKViewDelegate

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        // The scaler is rebuilt lazily in render() when the geometry changes.
    }

    func draw(in view: MTKView) {
        render()
    }

    // MARK: - Rendering

    private func render() {
        guard let drawable = currentDrawable,
              let commandBuffer = commandQueue.makeCommandBuffer() else { return }

        frameLock.lock()
        let source = latestTexture
        let cvTexture = latestCVTexture
        frameLock.unlock()

        // Keep the CVMetalTexture alive for the duration of this frame.
        defer { _ = cvTexture }

        guard let source = source else {
            commandBuffer.commit()
            return
        }

        let outW = Int(drawable.texture.width)
        let outH = Int(drawable.texture.height)
        let inW = source.width
        let inH = source.height

        let prepared = upscaler.prepare(
            inputWidth: inW, inputHeight: inH,
            outputWidth: outW, outputHeight: outH)

        if prepared, upscaler.encode(source: source, destination: drawable.texture, commandBuffer: commandBuffer) {
            lastFrameWasUpscaled = true
        } else {
            // Fallback: stretch-blit the overlapping region so the user still
            // sees their screen even when MetalFX cannot run.
            lastFrameWasUpscaled = false
            if let blit = commandBuffer.makeBlitCommandEncoder() {
                let copyW = min(inW, outW)
                let copyH = min(inH, outH)
                blit.copy(
                    from: source,
                    sourceSlice: 0,
                    sourceLevel: 0,
                    sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                    sourceSize: MTLSize(width: copyW, height: copyH, depth: 1),
                    to: drawable.texture,
                    destinationSlice: 0,
                    destinationLevel: 0,
                    destinationOrigin: MTLOrigin(x: 0, y: 0, z: 0))
                blit.endEncoding()
            }
        }

        commandBuffer.present(drawable)
        commandBuffer.commit()

        let scale = Double(outW) / Double(max(inW, 1))
        let mode = lastFrameWasUpscaled ? "MetalFX" : "blit"
        onStats?("\(inW)x\(inH) → \(outW)x\(outH)  ·  \(String(format: "%.2f", scale))x  ·  \(mode)")
    }
}