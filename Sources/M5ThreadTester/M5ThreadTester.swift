import Foundation

@main
struct M5ThreadTester {
    static func main() async throws {
        // 1. Discover topology
        let topology = try TopologyDiscovery().discoverTopology()
        print("Chip: \(topology.pCoreCount) P-Cores, \(topology.eCoreCount) E-Cores")

        // 2. Saturate all P-Cores
        let saturation = SaturationManager()
        try await saturation.saturatePCores(topology: topology)
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5s stabilization

        // 3. Launch 4 interactive threads (.userInteractive QoS, busy loop)
        let interactiveThreads = (0..<4).map { i in
            let t = Thread {
                var x: Double = 1.0
                while !Thread.current.isCancelled {
                    x = x * 1.000001 + 0.000001
                    if x > 1e15 { x = 1.0 }
                }
                _ = x
            }
            t.qualityOfService = .userInteractive
            t.name = "interactive-\(i)"
            return t
        }
        interactiveThreads.forEach { $0.start() }

        // 4. Hold for user to inspect via Instruments
        print("Running... attach Instruments now. Press Ctrl+C to stop.")
        try await Task.sleep(nanoseconds: 30_000_000_000) // 30s

        // 5. Cleanup
        interactiveThreads.forEach { $0.cancel() }
        saturation.stopSaturation()
        print("Done.")
    }
}
