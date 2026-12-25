import Dispatch

/// What the task of one step does.
final class Work: Sendable {
    struct Refused: Error { let number: Int }

    @TaskLocal static var wave = -1

    static let main: DispatchSpecificKey<Bool> = {
        let key = DispatchSpecificKey<Bool>()
        DispatchQueue.main.setSpecific(key: key, value: true)
        return key
    }()

    let step: Step
    let record: Record
    let line: Line
    /// Whether all of its wave was added before any of it started, so that what is left when it starts is known.
    let known: Bool

    init(_ step: Step, record: Record, line: Line, known: Bool) {
        self.step = step
        self.record = record
        self.line = line
        self.known = known
        record.took()
    }

    deinit { record.gave() }

    /// The part before the task first suspends.
    func start() {
        let place = DispatchQueue.getSpecific(key: Self.main) == true ? "main" : "elsewhere"
        let priority = Task.basePriority.map { "\($0.rawValue)" } ?? "none"
        record.say(
            "\(step.number) starts on \(place), priority \(priority), name \(Task.name ?? "none"), wave \(Self.wave), "
                + "cancelled \(Task.isCancelled)" + (known ? ", done \(line.isDone())" : "")
        )
        for inner in step.inner { line.add(inner, record: record, known: known) }
        record.started()
    }

    func end() async -> String {
        for _ in 0..<step.yields { await Task.yield() }
        if line.ordered {
            record.say("\(step.number) ends")
        } else if step.meets {
            await record.meet()
        }
        return "gave \(step.number)"
    }

    func endOrRefuse() async throws -> String {
        let value = await end()
        if step.refuses { throw Refused(number: step.number) }
        return value
    }
}
