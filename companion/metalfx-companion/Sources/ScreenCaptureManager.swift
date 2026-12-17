import Foundation
import Metal
import CoreVideo
import CoreMedia
import ScreenCaptureKit

/// A selectable capture target: either a whole display or a single window.
struct CaptureSource {
    enum Kind {
        case display(SCDisplay)
        case window(SCWindow)
    }

    let kind: Kind
    let title: String

    /// Pixel dimensions of the source content.
    var pixelSize: (width: Int, height: Int) {
        switch kind {
        case .display(let display):
            return (display.width, display.height)
        case .window(let window):
            let scale = NSScreen.main?.backingScaleFactor ?? 2.0
            return (Int(window.frame.width * scale), Int(window.frame.height * scale))
        }
    }

    /// Build the ScreenCaptureKit filter for this source.
    func makeFilter() -> SCContentFilter {
        switch kind {
        case .display(let display):
            return SCContentFilter(display: display, excludingWindows: [])
        case .window(let window):
            return SCContentFilter(desktopIndependentWindow: window)
        }
    }
}

/// Receives converted Metal textures from the capture pipeline.
protocol CaptureFrameConsumer: AnyObject {
    /// Called on the capture queue. Implementations must be thread-safe.
    func consume(texture: MTLTexture, retaining cvTexture: CVMetalTexture)
}

/// Owns the `SCStream` and converts incoming `CVPixelBuffer`s into Metal textures.
final class ScreenCaptureManager: NSObject, SCStreamOutput {

    private let device: MTLDevice
    private var textureCache: CVMetalTextureCache?
    private var stream: SCStream?
    private let captureQueue = DispatchQueue(label: "com.metalfx.upscaler.capture", qos: .userInteractive)

    weak var consumer: CaptureFrameConsumer?

    /// Called on the main queue when capture fails after starting.
    var onError: ((String) -> Void)?

    private(set) var isRunning = false

    init(device: MTLDevice) {
        self.device = device
        super.init()
        CVMetalTextureCacheCreate(nil, nil, device, nil, &textureCache)
    }

    /// Enumerate everything the user can capture.
    static func availableSources() async throws -> [CaptureSource] {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)

        var sources: [CaptureSource] = []
        for (index, display) in content.displays.enumerated() {
            sources.append(CaptureSource(kind: .display(display), title: "Display \(index + 1) (\(display.width)x\(display.height))"))
        }
        for window in content.windows {
            guard let app = window.owningApplication else { continue }
            let name = window.title?.isEmpty == false ? window.title! : "(untitled)"
            sources.append(CaptureSource(kind: .window(window), title: "\(app.applicationName) — \(name)"))
        }
        return sources
    }

    /// Start capturing `source` at its native pixel size.
    func start(source: CaptureSource) async throws {
        await stop()

        let size = source.pixelSize
        let configuration = SCStreamConfiguration()
        configuration.width = size.width
        configuration.height = size.height
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.showsCursor = false
        configuration.queueDepth = 5
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 60)

        let newStream = SCStream(filter: source.makeFilter(), configuration: configuration, delegate: nil)
        try newStream.addStreamOutput(self, type: .screen, sampleHandlerQueue: captureQueue)
        try await newStream.startCapture()

        stream = newStream
        isRunning = true
    }

    /// Stop capturing and tear the stream down.
    func stop() async {
        guard let stream = stream else { return }
        try? await stream.stopCapture()
        self.stream = nil
        isRunning = false
    }

    // MARK: - SCStreamOutput

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sampleBuffer.isValid else { return }
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        guard let cache = textureCache else { return }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)

        var cvTexture: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            nil, cache, pixelBuffer, nil, .bgra8Unorm,
            width, height, 0, &cvTexture)

        guard status == kCVReturnSuccess, let cvTexture = cvTexture,
              let texture = CVMetalTextureGetTexture(cvTexture) else { return }

        consumer?.consume(texture: texture, retaining: cvTexture)
    }
}