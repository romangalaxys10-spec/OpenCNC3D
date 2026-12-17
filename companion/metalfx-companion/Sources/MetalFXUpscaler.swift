import Metal
import MetalFX

/// Thin wrapper around `MTLFXSpatialScaler`.
///
/// The scaler is geometry-specific: it must be rebuilt whenever the input or
/// output dimensions change (window resize, new capture source). This type
/// caches the current geometry and rebuilds only when needed.
final class MetalFXUpscaler {

    private let device: MTLDevice
    private var scaler: MTLFXSpatialScaler?

    private var cachedInW = 0
    private var cachedInH = 0
    private var cachedOutW = 0
    private var cachedOutH = 0

    /// Human-readable reason the last `prepare` call failed, if any.
    private(set) var lastError: String?

    init(device: MTLDevice) {
        self.device = device
    }

    /// Whether this GPU supports MetalFX spatial upscaling at all.
    var isSupported: Bool {
        MTLFXSpatialScalerDescriptor.supportsDevice(device)
    }

    /// The scale factor currently configured, e.g. 2.0 for 2x.
    var currentScaleFactor: Double {
        guard cachedInW > 0, cachedOutW > 0 else { return 0 }
        return Double(cachedOutW) / Double(cachedInW)
    }

    /// Ensure a scaler exists for this exact geometry.
    ///
    /// Returns `false` when upscaling is not possible (output not larger than
    /// input, zero dimensions, or the GPU refused to build a scaler). Callers
    /// should fall back to a plain blit in that case.
    @discardableResult
    func prepare(inputWidth: Int, inputHeight: Int, outputWidth: Int, outputHeight: Int) -> Bool {
        guard inputWidth > 0, inputHeight > 0, outputWidth > 0, outputHeight > 0 else {
            lastError = "zero-sized geometry"
            return false
        }
        // MetalFX spatial scaling requires the output to be strictly larger.
        guard outputWidth > inputWidth || outputHeight > inputHeight else {
            lastError = "output (\(outputWidth)x\(outputHeight)) is not larger than input (\(inputWidth)x\(inputHeight))"
            return false
        }

        if scaler != nil,
           cachedInW == inputWidth, cachedInH == inputHeight,
           cachedOutW == outputWidth, cachedOutH == outputHeight {
            return true
        }

        let descriptor = MTLFXSpatialScalerDescriptor()
        descriptor.colorTextureFormat = .bgra8Unorm
        descriptor.outputTextureFormat = .bgra8Unorm
        descriptor.inputWidth = inputWidth
        descriptor.inputHeight = inputHeight
        descriptor.outputWidth = outputWidth
        descriptor.outputHeight = outputHeight
        descriptor.colorProcessingMode = .perceptual

        guard let newScaler = descriptor.makeSpatialScaler(device: device) else {
            scaler = nil
            lastError = "makeSpatialScaler returned nil for \(inputWidth)x\(inputHeight) -> \(outputWidth)x\(outputHeight)"
            return false
        }

        scaler = newScaler
        cachedInW = inputWidth
        cachedInH = inputHeight
        cachedOutW = outputWidth
        cachedOutH = outputHeight
        lastError = nil
        return true
    }

    /// Encode the upscale into `commandBuffer`.
    ///
    /// `source` must be the texture the scaler was prepared for; `destination`
    /// must match the prepared output size.
    @discardableResult
    func encode(source: MTLTexture, destination: MTLTexture, commandBuffer: MTLCommandBuffer) -> Bool {
        guard let scaler = scaler else { return false }
        scaler.colorTexture = source
        scaler.outputTexture = destination
        scaler.inputContentWidth = source.width
        scaler.inputContentHeight = source.height
        scaler.encode(commandBuffer: commandBuffer)
        return true
    }
}