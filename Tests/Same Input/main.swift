import AsyncQueue
import Dispatch
import Foundation

// The program waits for each input on a thread of its own, because the main actor's work needs the main thread.
Thread.detachNewThread {
    Same(
        make: Plan.init,
        show: \.text,
        operations: [
            ("run a FIFO queue", { try Run.waves(of: $0, on: .fifo) }),
            ("run an actor's queue", { try Run.waves(of: $0, on: .actor) }),
            ("run a queue of the main actor", { try Run.waves(of: $0, on: .main) }),
            ("run the main actor's own queue", { try Run.waves(of: $0, on: .shared) }),
            ("run a FIFO queue that cancels", { try Run.waves(of: $0, on: .cancellableFIFO) }),
            ("run an actor's queue that cancels", { try Run.waves(of: $0, on: .cancellableActor) }),
            ("run a queue of the main actor that cancels", { try Run.waves(of: $0, on: .cancellableMain) }),
            ("raise what stands ahead", { try Run.raised($0) }),
            ("share the main actor with a FIFO queue", { try Run.shared($0, on: .fifo) }),
            ("share the main actor with its queue", { try Run.shared($0, on: .main) }),
        ]
    ).run()
    exit(0)
}
dispatchMain()
