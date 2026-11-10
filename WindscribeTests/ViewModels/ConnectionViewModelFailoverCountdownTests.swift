//
//  ConnectionViewModelFailoverCountdownTests.swift
//  WindscribeTests
//
//  Created by Andre Fonseca on 2026-11-02.
//  Copyright © 2026 Windscribe. All rights reserved.
//

import XCTest
import Combine
@testable import Windscribe

final class ConnectionViewModelFailoverCountdownTests: XCTestCase {
    // MARK: - Properties

    private var protocolManager: MockProtocolManagerType!
    private var vpnManager: MockVPNManager!
    private var viewModel: ConnectionViewModel!

    // MARK: - Lifecycle

    override func setUp() {
        super.setUp()
        protocolManager = MockProtocolManagerType()
        vpnManager = MockVPNManager()
        viewModel = makeConnectionViewModel()
    }

    override func tearDown() {
        viewModel = nil
        vpnManager = nil
        protocolManager = nil
        super.tearDown()
    }

    // MARK: - Tests

    func testUserConnectionStopsFailoverCountdown() async {
        viewModel.enableConnection()
        await waitForConnectionAttempt()

        XCTAssertEqual(protocolManager.stopFailoverCountdownCallCount, 1)
    }

    func testFailoverConnectionLeavesCountdownToProtocolManager() async {
        protocolManager.connectionProtocolSubject.send(
            ProtocolConnectionRequest(
                protocolPort: ProtocolPort(protocolName: "IKEv2", portName: "500"),
                connectionType: .failover,
                forceReconnect: false
            )
        )
        await waitForConnectionAttempt()

        XCTAssertEqual(protocolManager.stopFailoverCountdownCallCount, 0)
    }

    // MARK: - Private Methods

    private func waitForConnectionAttempt() async {
        for _ in 0..<50 where vpnManager.connectFromViewModelCallCount == 0 {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(vpnManager.connectFromViewModelCallCount, 1)
    }

    private func makeConnectionViewModel() -> ConnectionViewModel {
        let logger = MockLogger()
        let preferences = MockPreferences()
        let apiManager = MockAPIManager()
        let localDatabase = MockLocalDatabase()
        let connectivity = MockConnectivityManager()
        connectivity.mockInternetAvailable = true

        return ConnectionViewModel(
            logger: logger,
            apiManager: apiManager,
            vpnManager: vpnManager,
            vpnStateRepository: MockVPNStateRepository(),
            locationsManager: MockLocationsManager(),
            protocolManager: protocolManager,
            preferences: preferences,
            connectivity: connectivity,
            wifiManager: MockWifiManager(),
            wifiNetworkRepository: WifiNetworkRepositoryImpl(
                preferences: preferences,
                localDatabase: localDatabase,
                connectivity: connectivity,
                logger: logger
            ),
            credentialsRepository: MockCredentialsRepository(),
            ipRepository: IPRepositoryImpl(
                apiManager: apiManager,
                localDatabase: localDatabase,
                preferences: preferences,
                logger: logger
            ),
            customSoundPlaybackManager: CustomSoundPlaybackManager(
                preferences: preferences,
                soundManager: MockSoundManager()
            ),
            privacyStateManager: PrivacyStateManager(logger: logger),
            sessionManager: MockSessionManager(),
            userSessionRepository: MockUserSessionRepository(),
            locationListRepository: MockLocationListRepository(),
            hydraProtocolChecking: MockHydraProtocolChecking()
        )
    }
}
