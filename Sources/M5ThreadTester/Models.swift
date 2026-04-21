import Foundation

/// Holds the discovered Apple Silicon chip topology.
struct ChipTopology {
    let totalLogicalCPUs: Int
    let pCoreCount: Int
    let eCoreCount: Int
    let perfLevels: Int
}

/// Errors thrown during topology discovery.
enum TopologyError: Error {
    case notHeterogeneous
    case topologyMismatch(expected: Int, got: Int)
    case sysctlFailed(name: String, errno: Int32)
}

/// Errors thrown during P-Core saturation.
enum SaturationError: Error {
    case threadStartTimeout(started: Int, expected: Int)
}
