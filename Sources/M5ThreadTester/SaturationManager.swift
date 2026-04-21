import Atomics
import Foundation

/// Protocol for saturating P-Cores with busy-work threads.
protocol CoreSaturating {
    func saturatePCores(topology: ChipTopology) async throws
    func stopSaturation()
    var isFullySaturated: Bool { get }
}

/// Spawns one busy-work thread per P-Core at `.userInitiated` QoS.
final class SaturationManager: CoreSaturating {

    /// Threads spawned for saturation.
    private var threads: [Thread] = []

    /// Number of threads that have started running.
    private let readyCount = ManagedAtomic<Int>(0)

    /// Signal to stop all saturation threads.
    private let stopFlag = ManagedAtomic<Bool>(false)

    /// Expected P-Core count (set during saturation).
    private var expectedCount: Int = 0

    /// Timeout in seconds for all threads to become ready.
    private let startTimeout: TimeInterval = 5.0

    var isFullySaturated: Bool {
        readyCount.load(ordering: .relaxed) == expectedCount && expectedCount > 0
    }

    func saturatePCores(topology: ChipTopology) async throws {
        expectedCount = topology.pCoreCount
        stopFlag.store(false, ordering: .relaxed)
        readyCount.store(0, ordering: .relaxed)

        // Capture references for the thread closures.
        let ready = readyCount
        let stop = stopFlag

        // Spawn one thread per P-Core.
        for i in 0..<topology.pCoreCount {
            let thread = Thread {
                // Signal that this thread is running.
                ready.wrappingIncrement(ordering: .relaxed)

                // Tight floating-point compute loop — no yielding.
                var x: Double = 1.0
                while !stop.load(ordering: .relaxed) {
                    x = x * 1.000001 + 0.000001
                    if x > 1e15 { x = 1.0 }
                }
                // Prevent the compiler from optimizing away the loop.
                _ = x
            }
            thread.qualityOfService = .userInitiated
            thread.name = "saturation-\(i)"
            thread.start()
            threads.append(thread)
        }

        // Wait for all threads to signal readiness.
        let deadline = Date().addingTimeInterval(startTimeout)
        while readyCount.load(ordering: .relaxed) < expectedCount {
            if Date() > deadline {
                let started = readyCount.load(ordering: .relaxed)
                stopSaturation()
                throw SaturationError.threadStartTimeout(
                    started: started, expected: expectedCount
                )
            }
            try await Task.sleep(nanoseconds: 1_000_000) // 1ms poll
        }
    }

    func stopSaturation() {
        stopFlag.store(true, ordering: .relaxed)
        threads.forEach { $0.cancel() }
        threads.removeAll()
    }
}
