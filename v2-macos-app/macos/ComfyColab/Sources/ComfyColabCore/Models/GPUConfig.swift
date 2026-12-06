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

    /// Builds arguments passed to `colab new` for creating a runtime.
    public func newCommandArguments(sessionName: String) -> [String] {
        var args = ["new", "-s", sessionName, "--gpu", gpuType.rawValue]
        if highMem {
            args.append("--high-mem")
        }
        return args
    }
}
