import AsyncQueue

enum Run {
    /// Adds the waves one after the other, and gives all that each task saw.
    static func waves(of plan: Plan, on kind: Line.Kind) throws -> String {
        try waited {
            await Task(priority: plan.caller) {
                let line = Line(kind, floor: plan.floor)
                let record = Record()
                var ended = 0
                for (number, wave) in plan.waves.enumerated() {
                    record.expect(wave.count)
                    let add: @Sendable () -> Void = {
                        Work.$wave.withValue(number) { Self.add(wave, to: line, record: record) }
                    }
                    if wave.held { await line.hold(add) } else { add() }
                    ended = await end(from: ended, line: line, record: record)
                }
                return record.text
            }.value
        }
    }

    private static func add(_ wave: Wave, to line: Line, record: Record) {
        if wave.sweep == 0 { line.cancel() }
        for (index, step) in wave.steps.enumerated() {
            line.add(step, record: record, known: wave.held)
            if wave.sweep == index + 1 { line.cancel() }
        }
        if wave.held { record.say("added, done \(line.isDone())") }
    }

    /// Waits for each task from the given one on, and answers how many there are.
    private static func end(from first: Int, line: Line, record: Record) async -> Int {
        var results: [(number: Int, text: String)] = []
        var index = first
        while let task = record.task(index) {
            results.append((task.number, await task.result()))
            index += 1
        }
        await record.released()
        line.cancel()
        for result in results.sorted(by: { $0.number < $1.number }) { record.say("\(result.number) \(result.text)") }
        for index in first..<index {
            if let task = record.task(index), task.isCancelled() { record.say("\(task.number) stays cancelled") }
        }
        record.say("ended, done \(line.isDone())")
        return index
    }

    /// What a task added at medium priority gets.
    private static func priority(_ stated: TaskPriority?) -> TaskPriority {
        guard let stated, stated.rawValue != 0 else { return .medium }
        return stated
    }

    /// Lets each task of a FIFO queue wait until it has the highest priority of the tasks behind it.
    static func raised(_ plan: Plan) throws -> String {
        try waited {
            let queue = FIFOQueue(priority: plan.floor)
            let record = Record()
            let steps = plan.waves.flatMap(\.steps).prefix(12)
            let priorities = steps.map { max(priority($0.priority), plan.floor ?? .background) }
            for (index, step) in steps.enumerated() {
                let behind = priorities.dropFirst(index + 1).max()
                let work: @Sendable () async -> Void = {
                    while let behind, Task.currentPriority < behind { await Task.yield() }
                    record.say("\(step.number) runs at \(Task.currentPriority.rawValue)")
                }
                if step.place == .main {
                    Task(priority: step.priority, on: queue) { @MainActor in await work() }
                } else {
                    Task(priority: step.priority, on: queue) { await work() }
                }
            }
            let last = Gate()
            // At the lowest priority, so that it raises no task ahead of it.
            Task(priority: .background, on: queue) { last.open() }
            await last.wait()
            return record.text
        }
    }

    /// Adds work to a queue and to the main actor itself in turn, and gives the order in which all of it starts there.
    static func shared(_ plan: Plan, on kind: Line.Kind) throws -> String {
        try waited {
            let record = Record()
            let steps = Array(plan.waves.flatMap(\.steps).prefix(20))
            let fifo = FIFOQueue()
            let queue = ActorQueue<MainActor>()
            queue.adoptExecutionContext(of: MainActor.shared)
            let tasks = await MainActor.run {
                steps.map { step in
                    let work: @MainActor @Sendable () -> Void = { record.say("\(step.number)") }
                    return switch (step.place, kind) {
                    case (.free, _): Task(priority: .medium) { @MainActor in work() }
                    case (_, .fifo): Task(priority: .medium, on: fifo) { @MainActor in work() }
                    default: Task(priority: .medium, on: queue) { @MainActor in work() }
                    }
                }
            }
            for task in tasks { await task.value }
            return record.text
        }
    }
}
