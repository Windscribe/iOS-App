//
//  ConnectionViewModelHydraTests.swift
//  WindscribeTests
//
//  Copyright © 2026 Windscribe. All rights reserved.
//

import Combine
import Foundation
import Testing
@testable import Windscribe

/// A hydra-fronted location connects with WireGuard through its entry only, as on Android: the app's protocol is shown
/// as WireGuard, and a failed connect ends at the hydra alert instead of failing over to another protocol.
@MainActor
@Suite("ConnectionViewModel on a hydra-fronted location")
struct ConnectionViewModelHydraTests {
    private static let wireGuard = VPNProtocolType.wireGuard.identifier
    private static let iKEv2 = VPNProtocolType.iKEv2.identifier

    // MARK: - The app's protocol

    @Test("The app's protocol is turned into WireGuard and becomes the current protocol")
    func appProtocolBecomesWireGuard() async {
        let fixture = Fixture(appProtocol: (Self.iKEv2, "500"), decision: .wireGuard(port: "443"))

        fixture.viewModel.enableConnection()
        await fixture.waitForConnect()

        #expect(fixture.vpnManager.lastConnectProto?.protocolName == Self.wireGuard)
        #expect(fixture.vpnManager.lastConnectProto?.portName == "443")
        #expect(fixture.protocolManager.usedProtocolNames == [Self.wireGuard])
        #expect(fixture.hydra.decisionRequests == [Self.iKEv2])
    }

    @Test("An unfronted location, or WireGuard already, connects with the app's protocol")
    func appProtocolUnchanged() async {
        for (appProtocol, decision) in [((Self.iKEv2, "500"), HydraConnectDecision.unfronted),
                                        ((Self.wireGuard, "443"), .wireGuard(port: "443"))] {
            let fixture = Fixture(appProtocol: appProtocol, decision: decision)

            fixture.viewModel.enableConnection()
            await fixture.waitForConnect()

            #expect(fixture.vpnManager.lastConnectProto?.protocolName == appProtocol.0)
            #expect(fixture.protocolManager.usedProtocolNames.isEmpty)
        }
    }

    // MARK: - A failed connect

    @Test("A failed connect ends at the hydra alert, without protocol failover",
          arguments: [VPNConfigurationErrors.noValidServerFound, .connectionTimeout, .configNotFound])
    func failureEndsAtHydraAlert(error: VPNConfigurationErrors) async {
        let fixture = Fixture(entry: "203.0.113.5:8443", error: error)

        fixture.viewModel.enableConnection()
        await fixture.waitForConnect()
        await fixture.waitForAlertOrFailover()

        #expect(fixture.alerts.map(\.title) == [TextsAsset.Connection.hydraUnreachableTitle])
        #expect(fixture.alerts.first?.message == String(format: TextsAsset.Connection.hydraUnreachableMessage, "203.0.113.5:8443"))
        #expect(fixture.protocolManager.onProtocolFailCallCount == 0)
    }

    @Test("An unknown error on a fronted location also ends at the hydra alert")
    func unknownErrorEndsAtHydraAlert() async {
        let fixture = Fixture(entry: "203.0.113.5:8443", error: Errors.unknownError)

        fixture.viewModel.enableConnection()
        await fixture.waitForConnect()
        await fixture.waitForAlertOrFailover()

        #expect(fixture.alerts.map(\.title) == [TextsAsset.Connection.hydraUnreachableTitle])
        #expect(fixture.protocolManager.onProtocolFailCallCount == 0)
    }

    @Test("An unfronted location still fails over")
    func unfrontedFailureFailsOver() async {
        let fixture = Fixture(entry: nil, error: VPNConfigurationErrors.connectionTimeout)

        fixture.viewModel.enableConnection()
        await fixture.waitForConnect()
        await fixture.waitForAlertOrFailover()

        #expect(fixture.alerts.isEmpty)
        #expect(fixture.protocolManager.onProtocolFailCallCount == 1)
    }

    // MARK: - Fixture

    @MainActor
    private final class Fixture {
        let protocolManager = MockProtocolManagerType()
        let vpnManager = MockVPNManager()
        let hydra = MockHydraProtocolChecking()
        let viewModel: ConnectionViewModel
        private(set) var alerts: [(title: String, message: String)] = []
        private var subscription: AnyCancellable?

        init(appProtocol: ProtocolPort = (VPNProtocolType.wireGuard.identifier, "443"),
             decision: HydraConnectDecision = .unfronted,
             entry: String? = nil,
             error: Error? = nil) {
            protocolManager.mockCurrentProtocol = appProtocol
            hydra.decision = decision
            hydra.entry = entry
            vpnManager.mockConnectionError = error

            let logger = MockLogger()
            let preferences = MockPreferences()
            let apiManager = MockAPIManager()
            let localDatabase = MockLocalDatabase()
            let connectivity = MockConnectivityManager()
            connectivity.mockInternetAvailable = true
            viewModel = ConnectionViewModel(
                logger: logger,
                apiManager: apiManager,
                vpnManager: vpnManager,
                vpnStateRepository: MockVPNStateRepository(),
                locationsManager: MockLocationsManager(),
                protocolManager: protocolManager,
                preferences: preferences,
                connectivity: connectivity,
                wifiManager: MockWifiManager(),
                wifiNetworkRepository: WifiNetworkRepositoryImpl(preferences: preferences,
                                                                 localDatabase: localDatabase,
                                                                 connectivity: connectivity,
                                                                 logger: logger),
                credentialsRepository: MockCredentialsRepository(),
                ipRepository: IPRepositoryImpl(apiManager: apiManager,
                                               localDatabase: localDatabase,
                                               preferences: preferences,
                                               logger: logger),
                customSoundPlaybackManager: CustomSoundPlaybackManager(preferences: preferences,
                                                                       soundManager: MockSoundManager()),
                privacyStateManager: PrivacyStateManager(logger: logger),
                sessionManager: MockSessionManager(),
                userSessionRepository: MockUserSessionRepository(),
                locationListRepository: MockLocationListRepository(),
                hydraProtocolChecking: hydra
            )
            subscription = viewModel.showHydraFailureTrigger.sink { [weak self] in self?.alerts.append($0) }
        }

        func waitForConnect() async {
            for _ in 0..<100 where vpnManager.connectFromViewModelCallCount == 0 {
                try? await Task.sleep(nanoseconds: 10_000_000)
            }
            #expect(vpnManager.connectFromViewModelCallCount == 1)
        }

        /// The failure arrives on the main queue; failover then runs in a Task.
        func waitForAlertOrFailover() async {
            for _ in 0..<100 where alerts.isEmpty && protocolManager.onProtocolFailCallCount == 0 {
                try? await Task.sleep(nanoseconds: 10_000_000)
            }
        }
    }
}
