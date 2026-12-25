import AsyncQueue

extension Line {
    init(_ queue: FIFOQueue) {
        let store = Store()
        ordered = true
        isDone = { queue.isIdle }
        cancel = {}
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
                    let task = Task(name: step.name, priority: step.priority, on: queue) {
                        work.start()
                        return try await work.endOrRefuse()
                    }
                    return Added(step.number, task)
                } else {
                    let task = Task(name: step.name, priority: step.priority, on: queue) {
                        work.start()
                        return await work.end()
                    }
                    return Added(step.number, task)
                }
            case .main:
                if step.throwing {
                    let task = Task(name: step.name, priority: step.priority, on: queue) { @MainActor in
                        work.start()
                        return try await work.endOrRefuse()
                    }
                    return Added(step.number, task)
                } else {
                    let task = Task(name: step.name, priority: step.priority, on: queue) { @MainActor in
                        work.start()
                        return await work.end()
                    }
                    return Added(step.number, task)
                }
            case .actor:
                if step.throwing {
                    let task = Task(name: step.name, priority: step.priority, on: queue, isolatedTo: store) { store in
                        store.preconditionIsolated()
                        work.start()
                        return try await work.endOrRefuse()
                    }
                    return Added(step.number, task)
                } else {
                    let task = Task(name: step.name, priority: step.priority, on: queue, isolatedTo: store) { store in
                        store.preconditionIsolated()
                        work.start()
                        return await work.end()
                    }
                    return Added(step.number, task)
                }
            }
        }
    }

    init(_ queue: ActorQueue<Store>, of store: Store) {
        queue.adoptExecutionContext(of: store)
        ordered = false
        isDone = { queue.hasStartedAllWork }
        cancel = {}
        hold = { await store.hold($0) }
        put = { work in
            let step = work.step
            if step.throwing {
                let task = Task(name: step.name, priority: step.priority, on: queue) { store in
                    store.preconditionIsolated()
                    work.start()
                    return try await work.endOrRefuse()
                }
                return Added(step.number, task)
            } else {
                let task = Task(name: step.name, priority: step.priority, on: queue) { store in
                    store.preconditionIsolated()
                    work.start()
                    return await work.end()
                }
                return Added(step.number, task)
            }
        }
    }

    init(_ queue: ActorQueue<MainActor>) {
        ordered = false
        isDone = { queue.hasStartedAllWork }
        cancel = {}
        hold = { work in await MainActor.run { work() } }
        put = { work in
            let step = work.step
            if step.throwing {
                let task = Task(name: step.name, priority: step.priority, on: queue) { @MainActor in
                    work.start()
                    return try await work.endOrRefuse()
                }
                return Added(step.number, task)
            } else {
                let task = Task(name: step.name, priority: step.priority, on: queue) { @MainActor in
                    work.start()
                    return await work.end()
                }
                return Added(step.number, task)
            }
        }
    }
}
