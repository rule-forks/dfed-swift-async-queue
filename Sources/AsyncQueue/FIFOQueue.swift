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

public final class FIFOQueue: Sendable {

    public init(priority: TaskPriority? = nil) {
        minimumPriority = MinimumPriority(priority)
    }

    let order = Async.Order()

    let minimumPriority: MinimumPriority
}

extension Task {
    @discardableResult
    public init(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on fifoQueue: FIFOQueue,
        @_inheritActorContext @_implicitSelfCapture operation: sending @escaping @isolated(any) () async -> Success,
    ) where Failure == Never {
        let operation = UncheckedSendable(operation)
        let taskPriority = fifoQueue.minimumPriority.priority(forTaskEnqueuedWith: priority)
        if isolation(of: operation.value) === MainActor.shared {
            self = fifoQueue.order.add(name: name, priority: taskPriority, holding: MainActor.shared) {
                await operation.value()
            }
        } else {
            self = fifoQueue.order.add(name: name, priority: taskPriority) {
                await operation.value()
            }
        }
    }

    @discardableResult
    public init(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on fifoQueue: FIFOQueue,
        @_inheritActorContext @_implicitSelfCapture operation: sending @escaping @isolated(any) () async throws -> Success,
    ) where Failure == any Swift::Error {
        let operation = UncheckedSendable(operation)
        let taskPriority = fifoQueue.minimumPriority.priority(forTaskEnqueuedWith: priority)
        if isolation(of: operation.value) === MainActor.shared {
            self = fifoQueue.order.add(name: name, priority: taskPriority, holding: MainActor.shared) {
                try await operation.value()
            }
        } else {
            self = fifoQueue.order.add(name: name, priority: taskPriority) {
                try await operation.value()
            }
        }
    }

    @discardableResult
    public init<ActorType: Actor>(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on fifoQueue: FIFOQueue,
        isolatedTo isolatedActor: ActorType,
        operation: @Sendable @escaping (isolated ActorType) async -> Success,
    ) where Failure == Never {
        self = fifoQueue.order.add(name: name, priority: fifoQueue.minimumPriority.priority(forTaskEnqueuedWith: priority)) {
            await operation(isolatedActor)
        }
    }

    @discardableResult
    public init<ActorType: Actor>(
        name: String? = nil,
        priority: TaskPriority? = nil,
        on fifoQueue: FIFOQueue,
        isolatedTo isolatedActor: ActorType,
        operation: @Sendable @escaping (isolated ActorType) async throws -> Success,
    ) where Failure == any Swift::Error {
        self = fifoQueue.order.add(name: name, priority: fifoQueue.minimumPriority.priority(forTaskEnqueuedWith: priority)) {
            try await operation(isolatedActor)
        }
    }
}

func isolation(of operation: @isolated(any) () async throws -> some Any) -> (any Actor)? {
    operation.isolation
}

extension FIFOQueue {

    public var isIdle: Bool {
        order.isIdle
    }
}
