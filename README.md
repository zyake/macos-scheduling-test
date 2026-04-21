# M5 Thread Assignment Tester

A Swift CLI tool that tests thread-to-core assignment behavior on Apple Silicon. It saturates all P-Cores with busy work, then launches interactive-priority threads so you can observe how macOS schedules them using Instruments.

## What it does

1. Discovers chip topology via `sysctl` (P-Core count, E-Core count, perf levels)
2. Spawns one busy-work thread per P-Core at `.userInitiated` QoS
3. Waits 0.5s for the scheduler to stabilize
4. Launches 4 threads at `.userInteractive` QoS with tight compute loops
5. Holds everything running for 30 seconds — attach Instruments during this window
6. Cleans up and exits

## Requirements

- macOS 13.0+
- Apple Silicon (M1/M2/M3/M4/M5 — any heterogeneous chip with ≥2 perf levels)
- Swift 5.9+

## Build & Run

```bash
swift build
swift run M5ThreadTester
```

## Usage with Instruments

1. Open Instruments and create a new trace with the **CPU Profiler** or **System Trace** template
2. Run the tester:
   ```bash
   swift run M5ThreadTester
   ```
3. In Instruments, attach to the `M5ThreadTester` process
4. Start recording — you have 30 seconds to capture thread-to-core placement
5. Look for threads named `saturation-0` through `saturation-N` and `interactive-0` through `interactive-3`

## Project Structure

```
├── Package.swift                          # Swift package manifest
├── Sources/M5ThreadTester/
│   ├── Models.swift                       # ChipTopology, TopologyError, SaturationError
│   ├── TopologyDiscovery.swift            # sysctl-based chip topology discovery
│   ├── SaturationManager.swift            # P-Core saturation with atomic coordination
│   └── M5ThreadTester.swift               # @main entry point and orchestration
└── README.md
```

## Architecture

```mermaid
graph TD
    Main["M5ThreadTester.swift"] --> TD["TopologyDiscovery<br/>(sysctl queries)"]
    Main --> SM["SaturationManager<br/>(N threads @ .userInitiated)"]
    Main --> IT["Interactive Threads<br/>(4 threads @ .userInteractive)"]
    SM -.->|all ready| IT
```

## How it works

**TopologyDiscovery** reads four sysctl keys to build a `ChipTopology`:
- `hw.nperflevels` — must be ≥2 (heterogeneous chip)
- `hw.perflevel0.logicalcpu` — P-Core count
- `hw.perflevel1.logicalcpu` — E-Core count
- `hw.logicalcpu_max` — total logical CPUs (validated: P + E must equal total)

**SaturationManager** spawns one `Thread` per P-Core, each running a tight floating-point loop that never yields. It uses `ManagedAtomic` (from [swift-atomics](https://github.com/apple/swift-atomics)) for a ready counter and stop flag. If threads don't start within 5 seconds, it throws `threadStartTimeout`.

**Interactive threads** are plain `Thread` instances at `.userInteractive` QoS with the same busy-loop pattern. The interesting question is: where does macOS place them when all P-Cores are already occupied?

## Dependencies

| Package | Version | Purpose |
|---------|---------|---------|
| [swift-atomics](https://github.com/apple/swift-atomics) | 1.2.0+ | Lock-free thread coordination (`ManagedAtomic`) |

## License

This project is released into the public domain. No license, no restrictions — use it however you want.
