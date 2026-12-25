struct UncheckedSendable<Value>: @unchecked Sendable {
    init(_ value: consuming Value) {
        self.value = value
    }

    let value: Value
}
