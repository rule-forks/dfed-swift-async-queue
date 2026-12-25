import Foundation

/// What a run shows, in the order in which it happened.
final class Record: @unchecked Sendable {
    private let lock = NSLock()
    private var lines: [String] = []
    private var added: [Added] = []
    private var left = 0
    private var alive = 0
    private var met = Gate()
    private var empty: Gate?

    var text: String { lock.withLock { lines.joined(separator: "\n") } }

    func say(_ line: String) { lock.withLock { lines.append(line) } }

    func add(_ task: Added) { lock.withLock { added.append(task) } }

    func task(_ index: Int) -> Added? { lock.withLock { index < added.count ? added[index] : nil } }

    func expect(_ count: Int) {
        let met = Gate()
        lock.withLock {
            left = count
            self.met = met
        }
        if count == 0 { met.open() }
    }

    func started() {
        let met: Gate? = lock.withLock {
            left -= 1
            return left == 0 ? self.met : nil
        }
        met?.open()
    }

    func meet() async { await lock.withLock { met }.wait() }

    func took() { lock.withLock { alive += 1 } }

    func gave() {
        let empty: Gate? = lock.withLock {
            alive -= 1
            return alive == 0 ? self.empty : nil
        }
        empty?.open()
    }

    /// Waits until the queue let go of all work that ended.
    func released() async {
        let gate = Gate()
        let already = lock.withLock {
            empty = gate
            return alive == 0
        }
        if !already { await gate.wait() }
    }
}
