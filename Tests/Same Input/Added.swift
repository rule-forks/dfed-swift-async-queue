/// A task of any failure type.
struct Added: Sendable {
    let number: Int
    let cancel: @Sendable () -> Void
    let isCancelled: @Sendable () -> Bool
    let result: @Sendable () async -> String

    init<Failure: Error>(_ number: Int, _ task: Task<String, Failure>) {
        self.number = number
        cancel = { task.cancel() }
        isCancelled = { task.isCancelled }
        result = {
            switch await task.result {
            case .success(let value): value
            case .failure(let error): "refused: \(error)"
            }
        }
    }
}
