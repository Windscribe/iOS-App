//
//  ProtocolSwitchHydraTests.swift
//  WindscribeTests
//
//  Copyright © 2026 Windscribe. All rights reserved.
//

import Foundation
import Testing
@testable import Windscribe

@Suite("Change Protocol on a hydra-fronted location")
struct ProtocolSwitchHydraTests {
    @Test("Picking another protocol closes the drawer, shows Hydra needs WireGuard and does not connect",
          arguments: [VPNProtocolType.iKEv2, .udp, .tcp, .stealth, .wsTunnel])
    func refusedPick(proto: VPNProtocolType) {
        let fixture = Fixture(refusal: .hydraNeedsWireGuard(location: "Miami Florida Man"))

        fixture.sut.selectProtocol(Fixture.item(proto.identifier))

        #expect(fixture.alertManager.simpleAlerts.count == 1)
        #expect(fixture.alertManager.simpleAlerts.first?.title == TextsAsset.Connection.hydraNeedsWireGuardTitle)
        #expect(fixture.alertManager.simpleAlerts.first?.message
            == String(format: TextsAsset.Connection.hydraNeedsWireGuardMessage, "Miami Florida Man"))
        #expect(fixture.protocolManager.onUserSelectProtocolCallCount == 0)
        #expect(fixture.sut.shouldDismiss)
        #expect(fixture.checker.refusalRequests == [proto.identifier])
    }

    @Test("An allowed pick connects as before, as a failover request")
    func allowedPick() {
        let fixture = Fixture(refusal: nil)

        fixture.sut.selectProtocol(Fixture.item(VPNProtocolType.iKEv2.identifier))

        #expect(fixture.alertManager.simpleAlerts.isEmpty)
        #expect(fixture.protocolManager.onUserSelectProtocolCallCount == 1)
        #expect(fixture.protocolManager.lastUserSelectedProtocol?.protocolName == VPNProtocolType.iKEv2.identifier)
        #expect(fixture.protocolManager.lastUserSelectedConnectionType == .failover)
        #expect(fixture.sut.shouldDismiss)
    }

    private struct Fixture {
        let protocolManager = MockProtocolManagerType()
        let checker = MockHydraProtocolChecking()
        let alertManager = MockAlertManager()
        let sut: ProtocolSwitchViewModelImpl

        init(refusal: VPNConfigurationErrors?) {
            checker.refusal = refusal
            sut = ProtocolSwitchViewModelImpl(
                lookAndFeelRepository: MockLookAndFeelRepository(),
                protocolManager: protocolManager,
                vpnStateRepository: MockVPNStateRepository(),
                vpnManager: MockVPNManager(),
                wifiNetworkRepository: WifiNetworkRepositoryImpl(
                    preferences: MockPreferences(),
                    localDatabase: MockLocalDatabase(),
                    connectivity: MockConnectivityManager(),
                    logger: MockLogger()
                ),
                logger: MockLogger(),
                wifiManager: MockWifiManager(),
                hydraProtocolChecking: checker,
                alertManager: alertManager
            )
        }

        static func item(_ protocolName: String) -> ProtocolDisplayItem {
            ProtocolDisplayItem(protocolName: protocolName, portName: "500", description: "", viewType: .normal)
        }
    }
}
