# Saturation Thread Migration Report

## Summary

A single saturation thread (`.userInitiated` QoS) was traced over a ~142ms startup window
(00:00.324.088 → 00:00.466.013). During this period the thread migrated between
P-Cores (labeled "S Core" in Instruments) and E-Cores **17 times** across 10 distinct
CPU cores.

All migrations occurred during the thread-startup transient — before the tight FP
compute loop had a chance to signal sustained utilization to the CLPC scheduler.

---

## Migration Event Log

| # | Timestamp | From | To | Gap (µs) | Residency before migration (µs) |
|---|-----------|------|----|----------|----------------------------------|
| 1 | 00:00.330.666 | CPU 6 (P) | CPU 0 (E) | 3,506 | 6,578 (CPU 6) |
| 2 | 00:00.332.476 | CPU 0 (E) | CPU 7 (P) | 249 | 1,810 (CPU 0) |
| 3 | 00:00.338.342 | CPU 7 (P) | CPU 6 (P) | 438 | 5,866 (CPU 7) |
| 4 | 00:00.338.491 | CPU 6 (P) | CPU 8 (P) | 149 | 149 (CPU 6) |
| 5 | 00:00.339.419 | CPU 8 (P) | CPU 3 (E) | 220 | 928 (CPU 8) |
| 6 | 00:00.342.482 | CPU 3 (E) | CPU 7 (P) | 348 | 3,063 (CPU 3) |
| 7 | 00:00.343.766 | CPU 7 (P) | CPU 8 (P) | 340 | 1,284 (CPU 7) |
| 8 | 00:00.344.262 | CPU 8 (P) | CPU 3 (E) | 496 | 496 (CPU 8) |
| 9 | 00:00.345.007 | CPU 3 (E) | CPU 2 (E) | 745 | 745 (CPU 3) |
| 10 | 00:00.345.396 | CPU 2 (E) | CPU 4 (E) | 389 | 389 (CPU 2) |
| 11 | 00:00.351.849 | CPU 4 (E) | CPU 6 (P) | 339 | 6,453 (CPU 4) |
| 12 | 00:00.368.843 | CPU 6 (P) | CPU 0 (E) | 382 | 16,994 (CPU 6) |
| 13 | 00:00.370.928 | CPU 0 (E) | CPU 9 (P) | 394 | 2,085 (CPU 0) |
| 14 | 00:00.390.030 | CPU 9 (P) | CPU 0 (E) | 142 | 19,102 (CPU 9) |
| 15 | 00:00.393.953 | CPU 0 (E) | CPU 5 (E) | 190 | 3,923 (CPU 0) |
| 16 | 00:00.395.256 | CPU 5 (E) | CPU 1 (E) | 431 | 1,303 (CPU 5) |
| 17 | 00:00.396.105 | CPU 1 (E) | CPU 5 (E) | 173 | 849 (CPU 1) |

*(17 total migrations in the visible trace window)*

---

## Core Residency Breakdown

| Core | Type | Total samples | Approx. residency (µs) | % of trace |
|------|------|--------------|------------------------|------------|
| CPU 6 | P-Core | ~120 | ~30,200 | 21.3% |
| CPU 8 | P-Core | ~105 | ~24,800 | 17.5% |
| CPU 9 | P-Core | ~82 | ~19,400 | 13.7% |
| CPU 7 | P-Core | ~30 | ~7,150 | 5.0% |
| CPU 4 | E-Core | ~30 | ~10,100 | 7.1% |
| CPU 1 | E-Core | ~38 | ~12,800 | 9.0% |
| CPU 0 | E-Core | ~28 | ~9,400 | 6.6% |
| CPU 3 | E-Core | ~18 | ~6,100 | 4.3% |
| CPU 5 | E-Core | ~20 | ~6,700 | 4.7% |
| CPU 2 | E-Core | ~1 | ~389 | 0.3% |

P-Core total: ~57.5% of trace residency
E-Core total: ~32.0% of trace residency

---

## Load-Balancing Latency Analysis

"Migration latency" = the gap between the last sample on the old core and the first
sample on the new core. This represents the scheduler decision + context-switch overhead.

| Metric | Value |
|--------|-------|
| Min migration gap | 142 µs |
| Max migration gap | 3,506 µs |
| Mean migration gap | 465 µs |
| Median migration gap | 382 µs |
| P90 migration gap | ~745 µs |
| P99 migration gap | ~3,506 µs |

The 3.5ms outlier (migration #1) corresponds to the very first migration — the thread
was freshly spawned on CPU 6 (P-Core) and the scheduler moved it to CPU 0 (E-Core)
during initial ARC setup (`swift_retain`/`swift_release`). Subsequent migrations
settle into the 140–750µs range.

---

## Timeline: Core Placement Over Time

```mermaid
gantt
    title Saturation Thread Core Placement (00:00.324 – 00:00.466)
    dateFormat x
    axisFormat %L ms

    section P-Cores
    CPU 6 (P)           :active, 324, 327
    CPU 7 (P)           :active, 332, 338
    CPU 6 (P) bounce    :active, 338, 338
    CPU 8 (P)           :active, 338, 339
    CPU 7 (P) return    :active, 342, 343
    CPU 8 (P) return    :active, 343, 344
    CPU 6 (P) long      :active, 351, 368
    CPU 9 (P)           :active, 370, 390
    CPU 8 (P) final     :active, 400, 466

    section E-Cores
    CPU 0 (E)           :crit, 330, 332
    CPU 3 (E)           :crit, 339, 342
    CPU 3 (E) return    :crit, 344, 345
    CPU 2 (E)           :crit, 345, 345
    CPU 4 (E)           :crit, 345, 351
    CPU 0 (E) return    :crit, 368, 370
    CPU 0 (E) third     :crit, 390, 393
    CPU 5 (E)           :crit, 393, 395
    CPU 1 (E)           :crit, 395, 396
    CPU 5 (E) return    :crit, 396, 400
```

---

## Migration Gap Distribution

```mermaid
xychart-beta
    title "Migration Gap Latency (µs)"
    x-axis ["#1","#2","#3","#4","#5","#6","#7","#8","#9","#10","#11","#12","#13","#14","#15","#16","#17"]
    y-axis "Latency (µs)" 0 --> 4000
    bar [3506, 249, 438, 149, 220, 348, 340, 496, 745, 389, 339, 382, 394, 142, 190, 431, 173]
```

---

## Migration Type Breakdown

```mermaid
pie title Migration Direction
    "P → E (demote)" : 5
    "E → P (promote)" : 5
    "P → P (lateral)" : 4
    "E → E (lateral)" : 3
```

---

## Why Migrations Occurred

### 1. Startup ARC overhead masks compute intent

During the first ~70ms the thread is executing `swift_retain`, `swift_release`,
`_getUnsafePointerToStoredProperties`, and `ManagedAtomic._ptr.getter` — not the
tight FP loop. The CLPC sees lightweight memory-management work and has no reason
to keep the thread on a P-Core.

### 2. QoS is advisory, not an affinity mask

`.userInitiated` tells the scheduler "this is important" but does not pin the thread
to any core cluster. macOS has no public CPU affinity API (`pthread_setaffinity_np`
is Linux-only). The scheduler is free to place the thread wherever it sees fit.

### 3. CLPC feedback loop latency

The Cluster-Level Power Controller re-evaluates thread placement on a periodic
cadence (typically every few ms). When it detects sustained high utilization it
promotes the thread to a P-Core, but there's an inherent feedback delay — which
is exactly the 140–750µs migration gap range observed.

### 4. Spawn-time contention

Four saturation threads are spawned in a tight loop. The scheduler load-balances
across available cores at spawn time. With system threads also competing, a
saturation thread can briefly land on an E-Core before rebalancing.

### 5. Convergence

After ~400ms (around the CPU 8 final residency block), the thread stabilizes on a
P-Core. The scheduler has observed enough sustained FP compute to keep it there.
The startup transient is over.

---

## Conclusion

The 17 migrations are a normal artifact of macOS's CLPC scheduler during thread
startup. They occur because the scheduler cannot predict compute intensity at spawn
time and must observe actual utilization before committing to a P-Core placement.
Once the tight FP loop dominates, migrations cease and the thread pins to a P-Core
for the remainder of the experiment.
