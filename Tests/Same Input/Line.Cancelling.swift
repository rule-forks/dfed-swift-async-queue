import AsyncQueue

extension Line {
    init(cancelling queue: FIFOQueue) {
        let store = Store()
        let line = CancellableQueue(underlyingQueue: queue)
        ordered = true
        isDone = { queue.isIdle }
        cancel = { line.cancelTasks() }
        hold = { work in
            let gate = Gate()
            let holder = Task(on: queue) { await gate.wait() }
            work()
            gate.open()
            await holder.value
        }
        put = { work in
            let step = work.step
            switch step.place {
            case .free:
                if step.throwing {
                    let task = Task(name: step.name, priority: step.priority, on: line) {
                        work.start()
                        return try await work.endOrRefuse()
                    }
                    return Added(step.number, task)
                } else {
                    let task = Task(name: step.name, priority: step.priority, on: line) {
                        work.start()
                        return await work.end()
                    }
                    return Added(step.number, task)
                }
            case .main:
                if step.throwing {
                    let task = Task(name: step.name, priority: step.priority, on: line) { @MainActor in
                        work.start()
                        return try await work.endOrRefuse()
                    }
                    return Added(step.number, task)
                } else {
                    let task = Task(name: step.name, priority: step.priority, on: line) { @MainActor in
                        work.start()
                        return await work.end()
                    }
                    return Added(step.number, task)
                }
            case .actor:
                if step.throwing {
                    let task = Task(name: step.name, priority: step.priority, on: line, isolatedTo: store) { store in
                        store.preconditionIsolated()
                        work.start()
                        return try await work.endOrRefuse()
                    }
                    return Added(step.number, task)
                } else {
                    let task = Task(name: step.name, priority: step.priority, on: line, isolatedTo: store) { store in
                        store.preconditionIsolated()
                        work.start()
                        return await work.end()
                    }
                    return Added(step.number, task)
                }
            }
        }
    }

    init(cancelling queue: ActorQueue<Store>, of store: Store) {
        let line = CancellableQueue(underlyingQueue: queue)
        queue.adoptExecutionContext(of: store)
        ordered = false
        isDone = { queue.hasStartedAllWork }
        cancel = { line.cancelTasks() }
        hold = { await store.hold($0) }
        put = { work in
            let step = work.step
            if step.throwing {
                let task = Task(name: step.name, priority: step.priority, on: line) { store in
                    store.preconditionIsolated()
                    work.start()
                    return try await work.endOrRefuse()
                }
                return Added(step.number, task)
            } else {
                let task = Task(name: step.name, priority: step.priority, on: line) { store in
                    store.preconditionIsolated()
                    work.start()
                    return await work.end()
                }
                return Added(step.number, task)
            }
        }
    }

    init(cancelling queue: ActorQueue<MainActor>) {
        let line = CancellableQueue(underlyingQueue: queue)
        ordered = false
        isDone = { queue.hasStartedAllWork }
        cancel = { line.cancelTasks() }
        hold = { work in await MainActor.run { work() } }
        put = { work in
            let step = work.step
            if step.throwing {
                let task = Task(name: step.name, priority: step.priority, on: line) { @MainActor in
                    work.start()
                    return try await work.endOrRefuse()
                }
                return Added(step.number, task)
            } else {
                let task = Task(name: step.name, priority: step.priority, on: line) { @MainActor in
                    work.start()
                    return await work.end()
                }
                return Added(step.number, task)
            }
        }
    }
}
