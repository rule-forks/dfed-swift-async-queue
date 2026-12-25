struct Step: Sendable {
    enum Place: String, CaseIterable, Sendable {
        case free
        case main
        case actor
    }

    static let priorities: [TaskPriority] = [
        .background, .utility, .medium, .high, TaskPriority(rawValue: 33), TaskPriority(rawValue: 0),
    ]

    let number: Int
    let place: Place
    let priority: TaskPriority?
    let name: String?
    let yields: Int
    let refuses: Bool
    let throwing: Bool
    let cancelled: Bool
    /// Whether it ends only once every step of its wave started, where a queue lets work start before earlier work ends.
    let meets: Bool
    /// The steps it adds to the same queue once it started.
    let inner: [Step]

    init(_ random: inout Random, number: inout Int, held: Bool, depth: Int) {
        self.number = number
        number += 1
        place = random.pick(Place.allCases)
        priority = random.chance(30) ? nil : random.pick(Self.priorities)
        name = random.chance(30) ? "step \(self.number)" : nil
        yields = random.chance(50) ? 0 : random.number(1...4)
        refuses = random.chance(15)
        throwing = refuses || random.chance(30)
        cancelled = held && random.chance(15)
        meets = random.chance(20)
        var inner: [Step] = []
        if held, depth < 2, random.chance(15) {
            for _ in 0..<random.number(1...3) {
                inner.append(Step(&random, number: &number, held: held, depth: depth + 1))
            }
        }
        self.inner = inner
    }

    var count: Int { 1 + inner.map(\.count).reduce(0, +) }

    var text: String {
        var words = ["\(number)", place.rawValue, "priority \(priority.map { "\($0.rawValue)" } ?? "none")"]
        if let name { words.append("named \(name)") }
        if yields > 0 { words.append("yields \(yields)") }
        if throwing { words.append(refuses ? "refuses" : "may throw") }
        if cancelled { words.append("cancelled") }
        if meets { words.append("meets the rest") }
        if !inner.isEmpty { words.append("adds (\(inner.map(\.text).joined(separator: "; ")))") }
        return words.joined(separator: " ")
    }
}
