import AppKit

/// Run with ./benchmark.sh [path/to/Sources]. Main-thread CPU only, not GPU or display latency.
@main
enum PagingBenchmark {
    private struct Sample {
        var handler: Double
        var includingDisplay: Double

        static func += (lhs: inout Sample, rhs: Sample) {
            lhs.handler += rhs.handler
            lhs.includingDisplay += rhs.includingDisplay
        }
    }

    static func main() {
        guard let domain = Bundle.main.bundleIdentifier, domain.hasPrefix("com.xiaochouti.PagingBenchmark.") else {
            fatalError("Run with benchmark.sh to isolate benchmark preferences")
        }
        defer { UserDefaults.standard.removePersistentDomain(forName: domain) }
        _ = NSApplication.shared
        let frame = NSRect(x: 0, y: 0, width: 1440, height: 936)
        let window = DrawerWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        let view = LauncherView(frame: frame)
        window.contentView = view
        window.appearance = NSAppearance(named: .darkAqua)
        let grid = view.grid
        let entries = AppCatalog.scan()
        precondition(entries.count >= 2)
        var utilities = entries.filter(\.isUtility).map(\.id)
        if utilities.count < 2 { utilities = entries.prefix(2).map(\.id) }
        // Preserve the real catalog and its icons. Pad only on very small installations.
        var apps = entries
        while apps.count - utilities.count + 1 < 70 {
            let app = entries[apps.count % entries.count]
            apps.append(AppEntry(id: "benchmark-\(apps.count)", name: app.name, url: app.url))
        }
        view.catalog = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, $0) })
        view.store.sync(ids: apps.map(\.id), utilities: utilities)
        view.needsLayout = true
        view.layoutSubtreeIfNeeded()
        precondition(grid.pageSize == 35 && grid.items.count >= 70)
        precondition(grid.items.prefix(70).contains(where: \.isFolder))
        func flush() {
            view.displayIfNeeded()
            CATransaction.flush()
        }
        func idle(_ seconds: Double) {
            RunLoop.current.run(until: Date().addingTimeInterval(seconds))
        }
        func measure(_ action: () -> Void) -> Sample {
            let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            action()
            let stop = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            flush()
            let flushed = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            return Sample(handler: Double(stop - start) / 1_000_000,
                          includingDisplay: Double(flushed - start) / 1_000_000)
        }
        func report(_ label: String, _ samples: [Sample]) {
            func stats(_ values: [Double]) -> String {
                let sorted = values.sorted()
                if sorted.count == 1 { return String(format: "%.3f", sorted[0]) }
                let p95 = Int(ceil(0.95 * Double(sorted.count))) - 1
                let median = (sorted[(sorted.count - 1)/2] + sorted[sorted.count/2]) / 2
                return String(format: "median %.3f p95 %.3f", median, sorted[p95])
            }
            print("\(label) n=\(samples.count)  handler \(stats(samples.map(\.handler)))  incl. display \(stats(samples.map(\.includingDisplay)))")
        }
        print("Offscreen 1440×936, \(grid.pageCount) pages, \(grid.items.count) tiles, motion=\(Motion.enabled), main-thread CPU in ms")
        flush()
        idle(0.75)
        var starts = [Sample](), updates = [Sample](), commits = [Sample](), cancels = [Sample](), totals = [Sample]()
        for turn in 0...32 {
            autoreleasepool {
                let cancel = turn > 0 && turn % 4 == 0
                let target = 1 - grid.page
                let direction: CGFloat = target == 1 ? -1 : 1
                let start = measure { grid.track(direction * 8) }
                var total = start
                for step in 1...10 {
                    let amount = direction * CGFloat(8 + step * (cancel ? 4 : 42))
                    let update = measure { grid.track(amount) }
                    if turn > 0 { updates.append(update) }
                    total += update
                }
                let end = measure {
                    if cancel { grid.snapBack() } else { grid.go(to: target) }
                }
                total += end
                if turn == 0 {
                    report("First track", [start])
                    report("First go", [end])
                    report("First page turn", [total])
                } else {
                    starts.append(start)
                    if cancel { cancels.append(end) }
                    else { commits.append(end); totals.append(total) }
                }
                precondition(grid.page == (cancel ? 1 - target : target))
                idle(0.30) // Let each animation complete outside the measured interval.
            }
        }
        precondition(!window.isVisible)
        report("Warm track start", starts)
        report("Warm track update", updates)
        report("Warm go", commits)
        report("Warm snapBack", cancels)
        report("Warm page turn (11 tracks + go)", totals)
    }
}
