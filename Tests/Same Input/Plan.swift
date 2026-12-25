struct Plan: Sendable {
    let floor: TaskPriority?
    let caller: TaskPriority
    let waves: [Wave]

    init(_ random: inout Random) {
        floor = random.chance(30) ? random.pick(Step.priorities) : nil
        caller = random.pick([.utility, .medium, .high])
        var number = 0
        var waves: [Wave] = []
        for _ in 0..<random.number(1...3) {
            waves.append(Wave(&random, number: &number))
        }
        self.waves = waves
    }

    var text: String {
        let floor = floor.map { "\($0.rawValue)" } ?? "none"
        return "floor \(floor), caller \(caller.rawValue)\n" + waves.map(\.text).joined(separator: "\n")
    }
}
