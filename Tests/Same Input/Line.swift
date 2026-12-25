import AsyncQueue

/// A queue of any kind.
struct Line: Sendable {
    enum Kind: Sendable {
        case fifo, actor, main, shared, cancellableFIFO, cancellableActor, cancellableMain
    }

    /// Whether a task ends before the next one starts.
    let ordered: Bool
    /// Whether no work is left: for a FIFO queue unended, for an actor's queue unstarted.
    let isDone: @Sendable () -> Bool
    let cancel: @Sendable () -> Void
    /// Runs its work while no task of the queue can start.
    let hold: @Sendable (@escaping @Sendable () -> Void) async -> Void
    let put: @Sendable (Work) -> Added

    func add(_ step: Step, record: Record, known: Bool) {
        let task = put(Work(step, record: record, line: self, known: known))
        record.add(task)
        if step.cancelled { task.cancel() }
    }

    init(_ kind: Kind, floor: TaskPriority?) {
        switch kind {
        case .fifo: self.init(FIFOQueue(priority: floor))
        case .actor: self.init(ActorQueue<Store>(priority: floor), of: Store())
        case .main: self.init(Self.main(floor: floor))
        case .shared: self.init(MainActor.queue)
        case .cancellableFIFO: self.init(cancelling: FIFOQueue(priority: floor))
        case .cancellableActor: self.init(cancelling: ActorQueue<Store>(priority: floor), of: Store())
        case .cancellableMain: self.init(cancelling: Self.main(floor: floor))
        }
    }

    private static func main(floor: TaskPriority?) -> ActorQueue<MainActor> {
        let queue = ActorQueue<MainActor>(priority: floor)
        queue.adoptExecutionContext(of: MainActor.shared)
        return queue
    }
}
