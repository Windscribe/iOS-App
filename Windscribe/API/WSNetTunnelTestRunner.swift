//
//  WSNetTunnelTestRunner.swift
//  Windscribe
//
//  Created by Dev Scribe on 2026-09-30.
//  Copyright © 2026 Windscribe. All rights reserved.
//

import Foundation
#if canImport(Darwin)
import Darwin
#else
import Glibc
#endif

protocol TunnelTesting {
    func run(isBridgeAllowed: Bool) async throws -> String
}

struct WSNetTunnelTestRunner: TunnelTesting, Sendable {
    enum Failure: Error {
        case unsuccessful
        case invalidAddress
        case timedOut
    }

    typealias Callback = @Sendable (Bool, String, String) -> Void
    typealias Start = @Sendable (Bool, @escaping Callback) -> () -> Void

    // MARK: - Properties

    private let start: Start
    private let timeoutNanoseconds: UInt64

    // MARK: - Initializers

    #if !os(Linux)
    init() {
        self.init { isBridgeAllowed, callback in
            let handle = WSNet.instance().tunnelTest().start(isBridgeAllowed, callback: callback)
            return { handle.cancel() }
        }
    }
    #endif

    init(timeoutNanoseconds: UInt64 = 15_000_000_000, start: @escaping Start) {
        self.timeoutNanoseconds = timeoutNanoseconds
        self.start = start
    }

    // MARK: - Tunnel Testing

    func run(isBridgeAllowed: Bool) async throws -> String {
        try Task.checkCancellation()
        let (responses, continuation) = AsyncStream<Result<String, Failure>>.makeStream(bufferingPolicy: .bufferingOldest(1))
        let cancel = start(isBridgeAllowed) { success, ipv4, ipv6 in
            continuation.yield(Self.result(success: success, ipv4: ipv4, ipv6: ipv6))
            continuation.finish()
        }
        defer {
            continuation.finish()
            cancel()
        }
        try Task.checkCancellation()
        let timeout = timeoutNanoseconds
        let address = try await withThrowingTaskGroup(of: String.self) { group in
            group.addTask {
                for await response in responses {
                    try Task.checkCancellation()
                    return try response.get()
                }
                throw CancellationError()
            }
            group.addTask {
                try await Task.sleep(nanoseconds: timeout)
                throw Failure.timedOut
            }
            defer { group.cancelAll() }
            guard let address = try await group.next() else {
                throw CancellationError()
            }
            return address
        }
        try Task.checkCancellation()
        return address
    }

    // MARK: - Address Validation

    private static func result(success: Bool, ipv4: String, ipv6: String) -> Result<String, Failure> {
        guard success else { return .failure(.unsuccessful) }
        var address4 = in_addr()
        if !ipv4.utf8.contains(0), inet_pton(AF_INET, ipv4, &address4) == 1 {
            return .success(ipv4)
        }
        var address6 = in6_addr()
        if !ipv6.utf8.contains(0), inet_pton(AF_INET6, ipv6, &address6) == 1 {
            return .success(ipv6)
        }
        return .failure(.invalidAddress)
    }
}
