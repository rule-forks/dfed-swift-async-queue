import Foundation

/// Lets waiting work go on once it is opened, cancelled work included.
final class Gate: @unchecked Sendable {
    private let lock = NSLock()
    private var opened = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func open() {
        let resumed = lock.withLock {
            defer { waiting = [] }
            opened = true
            return waiting
        }
        for continuation in resumed { continuation.resume() }
    }

    func wait() async {
        await withCheckedContinuation { continuation in
            let passes = lock.withLock {
                if !opened { waiting.append(continuation) }
                return opened
            }
            if passes { continuation.resume() }
        }
    }
}
