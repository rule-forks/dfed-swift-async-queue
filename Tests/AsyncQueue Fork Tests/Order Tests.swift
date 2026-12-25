import AsyncQueue
import Testing

/// What the original's tests of its own internals showed, here through its public API, and the order of the queues under load.
struct `Order Tests` {
    actor Log {
        var started: [Int] = []
        var ended: [Int] = []
        var running = 0
        var most = 0

        func start(_ number: Int) {
            started.append(number)
            running += 1
            most = max(most, running)
        }

        func end(_ number: Int) {
            ended.append(number)
            running -= 1
        }
    }

    actor Store {
        var started: [Int] = []
        private let queue: ActorQueue<Store>

        init() {
            queue = ActorQueue<Store>()
            queue.adoptExecutionContext(of: self)
        }

        nonisolated func record(_ number: Int, priority: TaskPriority) -> Task<Void, Never> {
            Task(priority: priority, on: queue) { store in
                store.started.append(number)
                await `Order Tests`.jitter(number)
            }
        }
    }

    struct Refusal: Error {}

    static func jitter(_ number: Int) async {
        for _ in 0..<(number * 7 % 5) {
            await Task.yield()
        }
    }

    /// Tasks that keep every thread of the pool busy until they are cancelled.
    static func load() -> [Task<Void, Never>] {
        (0..<64).map { number in
            Task(priority: number.isMultiple(of: 2) ? .high : .low) {
                while !Task.isCancelled {
                    await Task.yield()
                }
            }
        }
    }

    static func priority(_ number: Int) -> TaskPriority {
        [.low, .medium, .high][number % 3]
    }

    @Test(arguments: 0..<4)
    func `under load a FIFO queue ends each task before the next starts`(round: Int) async {
        let load = Self.load()
        let queue = FIFOQueue()
        let store = Store()
        let log = Log()
        for number in 0..<500 {
            let priority = Self.priority(number + round)
            let work: @Sendable () async -> Void = {
                await log.start(number)
                await Self.jitter(number)
                await log.end(number)
            }
            switch number % 3 {
            case 0:
                Task(priority: priority, on: queue) { await work() }

            case 1:
                Task(priority: priority, on: queue) { @MainActor in await work() }

            default:
                Task(priority: priority, on: queue, isolatedTo: store) { _ in await work() }
            }
        }
        await Task(on: queue) {}.value
        for task in load { task.cancel() }
        #expect(await log.started == Array(0..<500))
        #expect(await log.ended == Array(0..<500))
        #expect(await log.most == 1)
        #expect(queue.isIdle)
    }

    @Test(arguments: 0..<4)
    func `under load an actor queue starts its tasks in the order enqueued`(round: Int) async {
        let load = Self.load()
        let store = Store()
        let tasks = (0..<500).map { store.record($0, priority: Self.priority($0 + round)) }
        for task in tasks { await task.value }
        for task in load { task.cancel() }
        #expect(await store.started == Array(0..<500))
    }

    @Test
    func `a task that throws lets the next task start`() async {
        let queue = FIFOQueue()
        let store = Store()
        let first = Task(on: queue) { throw Refusal() }
        let second = Task(on: queue, isolatedTo: store) { _ in throw Refusal() }
        let third = Task(on: queue) { 3 }
        await #expect(throws: Refusal.self) { try await first.value }
        await #expect(throws: Refusal.self) { try await second.value }
        #expect(await third.value == 3)
    }

    @Test(arguments: [false, true])
    func `a higher priority task that waits raises the task ahead of it`(isolated: Bool) async {
        let queue = FIFOQueue()
        let store = Store()
        let (raised, raisedContinuation) = AsyncStream<TaskPriority>.makeStream()
        let (running, runningContinuation) = AsyncStream<Void>.makeStream()
        let work: @Sendable () async -> Void = {
            await withTaskPriorityEscalationHandler {
                runningContinuation.yield()
                for await priority in raised where priority >= .high {
                    return
                }
            } onPriorityEscalated: { _, priority in
                raisedContinuation.yield(priority)
            }
        }
        if isolated {
            Task(priority: .low, on: queue, isolatedTo: store) { _ in await work() }
        } else {
            Task(priority: .low, on: queue) { await work() }
        }
        var iterator = running.makeAsyncIterator()
        await iterator.next()
        // The first task returns only once it is raised, so a queue that did not raise it would hang the test.
        await Task(priority: .high, on: queue) {}.value
    }

    @Test
    func `while a task on an actor queue is suspended the next one starts`() async {
        let store = Store()
        let queue = ActorQueue<Store>()
        queue.adoptExecutionContext(of: store)
        let (opened, open) = AsyncStream<Void>.makeStream()
        let first = Task(on: queue) { _ in
            for await _ in opened {}
        }
        let second = Task(on: queue) { _ in open.finish() }
        await second.value
        await first.value
        #expect(queue.hasStartedAllWork)
    }

    @Test
    func `cancelling a cancellable queue leaves the queue's other tasks alone`() async {
        let queue = FIFOQueue()
        let cancellable = CancellableQueue(underlyingQueue: queue)
        let (opened, open) = AsyncStream<Void>.makeStream()
        let first = Task(on: queue) {
            for await _ in opened {}
            return Task.isCancelled
        }
        let second = Task(on: cancellable) { Task.isCancelled }
        let third = Task(on: queue) { Task.isCancelled }
        cancellable.cancelTasks()
        open.finish()
        #expect(await first.value == false)
        #expect(await second.value == true)
        #expect(await third.value == false)
    }
}
