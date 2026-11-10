//
//  HydraFailClosedTests.swift
//  WindscribeTests
//
//  Copyright © 2026 Windscribe. All rights reserved.
//

import Combine
import Foundation
import XCTest
@testable import Windscribe

/// A location whose datacenter a hydra front names is only reached with WireGuard through that front: never another
/// protocol or a server's own address, and a failed attempt ends the connect instead of failing over. The server is
/// picked as usual; whichever it is, the connection goes through the entry.
final class HydraFailClosedTests: XCTestCase {

    // MARK: - Fronted datacenter: server and endpoint

    func testFrontMatchedByTheDatacenterWhicheverServerIsPicked() async throws {
        for (excluded, picked) in [("ca-055.example", "ca-056.example"), ("ca-056.example", "ca-055.example")] {
            let fixture = Fixture()
            // Steers the usual pick to one server without changing how it is made.
            fixture.sut.failedServerHostnames = [excluded]

            _ = try await fixture.buildWireGuard()

            XCTAssertEqual(fixture.wgCredentials.serverHostName, picked)
            XCTAssertEqual(fixture.wgCredentials.serverEndPoint, "203.0.113.5")
            XCTAssertEqual(fixture.wgCredentials.port, "8443")
            XCTAssertEqual(fixture.preferences.mockHydraRequestedPort, "443")
            XCTAssertTrue(fixture.logger.infoMessages.contains("Selected hydra entry 203.0.113.***:8443 for yyz-12-wg.example.com"))
        }
    }

    func testSavesTheDatacenterWithTheCredentialsForTheExtension() async throws {
        let fixture = Fixture()

        _ = try await fixture.buildWireGuard()

        XCTAssertEqual(fixture.wgCredentials.serverDatacenterId, 101)
        XCTAssertEqual(fixture.preferences.mockWireGuardServerDatacenterId, 101)
        // What the extension would make of these credentials after an always-on restart: they already dial the entry.
        XCTAssertNil(HydraProfile.frontForSavedTunnel(profile: HydraProfile.saved(fixture.preferences.mockHydraProfile),
                                                      isCustomConfig: false,
                                                      savedDatacenterId: fixture.preferences.mockWireGuardServerDatacenterId,
                                                      savedEndpoint: fixture.preferences.mockWireGuardServerEndpoint,
                                                      savedPort: fixture.preferences.mockWireGuardServerPort))
    }

    func testBothServersOfTheDatacenterAreDialledThroughTheEntryThenTheConnectEnds() async throws {
        let fixture = Fixture()
        var dialled: [String] = []

        for _ in 0..<2 {
            _ = try await fixture.buildWireGuard()
            dialled.append(fixture.wgCredentials.serverHostName ?? "")
            XCTAssertEqual(fixture.wgCredentials.serverEndPoint, "203.0.113.5")
            XCTAssertEqual(fixture.wgCredentials.port, "8443")
            // What VPNManager does after a timeout or failed connectivity test before it retries.
            fixture.sut.failedServerHostnames.insert(fixture.wgCredentials.serverHostName ?? "")
        }
        XCTAssertEqual(Set(dialled), ["ca-055.example", "ca-056.example"])

        // Every server failed: no direct dial and no other location; the connect ends at the entry.
        do {
            _ = try await fixture.buildWireGuard()
            XCTFail("A third attempt has no server left")
        } catch {
            XCTAssertEqual(error as? VPNConfigurationErrors, .noValidServerFound)
            XCTAssertEqual(fixture.sut.hydraFailClosed(error, locationID: "101") as? VPNConfigurationErrors,
                           .hydraUnreachable(entry: "203.0.113.5:8443"))
            // How tryBuildingConfig hands the same failure on for WireGuard.
            let wrapped = VPNConfigurationErrors.classified(VPNFailureClassifier.classify(
                protocolName: "WireGuard", stage: .configuration, error: error, fallback: .wireGuardConfiguration))
            XCTAssertEqual(fixture.sut.hydraFailClosed(wrapped, locationID: "101") as? VPNConfigurationErrors,
                           .hydraUnreachable(entry: "203.0.113.5:8443"))
        }
    }

    func testAServerInMaintenanceIsSkippedAsUsualStillThroughTheEntry() async throws {
        let fixture = Fixture(serversInMaintenance: ["ca-056.example"])

        _ = try await fixture.buildWireGuard()

        XCTAssertEqual(fixture.wgCredentials.serverHostName, "ca-055.example")
        XCTAssertEqual(fixture.wgCredentials.serverEndPoint, "203.0.113.5")
    }

    func testValidateLocationKeepsTheFrontedLocation() async throws {
        let fixture = Fixture(serversInMaintenance: ["ca-055.example", "ca-056.example"])

        let location = try await fixture.sut.validateLocation(lastLocation: "101")

        XCTAssertEqual(location, "101")
    }

    // MARK: - Fronted location: protocols

    func testAutoModeUsesWireGuardWhateverWasAsked() {
        let fixture = Fixture(connectionMode: Fields.Values.auto)

        for proto in [VPNProtocolType.iKEv2, .udp, .tcp, .stealth, .wsTunnel] {
            XCTAssertEqual(fixture.sut.hydraConnectDecision(locationID: "101", proto: proto.identifier, port: "500"),
                           .wireGuard(port: DefaultValues.port))
        }
        XCTAssertEqual(fixture.sut.hydraConnectDecision(locationID: "101", proto: VPNProtocolType.wireGuard.identifier, port: "80"),
                       .wireGuard(port: "80"))
    }

    func testManualWireGuardStillUsesWireGuardForOtherRequests() {
        let fixture = Fixture(connectionMode: Fields.Values.manual, manualProtocol: VPNProtocolType.wireGuard.identifier)

        XCTAssertEqual(fixture.sut.hydraConnectDecision(locationID: "101", proto: VPNProtocolType.iKEv2.identifier, port: "500"),
                       .wireGuard(port: DefaultValues.port))
    }

    func testManualNonWireGuardIsRefusedWithHydraNeedsWireGuard() async {
        let fixture = Fixture(connectionMode: Fields.Values.manual, manualProtocol: VPNProtocolType.iKEv2.identifier)

        XCTAssertEqual(fixture.sut.hydraConnectDecision(locationID: "101", proto: VPNProtocolType.iKEv2.identifier, port: "500"),
                       .refuse(.hydraNeedsWireGuard(location: "Toronto The 6")))

        // The connect fails at once, before any configuration is built.
        let publisher = fixture.sut.connectAsync(locationID: "101",
                                                 proto: VPNProtocolType.iKEv2.identifier,
                                                 port: "500",
                                                 vpnSettings: Fixture.settings)
        let error = await firstError(of: publisher)
        XCTAssertEqual(error as? VPNConfigurationErrors, .hydraNeedsWireGuard(location: "Toronto The 6"))
        XCTAssertFalse(fixture.fileDatabase.readFileCalled)
    }

    func testBuildingAnotherProtocolForAFrontedLocationIsRefused() async {
        let fixture = Fixture()

        for proto in [VPNProtocolType.iKEv2, .udp, .stealth] {
            do {
                _ = try await fixture.sut.buildConfig(location: "101", proto: proto.identifier, port: "443", userSettings: Fixture.settings)
                XCTFail("\(proto.identifier) must not be built for a fronted location")
            } catch {
                XCTAssertEqual(error as? VPNConfigurationErrors, .hydraNeedsWireGuard(location: "Toronto The 6"))
            }
        }
    }

    // MARK: - Fronted location: giving up

    func testTunnelFailuresEndWithHydraUnreachable() {
        let fixture = Fixture()
        let failures: [Error] = [
            VPNConfigurationErrors.connectionTimeout,
            VPNConfigurationErrors.connectivityTestFailed,
            VPNConfigurationErrors.classified(VPNFailureClassifier.classify(protocolName: "WireGuard", stage: .timeout)),
            VPNConfigurationErrors.classified(VPNFailureClassifier.classify(protocolName: "WireGuard", stage: .tunnel))
        ]

        for failure in failures {
            let error = fixture.sut.hydraFailClosed(failure, locationID: "101")
            XCTAssertEqual(error as? VPNConfigurationErrors, .hydraUnreachable(entry: "203.0.113.5:8443"), "\(failure)")
        }
        XCTAssertEqual(fixture.logger.errorMessages.last,
                       "Hydra entry 203.0.113.***:8443 for yyz-12-wg.example.com failed; not connecting without it")
    }

    func testFailuresThatAreNotTheTunnelKeepTheirOwnHandling() {
        let fixture = Fixture()
        let registration = VPNConfigurationErrors.classified(VPNFailureClassifier.classify(
            protocolName: "WireGuard", stage: .configuration, error: Errors.wgLimitExceeded, fallback: .wireGuardRegistration))
        let sessionLogout = VPNConfigurationErrors.classified(VPNFailureClassifier.classify(
            protocolName: "WireGuard", stage: .tunnel, disconnectReason: .invalidSession))
        let failures: [VPNConfigurationErrors] = [.networkIsOffline, .upgradeRequired, .accountExpired, .privacyNotAccepted,
                                                  .authFailure, .noValidServerFound, .configNotFound, registration, sessionLogout]

        for failure in failures {
            XCTAssertEqual(fixture.sut.hydraFailClosed(failure, locationID: "101") as? VPNConfigurationErrors, failure, "\(failure)")
        }
        // An API failure after a server failed through the entry is still the API's, not hydra's.
        fixture.sut.failedServerHostnames.insert("ca-055.example")
        XCTAssertEqual(fixture.sut.hydraFailClosed(registration, locationID: "101") as? VPNConfigurationErrors, registration)
        for failure in [Errors.handled, .noResponse, .sessionIsInvalid, .wgLimitExceeded, .noNetwork] {
            XCTAssertEqual(fixture.sut.hydraFailClosed(failure, locationID: "101") as? Errors, failure, "\(failure)")
        }
        XCTAssertTrue(fixture.logger.errorMessages.isEmpty)
    }

    // MARK: - Unfronted location: as before

    func testUnfrontedLocationFailsOverAsBefore() async throws {
        let fixture = Fixture(frontedDatacenter: "lhr-3-wg.example.com", frontedDatacenterId: 201)

        XCTAssertEqual(fixture.sut.hydraConnectDecision(locationID: "101", proto: VPNProtocolType.iKEv2.identifier, port: "500"), .unfronted)
        XCTAssertEqual(fixture.sut.hydraFailClosed(VPNConfigurationErrors.connectionTimeout, locationID: "101") as? VPNConfigurationErrors,
                       .connectionTimeout)

        // A failed node is skipped and the next one is dialled directly.
        fixture.sut.failedServerHostnames.insert("ca-055.example")
        _ = try await fixture.buildWireGuard()
        XCTAssertEqual(fixture.wgCredentials.serverHostName, "ca-056.example")
        XCTAssertEqual(fixture.wgCredentials.serverEndPoint, "198.51.100.56")
        XCTAssertEqual(fixture.wgCredentials.port, "443")
        XCTAssertNil(fixture.preferences.mockHydraRequestedPort)
        XCTAssertEqual(fixture.wgCredentials.serverDatacenterId, 101)

        let ikev2 = try await fixture.sut.buildConfig(location: "101", proto: VPNProtocolType.iKEv2.identifier, port: "500", userSettings: Fixture.settings)
        XCTAssertTrue(ikev2 is IKEv2VPNConfiguration)
    }

    func testAFrontWithAnotherDatacenterIdDoesNotMatch() async throws {
        // Only the datacenter's id matches: a front with another id does not, even under this datacenter's WireGuard
        // hostname or one of its servers'.
        for datacenter in ["yyz-12-wg.example.com", "ca-056.example"] {
            let fixture = Fixture(frontedDatacenter: datacenter, frontedDatacenterId: 102)

            XCTAssertEqual(fixture.sut.hydraConnectDecision(locationID: "101", proto: VPNProtocolType.iKEv2.identifier, port: "500"),
                           .unfronted, datacenter)
            fixture.sut.failedServerHostnames = ["ca-055.example"]
            _ = try await fixture.buildWireGuard()
            XCTAssertEqual(fixture.wgCredentials.serverEndPoint, "198.51.100.56", datacenter)
        }
    }

    func testAStaticIPIsNeverFrontedAndSavesNoDatacenter() async throws {
        let fixture = Fixture()
        _ = try await fixture.buildWireGuard()
        XCTAssertEqual(fixture.preferences.mockWireGuardServerDatacenterId, 101)

        // A static IP served by a server of the fronted datacenter.
        fixture.locationsManager.mockConnectionTargetType = .staticIP
        fixture.staticIpRepository.mockStaticIPs = [Fixture.staticIP]
        _ = try await fixture.buildWireGuard()

        XCTAssertEqual(fixture.wgCredentials.serverHostName, "ca-056.example")
        XCTAssertEqual(fixture.wgCredentials.serverEndPoint, "198.51.100.200")
        XCTAssertEqual(fixture.wgCredentials.port, "443")
        XCTAssertNil(fixture.wgCredentials.serverDatacenterId)
        XCTAssertNil(fixture.preferences.mockWireGuardServerDatacenterId)
        // Nor does the extension redirect it after an always-on restart.
        XCTAssertNil(HydraProfile.frontForSavedTunnel(profile: HydraProfile.saved(fixture.preferences.mockHydraProfile),
                                                      isCustomConfig: false,
                                                      savedDatacenterId: fixture.preferences.mockWireGuardServerDatacenterId,
                                                      savedEndpoint: fixture.preferences.mockWireGuardServerEndpoint,
                                                      savedPort: fixture.preferences.mockWireGuardServerPort))
        XCTAssertEqual(fixture.sut.hydraConnectDecision(locationID: "101", proto: VPNProtocolType.iKEv2.identifier, port: "500"), .unfronted)
    }

    func testWithoutAProfileNothingChanges() {
        let fixture = Fixture(profile: nil)

        XCTAssertEqual(fixture.sut.hydraConnectDecision(locationID: "101", proto: VPNProtocolType.iKEv2.identifier, port: "500"), .unfronted)
        XCTAssertEqual(fixture.sut.hydraFailClosed(VPNConfigurationErrors.connectionTimeout, locationID: "101") as? VPNConfigurationErrors,
                       .connectionTimeout)
    }

    // MARK: - Fronted location: a protocol the user picks

    func testAPickedProtocolOtherThanWireGuardIsRefusedEvenInAutoMode() {
        let fixture = Fixture(connectionMode: Fields.Values.auto)
        fixture.locationsManager.lastSavedLocationId = "101"

        for proto in [VPNProtocolType.iKEv2, .udp, .tcp, .stealth, .wsTunnel] {
            XCTAssertEqual(fixture.sut.hydraRefusal(forProtocol: proto.identifier),
                           .hydraNeedsWireGuard(location: "Toronto The 6"), proto.identifier)
        }
        XCTAssertNil(fixture.sut.hydraRefusal(forProtocol: VPNProtocolType.wireGuard.identifier))
    }

    func testAPickedProtocolIsAllowedWhenTheLocationIsNotFronted() {
        for fixture in [Fixture(profile: nil), Fixture(frontedDatacenterId: 202)] {
            fixture.locationsManager.lastSavedLocationId = "101"

            XCTAssertNil(fixture.sut.hydraRefusal(forProtocol: VPNProtocolType.iKEv2.identifier))
        }
    }

    // MARK: - Errors shown to the user

    func testTheLoggedHydraErrorHidesTheEntryWhileTheAlertNamesIt() {
        // `description` is what the failed-connect log line prints.
        let error = VPNConfigurationErrors.hydraUnreachable(entry: "203.0.113.5:8443")

        XCTAssertEqual(error.description, "Couldn't connect through the hydra entry 203.0.113.***:8443.")
        XCTAssertFalse(error.description.contains("203.0.113.5"))
        XCTAssertTrue(String(format: TextsAsset.Connection.hydraUnreachableMessage, "203.0.113.5:8443").contains("203.0.113.5:8443"))
    }

    func testHydraErrorsAreShownAndStopProtocolFailover() {
        let viewModel = makeConnectionViewModel()
        var alerts: [(title: String, message: String)] = []
        let subscription = viewModel.showHydraFailureTrigger.sink { alerts.append($0) }

        XCTAssertTrue(viewModel.handleErrors(error: .hydraUnreachable(entry: "203.0.113.5:8443"), fromEnable: true))
        XCTAssertTrue(viewModel.handleErrors(error: .hydraNeedsWireGuard(location: "Toronto The 6"), fromEnable: true))
        // An unfronted failure still hands over to protocol failover.
        XCTAssertFalse(viewModel.handleErrors(error: .connectionTimeout, fromEnable: true))

        XCTAssertEqual(alerts.map { $0.title }, ["Can't reach your hydra server", "Hydra needs WireGuard"])
        XCTAssertEqual(alerts.first?.message,
                       "Windscribe couldn't connect through the hydra server at 203.0.113.5:8443. Check that it's running (hydra doctor), or remove the hydra profile in Preferences → Connection to connect without it.")
        XCTAssertEqual(alerts.last?.message,
                       "Toronto The 6 is set to connect through your hydra server, which works with WireGuard only. Choose WireGuard or Auto, or remove the hydra profile in Preferences → Connection.")
        subscription.cancel()
    }

    // MARK: - Helpers

    private func firstError(of publisher: AnyPublisher<VPNConnectionState, Error>) async -> Error? {
        do {
            for try await _ in publisher.values {}
            return nil
        } catch {
            return error
        }
    }

    private func makeConnectionViewModel() -> ConnectionViewModel {
        let logger = MockLogger()
        let preferences = MockPreferences()
        let apiManager = MockAPIManager()
        let localDatabase = MockLocalDatabase()
        let connectivity = MockConnectivityManager()
        return ConnectionViewModel(
            logger: logger,
            apiManager: apiManager,
            vpnManager: MockVPNManager(),
            vpnStateRepository: MockVPNStateRepository(),
            locationsManager: MockLocationsManager(),
            protocolManager: MockProtocolManager(),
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
            hydraProtocolChecking: MockHydraProtocolChecking()
        )
    }

    /// One Toronto datacenter (id 101, `yyz-12-wg.example.com`) with two servers; by default the profile fronts it.
    private final class Fixture {
        static let settings = VPNUserSettings(killSwitch: false, allowLan: true, isRFC: true,
                                              isCircumventCensorshipEnabled: false, onDemandRules: nil)
        static let frontedProfile = """
        {"version": 2, "kind": "windscribe.hydra.profile", "hydra_id": "test",
         "fronts": [{"location": "Toronto", "datacenter": "%@", "datacenter_id": %ld, "exit_port": 443,
                     "entry_ip": "203.0.113.5", "entry_port": 8443}]}
        """
        static let staticIP = StaticIPModel(
            id: 0, staticIP: "198.51.100.200", connectIP: "198.51.100.200", type: "dc", name: "Toronto",
            countryCode: "CA", deviceName: "test", cityName: "Toronto", expiry: nil, isActive: true, credentials: [],
            wgPublicKey: "test-static-wg-key", ovpnX509: "test-x509", wgIp: "198.51.100.200", pingHost: "198.51.100.200",
            nodes: [NodeModel(ip1: "192.0.2.56", ip2: "198.51.100.156", ip3: "198.51.100.56", hostname: "ca-056.example",
                              dnsHostname: "ca-056.example", forceDisconnect: false, weight: 100)]
        )
        /// A syntactically valid wg-quick file; the endpoint under test is what reaches `wgCredentials`.
        static let wgQuick = """
        [Interface]
        PrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
        Address = 10.0.0.2/32

        [Peer]
        PublicKey = AQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQE=
        AllowedIPs = 0.0.0.0/0
        Endpoint = 203.0.113.5:8443
        """

        let preferences = MockPreferences()
        let logger = MockLogger()
        let fileDatabase = MockFileDatabase()
        let wgCredentials: MockWgCredentials
        let locationsManager = MockLocationsManager()
        let staticIpRepository = MockStaticIpRepository()
        let sut: ConfigurationsManager

        init(profile: String? = Fixture.frontedProfile,
             frontedDatacenter: String = "yyz-12-wg.example.com",
             frontedDatacenterId: Int = 101,
             serversInMaintenance: Set<String> = [],
             connectionMode: String = Fields.Values.auto,
             manualProtocol: String = VPNProtocolType.wireGuard.identifier) {
            preferences.mockPrivacyPopupAccepted = true
            // Saved the way an import saves it.
            preferences.mockHydraProfile = profile.flatMap {
                let file = String(format: $0, frontedDatacenter, frontedDatacenterId)
                return (try? HydraProfileFile.parse(Data(file.utf8)))?.profile.savedJSON
            }
            preferences.mockConnectionMode.send(connectionMode)
            preferences.mockSelectedProtocol.send(manualProtocol)
            fileDatabase.mockFileContent = Data(Fixture.wgQuick.utf8)
            wgCredentials = MockWgCredentials(preferences: preferences)

            let servers = [55, 56].map { id in
                let hostname = "ca-0\(id).example"
                return Fixture.server(id: id, hostname: hostname, forceDisconnect: serversInMaintenance.contains(hostname))
            }
            var datacenter = DatacenterModel(id: 101, city: "Toronto", nick: "The 6", iata: "YYZ", status: 1,
                                             gps: "43.6532,-79.3832", tz: "America/Toronto", p2p: 1, isPremium: 0,
                                             wgPubkey: "test-wg-key", wgEndpoint: "yyz-12-wg.example.com",
                                             ovpnX509: "test-x509", linkSpeed: 1000)
            datacenter.locationId = 1
            datacenter.servers = servers
            let location = LocationModel(id: 1, name: "Canada", countryCode: "CA", shortName: "CA", sortOrder: 1,
                                         continent: "North America", datacenters: [datacenter])

            locationsManager.mockConnectionTargetType = .server
            locationsManager.mockLocation = (location, datacenter)

            let userSessionRepository = MockUserSessionRepository()
            userSessionRepository.setMockSession(userId: "pro-user", isPremium: true)

            let locationListRepository = MockLocationListRepository()
            locationListRepository.locationListSubject.send([location])
            locationListRepository.datacenterListSubject.send([datacenter])
            locationListRepository.serverListSubject.send(servers)

            let credentialsRepository = MockCredentialsRepository()
            credentialsRepository.ikev2Crendentials = ServerCredentialsModel(username: "dXNlcg==", password: "cGFzc3dvcmQ=")

            sut = ConfigurationsManager(
                logger: logger,
                keychainDb: HydraKeyChainDatabase(),
                fileDatabase: fileDatabase,
                advanceRepository: MockAdvanceRepository(),
                wgRepository: HydraWireguardConfigRepository(),
                wgCredentials: wgCredentials,
                preferences: preferences,
                locationsManager: locationsManager,
                ipRepository: HydraIPRepository(),
                userSessionRepository: userSessionRepository,
                locationListRepository: locationListRepository,
                bridgeAPI: MockWSNetBridgeAPI(),
                bridgeApiRepository: HydraBridgeApiRepository(),
                credentialsRepository: credentialsRepository,
                staticIpRepository: staticIpRepository,
                customConfigRepository: MockCustomConfigRepository(),
                antiCensorshipRepository: MockAntiCensorshipRepository()
            )
        }

        func buildWireGuard() async throws -> VPNConfiguration {
            try await sut.buildConfig(location: "101", proto: VPNProtocolType.wireGuard.identifier, port: "443", userSettings: Fixture.settings)
        }

        static func server(id: Int, hostname: String, forceDisconnect: Bool) -> ServerMachineModel {
            ServerMachineModel(id: id, hostname: hostname, ip: "192.0.2.\(id)", ip2: "198.51.100.\(id + 100)",
                               ip3: "198.51.100.\(id)", ipv6: 0, datacenterId: 101, weight: 100, netLoad: 10,
                               sclass: 1, forceDisconnect: forceDisconnect)
        }
    }
}

private final class HydraKeyChainDatabase: KeyChainDatabase {
    func save(username: String, password: String) {}
    func retrieve(username: String) -> Data? { Data([1]) }
    func isGhostAccountCreated() -> Bool { false }
    func setGhostAccountCreated() {}
}

private final class HydraWireguardConfigRepository: WireguardConfigRepository {
    func getCredentials(request _: WireguardConfigRequest) async throws {}
}

private final class HydraIPRepository: IPRepository {
    let ipState = CurrentValueSubject<IPState?, Never>(nil)
    let currentIp = CurrentValueSubject<String?, Never>(nil)

    func getIp() async throws {}
    func getIp(useTunnelTest: Bool) async throws {}
}

private final class HydraBridgeApiRepository: BridgeApiRepository {
    let bridgeIsAvailable = CurrentValueSubject<Bool, Never>(false)
    let isReady = false
}
