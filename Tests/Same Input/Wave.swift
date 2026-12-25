/// Work added at once, after all earlier work ended.
struct Wave: Sendable {
    /// Whether nothing starts until all of it is added. Only then is the moment of a cancellation known.
    let held: Bool
    /// After how many steps a queue that can cancels its tasks.
    let sweep: Int?
    let steps: [Step]

    init(_ random: inout Random, number: inout Int) {
        held = random.chance(70)
        let count = random.chance(5) ? 60 : random.number(0...12)
        var steps: [Step] = []
        for _ in 0..<count {
            steps.append(Step(&random, number: &number, held: held, depth: 0))
        }
        self.steps = steps
        sweep = held && random.chance(50) ? random.number(0...count) : nil
    }

    var count: Int { steps.map(\.count).reduce(0, +) }

    var text: String {
        "\(held ? "held" : "free"), sweep \(sweep.map(String.init) ?? "none"):" + steps.map { "\n  " + $0.text }.joined()
    }
}
