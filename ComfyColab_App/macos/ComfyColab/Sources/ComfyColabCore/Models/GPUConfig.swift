import Foundation

/// Supported Google Colab GPU accelerator types.
public enum GPUType: String, Codable, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case t4 = "T4"
    case l4 = "L4"
    case g4 = "G4"
    case a100 = "A100"
    case h100 = "H100"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .t4:
            return "T4 (16 GB VRAM)"
        case .l4:
            return "L4 (24 GB VRAM)"
        case .g4:
            return "G4"
        case .a100:
            return "A100 (40/80 GB VRAM)"
        case .h100:
            return "H100 (80 GB VRAM)"
        }
    }

    /// True on Ampere+ architectures (`sm_80`+) where SageAttention binary wheels are supported.
    public var supportsSageAttention: Bool {
        switch self {
        case .t4:
            return false
        case .l4, .g4, .a100, .h100:
            return true
        }
    }

    /// Single-shape GPUs (`L4`, `G4`, `H100`) only support a fixed RAM profile on Colab; `--high-mem` can trigger 503/412 rejections.
    public var supportsHighMem: Bool {
        switch self {
        case .t4, .a100:
            return true
        case .l4, .g4, .h100:
            return false
        }
    }

    /// Next more available GPU tier to fall back to when Colab capacity for this tier is exhausted.
    public var fallbackGPU: GPUType? {
        switch self {
        case .h100:
            return .a100
        case .a100:
            return .l4
        case .l4, .g4:
            return .t4
        case .t4:
            return nil
        }
    }

    /// Approximate Colab Compute Units consumption rate per hour (reference estimate only).
    public func estimatedComputeUnitsPerHour(highMem: Bool) -> Double {
        let base: Double
        switch self {
        case .t4:
            base = 1.96
        case .l4:
            base = 4.82
        case .g4:
            base = 5.50
        case .a100:
            base = 11.77
        case .h100:
            base = 22.00
        }
        return (highMem && supportsHighMem) ? (base * 1.12) : base
    }
}

/// Hardware allocation parameters for provisioning a Colab GPU runtime.
public struct GPUConfig: Codable, Equatable, Hashable, Sendable {
    public var gpuType: GPUType
    public var highMem: Bool

    public static let `default` = GPUConfig()

    public init(gpuType: GPUType = .t4, highMem: Bool = false) {
        self.gpuType = gpuType
        self.highMem = highMem
    }

    /// True only when both High-RAM is requested and the selected GPU supports multiple RAM shapes.
    public var effectiveHighMem: Bool {
        highMem && gpuType.supportsHighMem
    }

    /// Builds arguments passed to `colab new` for creating a runtime.
    public func newCommandArguments(sessionName: String) -> [String] {
        var args = ["new", "-s", sessionName, "--gpu", gpuType.rawValue]
        if effectiveHighMem {
            args.append("--high-mem")
        }
        return args
    }
}
