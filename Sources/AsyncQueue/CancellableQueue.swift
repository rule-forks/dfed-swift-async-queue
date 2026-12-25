// MIT License
//
// Copyright (c) 2025 Dan Federman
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

internal import Synchronization

public final class CancellableQueue<UnderlyingQueue: Sendable>: Sendable {

    public init(underlyingQueue: UnderlyingQueue) {
        self.underlyingQueue = underlyingQueue
    }

    fileprivate let underlyingQueue: UnderlyingQueue

    private let identifiers = Atomic<Int>(0)

    // SAFETY: tasks are enqueued and cancelled from synchronous code, and the whole table changes together.
    fileprivate let taskIdentifierToState = Mutex<[Int: TaskState]>([:])
}

extension Task {
    @discardableResult
    public init<ActorType: Actor>(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on actorQueue: CancellableQueue<ActorQueue<ActorType>>,
        operation: @Sendable @escaping (isolated ActorType) async -> Success,
    ) where Failure == Never {
        self = actorQueue.trackTask(performing: operation) { identifier, operation in
            Task(
                name: name,
                priority: priority,
                on: actorQueue.underlyingQueue,
                operation: {
                    defer {
                        actorQueue.taskDidFinish(withIdentifier: identifier)
                    }
                    return await operation($0)
                }
            )
        }
    }

    @discardableResult
    public init<ActorType: Actor>(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on actorQueue: CancellableQueue<ActorQueue<ActorType>>,
        operation: @escaping @Sendable (isolated ActorType) async throws -> Success,
    ) where Failure == any Swift::Error {
        self = actorQueue.trackTask(performing: operation) { identifier, operation in
            Task(
                name: name,
                priority: priority,
                on: actorQueue.underlyingQueue,
                operation: {
                    defer {
                        actorQueue.taskDidFinish(withIdentifier: identifier)
                    }
                    return try await operation($0)
                }
            )
        }
    }

    @discardableResult
    public init(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on actorQueue: CancellableQueue<ActorQueue<MainActor>>,
        operation: @MainActor @escaping () async -> Success,
    ) where Failure == Never {
        self = actorQueue.trackTask(performing: operation) { identifier, operation in
            Task(
                name: name,
                priority: priority,
                on: actorQueue.underlyingQueue,
                operation: {
                    defer {
                        actorQueue.taskDidFinish(withIdentifier: identifier)
                    }
                    return await operation()
                }
            )
        }
    }

    @discardableResult
    public init(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on actorQueue: CancellableQueue<ActorQueue<MainActor>>,
        operation: @escaping @MainActor () async throws -> Success,
    ) where Failure == any Swift::Error {
        self = actorQueue.trackTask(performing: operation) { identifier, operation in
            Task(
                name: name,
                priority: priority,
                on: actorQueue.underlyingQueue,
                operation: {
                    defer {
                        actorQueue.taskDidFinish(withIdentifier: identifier)
                    }
                    return try await operation()
                }
            )
        }
    }

    @discardableResult
    public init(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on fifoQueue: CancellableQueue<FIFOQueue>,
        @_inheritActorContext @_implicitSelfCapture operation: sending @escaping @isolated(any) () async -> Success,
    ) where Failure == Never {
        self = fifoQueue.trackTask(performing: operation) { identifier, operation in
            if isolation(of: operation) === MainActor.shared {
                Task(
                    name: name,
                    priority: priority,
                    on: fifoQueue.underlyingQueue,
                    operation: { @MainActor in
                        defer {
                            fifoQueue.taskDidFinish(withIdentifier: identifier)
                        }
                        return await operation()
                    }
                )
            } else {
                Task(
                    name: name,
                    priority: priority,
                    on: fifoQueue.underlyingQueue,
                    operation: {
                        defer {
                            fifoQueue.taskDidFinish(withIdentifier: identifier)
                        }
                        return await operation()
                    }
                )
            }
        }
    }

    @discardableResult
    public init(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on fifoQueue: CancellableQueue<FIFOQueue>,
        @_inheritActorContext @_implicitSelfCapture operation: sending @escaping @isolated(any) () async throws -> Success,
    ) where Failure == any Swift::Error {
        self = fifoQueue.trackTask(performing: operation) { identifier, operation in
            if isolation(of: operation) === MainActor.shared {
                Task(
                    name: name,
                    priority: priority,
                    on: fifoQueue.underlyingQueue,
                    operation: { @MainActor in
                        defer {
                            fifoQueue.taskDidFinish(withIdentifier: identifier)
                        }
                        return try await operation()
                    }
                )
            } else {
                Task(
                    name: name,
                    priority: priority,
                    on: fifoQueue.underlyingQueue,
                    operation: {
                        defer {
                            fifoQueue.taskDidFinish(withIdentifier: identifier)
                        }
                        return try await operation()
                    }
                )
            }
        }
    }

    @discardableResult
    public init<ActorType: Actor>(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on fifoQueue: CancellableQueue<FIFOQueue>,
        isolatedTo isolatedActor: ActorType,
        operation: @Sendable @escaping (isolated ActorType) async -> Success,
    ) where Failure == Never {
        self = fifoQueue.trackTask(performing: operation) { identifier, operation in
            Task(
                name: name,
                priority: priority,
                on: fifoQueue.underlyingQueue,
                isolatedTo: isolatedActor,
                operation: {
                    defer {
                        fifoQueue.taskDidFinish(withIdentifier: identifier)
                    }
                    return await operation($0)
                }
            )
        }
    }

    @discardableResult
    public init<ActorType: Actor>(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on fifoQueue: CancellableQueue<FIFOQueue>,
        isolatedTo isolatedActor: ActorType,
        operation: @Sendable @escaping (isolated ActorType) async throws -> Success,
    ) where Failure == any Swift::Error {
        self = fifoQueue.trackTask(performing: operation) { identifier, operation in
            Task(
                name: name,
                priority: priority,
                on: fifoQueue.underlyingQueue,
                isolatedTo: isolatedActor,
                operation: {
                    defer {
                        fifoQueue.taskDidFinish(withIdentifier: identifier)
                    }
                    return try await operation($0)
                }
            )
        }
    }
}

extension CancellableQueue {

    public func cancelTasks() {
        let cancellations = taskIdentifierToState.withLock { taskIdentifierToState in
            var cancellations = [@Sendable () -> Void]()
            taskIdentifierToState = taskIdentifierToState.compactMapValues { state in
                switch state {
                case .registered(let cancel):
                    cancellations.append(cancel)
                    return nil

                case .reserved, .cancellationRequested:
                    return .cancellationRequested
                }
            }
            return cancellations
        }
        for cancel in cancellations {
            cancel()
        }
    }

    func reserveTaskIdentifier() -> Int {
        let identifier = identifiers.add(1, ordering: .relaxed).newValue
        taskIdentifierToState.withLock {
            $0[identifier] = .reserved
        }
        return identifier
    }

    func registerCancellation(forTaskWithIdentifier identifier: Int, _ cancel: @escaping @Sendable () -> Void) {
        let isCancellationRequested = taskIdentifierToState.withLock { taskIdentifierToState in
            switch taskIdentifierToState[identifier] {
            case .reserved:
                taskIdentifierToState[identifier] = .registered(cancel)
                return false

            case .cancellationRequested:
                taskIdentifierToState[identifier] = nil
                return true

            case .registered, nil:
                return false
            }
        }
        if isCancellationRequested {
            cancel()
        }
    }

    func taskDidFinish(withIdentifier identifier: Int) {
        taskIdentifierToState.withLock {
            $0[identifier] = nil
        }
    }

    @inline(__always)
    func trackTask<Operation, Success, Failure>(
        performing operation: sending Operation,
        createdBy createTask: (_ identifier: Int, _ operation: sending Operation) -> Task<Success, Failure>,
    ) -> Task<Success, Failure> {
        let identifier = reserveTaskIdentifier()
        let task = createTask(identifier, operation)
        registerCancellation(forTaskWithIdentifier: identifier, task.cancel)
        return task
    }

    fileprivate enum TaskState: Sendable {
        case reserved
        case cancellationRequested
        case registered(@Sendable () -> Void)
    }
}
