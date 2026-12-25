# dfed-swift-async-queue

Building this package gives a work under the AGPL 3.0 (`LICENSE`) or under rule.codes' commercial licence, sold at https://rule.codes.

A fork of `dfed/swift-async-queue`. Not affiliated with `dfed`.

The API of Dan Federman's [swift-async-queue](https://github.com/dfed/swift-async-queue) 2.0.1, over rule.codes' [async](https://github.com/rule-codes/async): queues that run tasks in the order in which you enqueue them, from synchronous code.

The module is still `AsyncQueue`, with `FIFOQueue`, `ActorQueue`, `MainActor.queue`, `CancellableQueue` and the `Task(on:)` initializers. What runs the tasks in order is `Async.Order` of rule.codes. How each queue behaves is described in the original's README.

```swift
// The original package
.package(url: "https://github.com/dfed/swift-async-queue", from: "2.0.0")
.product(name: "AsyncQueue", package: "swift-async-queue")

// This fork
.package(url: "https://github.com/rule-forks/dfed-swift-async-queue", branch: "main")
.product(name: "AsyncQueue", package: "dfed-swift-async-queue")
```

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. Where another dependency still takes the original, the root package also sets a mirror. SwiftPM reads the address with `.git` at its end as another one, so set the line that fits, or both:

```sh
swift package config set-mirror --original https://github.com/dfed/swift-async-queue --mirror https://github.com/rule-forks/dfed-swift-async-queue
swift package config set-mirror --original https://github.com/dfed/swift-async-queue.git --mirror https://github.com/rule-forks/dfed-swift-async-queue
```

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. A dependency that names a version of the original then takes this fork's `main` as well, because the root package names that branch. It builds with Swift 6.4.

No rule.codes package depends on this one.

## What differs from swift-async-queue

- target `AsyncQueueTests`: the original's test files reach into its internal types (`Turns`, `FIFOQueue.turns`), which are not here, so they do not compile as they stand. The target `AsyncQueue Public API Tests` holds the 145 tests of the original that use only its public API, with every expectation unchanged; 60 tests of the internal types are left out.

## License

This package's own code is under AGPL 3.0 only, in `LICENSE`. rule.codes sells a commercial licence for it at https://rule.codes. The names, documentation, tests and the code that comes from the original are Dan Federman's, under the MIT licence in `LICENSE-MIT`. Each file that comes from the original keeps its header.
