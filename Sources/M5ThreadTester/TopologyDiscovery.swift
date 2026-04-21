import Darwin
import Foundation

/// Protocol for discovering Apple Silicon chip topology.
protocol TopologyDiscovering {
    func discoverTopology() throws -> ChipTopology
}

/// Reads an integer value from sysctl by name.
///
/// - Parameter name: The sysctl MIB name (e.g. `"hw.nperflevels"`).
/// - Throws: `TopologyError.sysctlFailed` if the call fails.
/// - Returns: The integer value reported by sysctl.
func sysctlInt(_ name: String) throws -> Int {
    var value: Int = 0
    var size = MemoryLayout<Int>.size
    let result = sysctlbyname(name, &value, &size, nil, 0)
    guard result == 0 else {
        throw TopologyError.sysctlFailed(name: name, errno: errno)
    }
    return value
}

/// Discovers the Apple Silicon chip topology via sysctl queries.
final class TopologyDiscovery: TopologyDiscovering {

    func discoverTopology() throws -> ChipTopology {
        // 1. Read performance level count
        let perfLevels = try sysctlInt("hw.nperflevels")

        // 2. Validate heterogeneous chip (must have at least 2 perf levels)
        guard perfLevels >= 2 else {
            throw TopologyError.notHeterogeneous
        }

        // 3. Read per-cluster core counts and total
        let pCoreCount = try sysctlInt("hw.perflevel0.logicalcpu")
        let eCoreCount = try sysctlInt("hw.perflevel1.logicalcpu")
        let totalLogicalCPUs = try sysctlInt("hw.logicalcpu_max")

        // 4. Validate consistency: P + E must equal total
        let sum = pCoreCount + eCoreCount
        guard sum == totalLogicalCPUs else {
            throw TopologyError.topologyMismatch(expected: totalLogicalCPUs, got: sum)
        }

        return ChipTopology(
            totalLogicalCPUs: totalLogicalCPUs,
            pCoreCount: pCoreCount,
            eCoreCount: eCoreCount,
            perfLevels: perfLevels
        )
    }
}
