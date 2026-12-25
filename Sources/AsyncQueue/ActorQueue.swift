// MIT License
//
// Copyright (c) 2022 Dan Federman
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

internal import Async_Order
internal import Synchronization

public final class ActorQueue<ActorType: Actor>: Sendable {

    public init(priority: TaskPriority? = nil) {
        minimumPriority = MinimumPriority(priority)
    }

    let order = Async.Order()

    let unstarted = Unstarted()

    let minimumPriority: MinimumPriority

    // SAFETY: a task is enqueued from synchronous code, so no actor can hold this; a weak reference is no atomic.
    private let context = Mutex(Context())
}

final class Unstarted: Sendable {

    private let count = Atomic<Int>(0)
}

extension Task {
    @discardableResult
    public init<ActorType: Actor>(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on actorQueue: ActorQueue<ActorType>,
        operation: @Sendable @escaping (isolated ActorType) async -> Success,
    ) where Failure == Never {
        let unstarted = actorQueue.unstarted
        unstarted.enqueued()
        self = actorQueue.order.add(
            name: name,
            priority: actorQueue.minimumPriority.priority(forTaskEnqueuedWith: priority),
            on: actorQueue.executionContext,
        ) { actor in
            unstarted.started()
            return await operation(actor)
        }
    }

    @discardableResult
    public init<ActorType: Actor>(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on actorQueue: ActorQueue<ActorType>,
        operation: @escaping @Sendable (isolated ActorType) async throws -> Success,
    ) where Failure == any Swift::Error {
        let unstarted = actorQueue.unstarted
        unstarted.enqueued()
        self = actorQueue.order.add(
            name: name,
            priority: actorQueue.minimumPriority.priority(forTaskEnqueuedWith: priority),
            on: actorQueue.executionContext,
        ) { actor in
            unstarted.started()
            return try await operation(actor)
        }
    }

    @discardableResult
    public init(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on actorQueue: ActorQueue<MainActor>,
        operation: @MainActor @escaping () async -> Success,
    ) where Failure == Never {
        let unstarted = actorQueue.unstarted
        unstarted.enqueued()
        self = actorQueue.order.add(
            name: name,
            priority: actorQueue.minimumPriority.priority(forTaskEnqueuedWith: priority),
            on: actorQueue.executionContext,
        ) {
            unstarted.started()
            return await operation()
        }
    }

    @discardableResult
    public init(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on actorQueue: ActorQueue<MainActor>,
        operation: @escaping @MainActor () async throws -> Success,
    ) where Failure == any Swift::Error {
        let unstarted = actorQueue.unstarted
        unstarted.enqueued()
        self = actorQueue.order.add(
            name: name,
            priority: actorQueue.minimumPriority.priority(forTaskEnqueuedWith: priority),
            on: actorQueue.executionContext,
        ) {
            unstarted.started()
            return try await operation()
        }
    }
}

extension MainActor {
    public static var queue: ActorQueue<MainActor> {
        mainActorQueue
    }
}

private let mainActorQueue = {
    let queue = ActorQueue<MainActor>()
    queue.adoptExecutionContext(of: MainActor.shared)
    return queue
}()

extension ActorQueue {

    public func adoptExecutionContext(of actor: ActorType) {
        context.withLock { context in
            assert(context.actor == nil)
            context.actor = actor
        }
    }

    public var hasStartedAllWork: Bool {
        unstarted.isEmpty
    }

    fileprivate var executionContext: ActorType {
        guard let actor = context.withLock({ $0.actor }) else {
            preconditionFailure("The queue's actor has not been adopted, or is gone")
        }
        return actor
    }

    private struct Context {
        weak var actor: ActorType?
    }
}

extension Unstarted {
    var isEmpty: Bool {
        count.load(ordering: .sequentiallyConsistent) == 0
    }

    func enqueued() {
        count.add(1, ordering: .sequentiallyConsistent)
    }

    func started() {
        count.subtract(1, ordering: .sequentiallyConsistent)
    }
}
