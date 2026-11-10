//
//  MockHydraProtocolChecking.swift
//  WindscribeTests
//
//  Copyright © 2026 Windscribe. All rights reserved.
//

import Foundation
@testable import Windscribe

/// Answers as if the location is unfronted unless a test sets `refusal`, `decision` or `entry`.
final class MockHydraProtocolChecking: HydraProtocolChecking {
    var refusal: VPNConfigurationErrors?
    var decision: HydraConnectDecision = .unfronted
    var entry: String?

    private(set) var refusalRequests: [String] = []
    private(set) var decisionRequests: [String] = []

    func hydraRefusal(forProtocol proto: String) -> VPNConfigurationErrors? {
        refusalRequests.append(proto)
        return refusal
    }

    func hydraConnectDecision(locationID: String, proto: String, port: String) -> HydraConnectDecision {
        decisionRequests.append(proto)
        return decision
    }

    func hydraEntry(forLocationID locationID: String) -> String? {
        entry
    }
}
