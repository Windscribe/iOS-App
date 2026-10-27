//
//  MockWSNetBridgeAPI.swift
//  WindscribeTests
//
//  Created by Andre Fonseca on 19/02/2026.
//  Copyright © 2026 Windscribe. All rights reserved.
//

import Foundation
@testable import Windscribe

class MockWSNetBridgeAPI: WSNetBridgeAPIType {

    // Mock Configuration
    var mockCurrentNodeId: Int32 = 0
    var mockResult: (Int32, String) = (0, "")
    var mockHasSessionToken: Bool = false
    var mockIgnoreSslErrors: Bool = false
    var mockConnectedState: Bool = false
    var mockApiAvailableCallback: ((Bool) -> Void)?

    // Tracking
    var setCurrentNodeIdCalled = false
    var setIgnoreSslErrorsCalled = false
    var setConnectedStateCalled = false
    var setApiAvailableCallbackCalled: Bool = false
    var rotateIPCalled = false
    var pinIpCalled = false
    var hasSessionTokenCalled = false

    var lastCurrentNodeId: Int32?
    var lastIgnoreSslErrors: Bool?
    var lastConnectedState: Bool?

    var setCurrentNodeIdCallCount = 0
    var setIgnoreSslErrorsCallCount = 0
    var setConnectedStateCallCount = 0

    // WSNetBridgeAPI Implementation

    func setCurrentNodeId(_ nodeId: Int32) {
        setCurrentNodeIdCalled = true
        setCurrentNodeIdCallCount += 1
        lastCurrentNodeId = nodeId
        mockCurrentNodeId = nodeId
    }

    func setIgnoreSslErrors(_ ignore: Bool) {
        setIgnoreSslErrorsCalled = true
        setIgnoreSslErrorsCallCount += 1
        lastIgnoreSslErrors = ignore
        mockIgnoreSslErrors = ignore
    }

    func setConnectedState(_ connected: Bool) {
        setConnectedStateCalled = true
        setConnectedStateCallCount += 1
        lastConnectedState = connected
        mockConnectedState = connected
    }

    func setApiAvailableCallback(_ callback: @escaping (Bool) -> Void) {
        setApiAvailableCallbackCalled = true
        mockApiAvailableCallback = callback
    }

    func hasSessionToken() -> Bool {
        hasSessionTokenCalled = true
        return mockHasSessionToken
    }

    func rotateIp() async throws -> (Int32, String) {
        rotateIPCalled = true
        return mockResult
    }

    func pinIp(ip: String) async throws -> (Int32, String) {
        pinIpCalled = true
        return mockResult
    }

    // MARK: Helper Methods

    func simulateApiAvailable(_ ready: Bool) {
        mockApiAvailableCallback?(ready)
    }

    func reset() {
        mockCurrentNodeId = 0
        mockResult = (0, "")
        mockHasSessionToken = false
        mockIgnoreSslErrors = false
        mockConnectedState = false
        mockApiAvailableCallback = nil
        setCurrentNodeIdCalled = false
        setIgnoreSslErrorsCalled = false
        setConnectedStateCalled = false
        setApiAvailableCallbackCalled = false
        rotateIPCalled = false
        pinIpCalled = false
        hasSessionTokenCalled = false
        lastCurrentNodeId = nil
        lastIgnoreSslErrors = nil
        lastConnectedState = nil
        setCurrentNodeIdCallCount = 0
        setIgnoreSslErrorsCallCount = 0
        setConnectedStateCallCount = 0
    }
}
