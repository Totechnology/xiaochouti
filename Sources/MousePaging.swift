import AppKit

/// A press on empty space stays a possible click until it passes the drag threshold.
final class MousePaging {
    private enum Axis { case horizontal, vertical }

    private(set) var isTracking = false
    private weak var grid: Grid?
    private var origin = CGPoint.zero
    private var axis: Axis?
    private var samples: [(time: TimeInterval, dx: CGFloat)] = []

    func begin(at point: CGPoint, time: TimeInterval, grid: Grid) {
        cancel()
        self.grid = grid
        isTracking = true
        origin = point
        samples.append((time, 0))
    }

    func update(to point: CGPoint, time: TimeInterval) {
        guard let grid else { return }
        let dx = point.x - origin.x
        let dy = point.y - origin.y
        if axis == nil, max(abs(dx), abs(dy)) >= 6 {
            axis = abs(dx) > abs(dy) ? .horizontal : .vertical
        }
        guard axis == .horizontal, grid.pageCount > 1 else { return }
        samples.removeAll { time - $0.time > 0.11 }
        samples.append((time, dx))
        grid.track(dx) // Grid also provides resistance at the first and last pages.
    }

    func end(at point: CGPoint, time: TimeInterval) -> Bool {
        defer { reset() }
        update(to: point, time: time)
        guard let grid, let axis else { return false }
        guard axis == .horizontal, grid.pageCount > 1 else { return true }

        let dx = point.x - origin.x
        let direction: CGFloat = dx < 0 ? -1 : 1
        let target = grid.page - Int(direction)
        let distance = abs(dx)
        let threshold = min(150, max(60, grid.bounds.width * 0.12))
        // A short flick only counts while still moving. Pulling the page back before
        // release cancels the turn, even if the earlier part of the drag was fast.
        let first = samples[0]
        let elapsed = CGFloat(time - first.time)
        let velocity: CGFloat = elapsed > 0.002 ? (dx - first.dx) / elapsed : 0
        let flick = distance >= 28 && elapsed > 0 && (dx - first.dx) * direction > 500 * elapsed
        let reversed = samples.contains { $0.dx * direction > distance + 18 }
        if (0..<grid.pageCount).contains(target), distance > abs(point.y - origin.y),
           !reversed, distance >= threshold || flick {
            grid.go(to: target, velocity: velocity)
        } else {
            grid.snapBack(velocity: velocity)
        }
        return true
    }

    func cancel() {
        if axis == .horizontal { grid?.snapBack() }
        reset()
    }

    private func reset() {
        isTracking = false
        grid = nil
        axis = nil
        samples.removeAll(keepingCapacity: true)
    }
}
