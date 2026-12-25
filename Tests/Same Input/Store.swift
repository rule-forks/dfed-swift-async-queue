actor Store {
    func hold(_ work: @Sendable () -> Void) { work() }
}
