//
//  WSNetTunnelTestRunnerTests.swift
//  WindscribeTests
//
//  Created by Dev Scribe on 2026-09-30.
//  Copyright © 2026 Windscribe. All rights reserved.
//

import Foundation
import Testing
@testable import Windscribe

@Suite(.timeLimit(.minutes(1)))
struct WSNetTunnelTestRunnerTests {
    // MARK: - Callback Results

    @Test(arguments: [false, true])
    func passesBridgeFlagAndReturnsIPv4(isBridgeAllowed: Bool) async throws {
        let transport = TunnelTestTransport()
        let runner = WSNetTunnelTestRunner { allowed, callback in
            let cancel = transport.start(allowed, callback: callback)
            callback(true, "203.0.113.7", "2001:db8::7")
            return cancel
        }
        let address = try await runner.run(isBridgeAllowed: isBridgeAllowed)
        #expect(address == "203.0.113.7")
        #expect(transport.flags == [isBridgeAllowed])
        #expect(transport.cancellations == 1)
    }

    @Test(arguments: ["", "not-an-address", "999.2.3.4"])
    func acceptsIPv6Only(ipv4: String) async throws {
        let runner = WSNetTunnelTestRunner { _, callback in
            callback(true, ipv4, "2001:db8::7")
            return {}
        }
        let address = try await runner.run(isBridgeAllowed: false)
        #expect(address == "2001:db8::7")
    }

    @Test
    func failureRejectsEvenValidAddresses() async {
        let runner = WSNetTunnelTestRunner { _, callback in
            callback(false, "203.0.113.7", "2001:db8::7")
            return {}
        }
        await #expect(throws: WSNetTunnelTestRunner.Failure.unsuccessful) {
            try await runner.run(isBridgeAllowed: true)
        }
    }

    @Test(arguments: ["", "hello", "203.0.113.999", "203.0.113.7\u{0}garbage", " 203.0.113.7"])
    func successRequiresValidAddress(invalid: String) async {
        let runner = WSNetTunnelTestRunner { _, callback in
            callback(true, invalid, invalid)
            return {}
        }
        await #expect(throws: WSNetTunnelTestRunner.Failure.invalidAddress) {
            try await runner.run(isBridgeAllowed: true)
        }
    }

    @Test
    func firstSynchronousCallbackWins() async throws {
        let runner = WSNetTunnelTestRunner { _, callback in
            callback(true, "203.0.113.7", "")
            callback(false, "", "")
            callback(true, "203.0.113.8", "")
            return {}
        }
        let address = try await runner.run(isBridgeAllowed: true)
        #expect(address == "203.0.113.7")
    }

    @Test
    func asynchronousCallbackReturnsAddressAndIgnoresLaterResults() async throws {
        let transport = TunnelTestTransport()
        let runner = WSNetTunnelTestRunner(start: { transport.start($0, callback: $1) })
        let task = Task { try await runner.run(isBridgeAllowed: true) }
        await transport.waitUntilStarted()
        transport.respond(success: true)
        let address = try await task.value
        #expect(address == "203.0.113.7")
        #expect(transport.cancellations == 1)
        transport.respond(success: false)
        transport.respond(success: true)
        #expect(transport.cancellations == 1)
    }

    @Test
    func firstSynchronousFailureWins() async {
        let runner = WSNetTunnelTestRunner { _, callback in
            callback(false, "", "")
            callback(true, "203.0.113.7", "")
            return {}
        }
        await #expect(throws: WSNetTunnelTestRunner.Failure.unsuccessful) {
            try await runner.run(isBridgeAllowed: true)
        }
    }

    // MARK: - Cancellation and Timeout

    @Test
    func cancellationCancelsNativeHandleAndIgnoresLateCallbacks() async {
        let transport = TunnelTestTransport()
        let runner = WSNetTunnelTestRunner(start: { transport.start($0, callback: $1) })
        let task = Task { try await runner.run(isBridgeAllowed: true) }
        await transport.waitUntilStarted()
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(transport.cancellations == 1)
        transport.respond(success: true)
        transport.respond(success: false)
        #expect(transport.cancellations == 1)
    }

    @Test
    func cancellationBeforeRunDoesNotStartNativeTest() async {
        let transport = TunnelTestTransport()
        let runner = WSNetTunnelTestRunner(start: { transport.start($0, callback: $1) })
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await runner.run(isBridgeAllowed: true)
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(transport.flags.isEmpty)
        #expect(transport.cancellations == 0)
    }

    @Test(arguments: [false, true])
    func cancellationBeforeStartReturnsStillCancelsHandle(synchronousCallback: Bool) async {
        let transport = TunnelTestTransport()
        let runner = WSNetTunnelTestRunner { allowed, callback in
            withUnsafeCurrentTask { $0?.cancel() }
            if synchronousCallback {
                callback(true, "203.0.113.7", "")
            }
            return transport.start(allowed, callback: callback)
        }
        let task = Task { try await runner.run(isBridgeAllowed: false) }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(transport.cancellations == 1)
    }

    @Test
    func timeoutCancelsNativeHandleAndIgnoresLateCallbacks() async {
        let transport = TunnelTestTransport()
        let runner = WSNetTunnelTestRunner(timeoutNanoseconds: 20_000_000, start: { transport.start($0, callback: $1) })
        await #expect(throws: WSNetTunnelTestRunner.Failure.timedOut) {
            try await runner.run(isBridgeAllowed: true)
        }
        #expect(transport.cancellations == 1)
        transport.respond(success: true)
        transport.respond(success: false)
        #expect(transport.cancellations == 1)
    }

    @Test
    func concurrentCallbackAndCancellationCompleteOnce() async throws {
        for _ in 0..<100 {
            let transport = TunnelTestTransport()
            let runner = WSNetTunnelTestRunner(start: { transport.start($0, callback: $1) })
            let task = Task { try await runner.run(isBridgeAllowed: true) }
            await transport.waitUntilStarted()
            await withTaskGroup(of: Void.self) { group in
                group.addTask { transport.respond(success: true) }
                group.addTask { transport.respond(success: true) }
                group.addTask { task.cancel() }
            }
            do {
                let address = try await task.value
                #expect(address == "203.0.113.7")
            } catch is CancellationError {
                // Either winner is valid; cancellation must still release the handle.
            }
            #expect(transport.cancellations == 1)
        }
    }
}

// Only the synchronous callback transport is locked; the real adapter is exercised unchanged.
private final class TunnelTestTransport: @unchecked Sendable {
    // MARK: - Properties

    private let lock = NSLock()
    private let started = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingOldest(1))

    var flags: [Bool] { lock.withLock { recordedFlags } }
    var cancellations: Int { lock.withLock { cancellationCount } }

    private var callback: WSNetTunnelTestRunner.Callback?
    private var recordedFlags: [Bool] = []
    private var cancellationCount = 0

    // MARK: - Callback Transport

    func start(_ isBridgeAllowed: Bool, callback: @escaping WSNetTunnelTestRunner.Callback) -> () -> Void {
        lock.withLock {
            recordedFlags.append(isBridgeAllowed)
            self.callback = callback
        }
        started.continuation.yield(())
        started.continuation.finish()
        return { self.lock.withLock { self.cancellationCount += 1 } }
    }

    func waitUntilStarted() async {
        for await _ in started.stream { return }
    }

    func respond(success: Bool) {
        let callback = lock.withLock { self.callback }
        callback?(success, "203.0.113.7", "")
    }
}
