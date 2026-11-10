//
//  ConnectionScreenHydraTests.swift
//  WindscribeTests
//
//  Copyright © 2026 Windscribe. All rights reserved.
//

import Foundation
import UniformTypeIdentifiers
import XCTest
@testable import Windscribe

@MainActor
final class ConnectionScreenHydraTests: XCTestCase {

    func testLearnMoreOpensTheHydraFeaturePage() {
        let fixture = Fixture()

        fixture.viewModel.entrySelected(fixture.hydraEntry!, action: .infoLink(parentId: ConnectionSecondaryEntryIDs.hydraProfileInfo.id))

        XCTAssertEqual(fixture.viewModel.safariURL?.absoluteString, "https://windscribe.com/features/hydra")
        XCTAssertTrue(fixture.viewModel.showingSafari)
    }

    func testOffersImportWithoutAProfile() {
        let fixture = Fixture()

        XCTAssertEqual(fixture.hydraEntry, .hydraProfile(name: nil, locations: nil))
        XCTAssertNil(fixture.hydraEntry?.message)
        let rows = fixture.hydraEntry?.makeSecondaryEntries() ?? []
        XCTAssertEqual(rows, [.hydraProfileInfo, .hydraProfileImport])
        XCTAssertEqual(rows.first?.action,
                       .infoLink(message: TextsAsset.Connection.hydraProfileDescription,
                                 parentId: ConnectionSecondaryEntryIDs.hydraProfileInfo.id))
        XCTAssertEqual(rows.last?.action,
                       .buttonFile(title: TextsAsset.Connection.hydraProfileImport, fileTypes: [.json],
                                   parentId: ConnectionSecondaryEntryIDs.hydraProfileImport.id))
    }

    func testListsTheLoadedProfile() {
        let fixture = Fixture(stored: Self.profile)

        XCTAssertEqual(fixture.hydraEntry, .hydraProfile(name: "my-server", locations: HydraLocationSummary(
            names: ["Toronto The 6", "lhr-3-wg.example.com (not in the server list)"],
            more: nil,
            hint: TextsAsset.Connection.hydraProfileSelectOneOfLocations
        )))
        let rows = fixture.hydraEntry?.makeSecondaryEntries() ?? []
        XCTAssertEqual(rows.map(\.id), [
            ConnectionSecondaryEntryIDs.hydraProfileInfo.id,
            ConnectionSecondaryEntryIDs.hydraProfileName.id,
            ConnectionSecondaryEntryIDs.hydraProfileLocation.id,
            ConnectionSecondaryEntryIDs.hydraProfileLocation.id + 1,
            ConnectionSecondaryEntryIDs.hydraProfileHint.id,
            ConnectionSecondaryEntryIDs.hydraProfileRemove.id
        ])
        XCTAssertEqual(rows[1].title, "my-server")
        XCTAssertEqual(rows.last?.title, TextsAsset.remove)
    }

    func testDrawsLocationNamesProminentlyAndTheRestAsSecondaryText() throws {
        let fixture = Fixture(stored: Self.cityProfile(fronts: 4).savedJSON, locations: Self.cities)

        let rows = fixture.hydraEntry?.makeSecondaryEntries() ?? []
        let texts = rows.compactMap { row -> MenuEntryActionType? in
            if case .text = row.action { return row.action }
            return nil
        }
        XCTAssertEqual(texts, [
            .text(value: "Toronto The 6", style: .prominent, parentId: ConnectionSecondaryEntryIDs.hydraProfileLocation.id),
            .text(value: "London Thames", style: .prominent, parentId: ConnectionSecondaryEntryIDs.hydraProfileLocation.id + 1),
            .text(value: "Paris Seine", style: .prominent, parentId: ConnectionSecondaryEntryIDs.hydraProfileLocation.id + 2),
            .text(value: "+1 more location", style: .secondary, parentId: ConnectionSecondaryEntryIDs.hydraProfileMoreLocations.id),
            .text(value: "Select one of these locations to connect through your hydra server.", style: .secondary,
                  parentId: ConnectionSecondaryEntryIDs.hydraProfileHint.id)
        ])
        // The location lines, the count and the hint sit together under one separator.
        XCTAssertEqual(fixture.hydraEntry?.secondaryEntries.map(\.hasSeparator), [false, true, true, false, false, false, false, true])
    }

    func testAllLocationsProfileShowsAllLocationsAndNoHint() {
        let fixture = Fixture(stored: Self.profile.replacingOccurrences(of: "\"hydra_id\": \"my-server\",",
                                                                        with: "\"hydra_id\": \"my-server\", \"all\": true,"))

        XCTAssertEqual(fixture.hydraEntry, .hydraProfile(name: "my-server", locations: HydraLocationSummary(
            names: ["All locations"], more: nil, hint: nil
        )))
        let rows = fixture.hydraEntry?.makeSecondaryEntries() ?? []
        XCTAssertEqual(rows.map(\.id), [
            ConnectionSecondaryEntryIDs.hydraProfileInfo.id,
            ConnectionSecondaryEntryIDs.hydraProfileName.id,
            ConnectionSecondaryEntryIDs.hydraProfileLocation.id,
            ConnectionSecondaryEntryIDs.hydraProfileRemove.id
        ])
        XCTAssertEqual(rows[2].action, .text(value: "All locations", style: .prominent,
                                             parentId: ConnectionSecondaryEntryIDs.hydraProfileLocation.id))
    }

    func testNamesAFrontByTheServerListNotTheProfileLabel() {
        // Both labels claim Toronto. The first front is the server list's London, and the app's own name wins;
        // the second is in no list, so its label is shown marked as such.
        let disguised = """
        {"version": 2, "kind": "windscribe.hydra.profile", "hydra_id": "my-server",
         "fronts": [
           {"location": "Toronto", "datacenter": "lhr-3-wg.example.com", "datacenter_id": 201, "exit_port": 443,
            "entry_ip": "203.0.113.5", "entry_port": 443},
           {"location": "Toronto", "datacenter": "ams-9-wg.example.com", "datacenter_id": 9, "exit_port": 443,
            "entry_ip": "203.0.113.5", "entry_port": 444}
         ]}
        """
        let fixture = Fixture(stored: disguised, locations: [Self.canada, Self.unitedKingdom])

        XCTAssertEqual(fixture.locationNames, ["London Thames", "Toronto (not in the server list)"])
    }

    func testAFrontNotInTheServerListShowsItsLabelMarkedAsSuch() {
        let fixture = Fixture(stored: Self.profile, locations: [])

        XCTAssertEqual(fixture.locationNames, [
            String(format: TextsAsset.Connection.hydraProfileLocationNotListed, "Toronto"),
            String(format: TextsAsset.Connection.hydraProfileLocationNotListed, "lhr-3-wg.example.com")
        ])
        XCTAssertEqual(String(format: TextsAsset.Connection.hydraProfileLocationNotListed, "Toronto"),
                       "Toronto (not in the server list)")
    }

    // MARK: - Location summary

    func testSummaryOfOneLocationAsksToSelectIt() {
        let summary = HydraLocationSummary(profile: Self.cityProfile(fronts: 1), datacenters: Self.cityDatacenters)

        XCTAssertEqual(summary, HydraLocationSummary(
            names: ["Toronto The 6"], more: nil, hint: "Select this location to connect through your hydra server."
        ))
    }

    func testSummaryNamesUpToThreeLocations() {
        let summary = HydraLocationSummary(profile: Self.cityProfile(fronts: 3), datacenters: Self.cityDatacenters)

        XCTAssertEqual(summary, HydraLocationSummary(
            names: ["Toronto The 6", "London Thames", "Paris Seine"],
            more: nil,
            hint: "Select one of these locations to connect through your hydra server."
        ))
    }

    func testSummaryCountsTheLocationsPastThree() {
        let four = HydraLocationSummary(profile: Self.cityProfile(fronts: 4), datacenters: Self.cityDatacenters)
        let five = HydraLocationSummary(profile: Self.cityProfile(fronts: 5), datacenters: Self.cityDatacenters)

        XCTAssertEqual(four.names, ["Toronto The 6", "London Thames", "Paris Seine"])
        XCTAssertEqual(four.more, "+1 more location")
        XCTAssertEqual(four.hint, TextsAsset.Connection.hydraProfileSelectOneOfLocations)
        XCTAssertEqual(five.names, ["Toronto The 6", "London Thames", "Paris Seine"])
        XCTAssertEqual(five.more, "+2 more locations")
        XCTAssertEqual(five.hint, TextsAsset.Connection.hydraProfileSelectOneOfLocations)
    }

    func testSummaryOfAnAllLocationsProfile() {
        for fronts in [1, 5] {
            let summary = HydraLocationSummary(profile: Self.cityProfile(fronts: fronts, all: true), datacenters: Self.cityDatacenters)

            XCTAssertEqual(summary, HydraLocationSummary(names: ["All locations"], more: nil, hint: nil), "\(fronts) fronts")
        }
    }

    func testSummaryNamesAFrontNotInTheServerListByItsLabel() {
        let labelled = HydraFront(location: "Home", datacenter: "zzz-1-wg.example.com", datacenterId: 99,
                                  entryIp: "203.0.113.5", entryPort: "2099")
        let unlabelled = HydraFront(datacenter: "zzz-2-wg.example.com", datacenterId: 98,
                                    entryIp: "203.0.113.5", entryPort: "2098")
        let profile = HydraProfile(fronts: [labelled] + Self.cityProfile(fronts: 2).fronts + [unlabelled])

        let summary = HydraLocationSummary(profile: profile, datacenters: Self.cityDatacenters)

        XCTAssertEqual(summary.names, ["Home (not in the server list)", "Toronto The 6", "London Thames"])
        XCTAssertEqual(summary.more, "+1 more location")
        XCTAssertEqual(HydraLocationSummary(profile: HydraProfile(fronts: [unlabelled]), datacenters: []).names,
                       ["zzz-2-wg.example.com (not in the server list)"])
    }

    func testNamesFollowTheServerListAsItLoads() async {
        let servers = StubServerProviding(locations: [])
        let fixture = Fixture(stored: Self.profile, serverProviding: servers)
        let observing = Task { await fixture.viewModel.startObservers() }
        defer { observing.cancel() }

        servers.send([Self.canada])

        // The observer runs on the main actor once this test yields; two seconds is far more than it needs.
        let deadline = Date().addingTimeInterval(2)
        while Date() < deadline {
            if fixture.locationNames.first == "Toronto The 6" {
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("The front kept its label after the server list loaded: \(String(describing: fixture.hydraEntry))")
    }

    func testRejectsAVersion1ProfileWithItsOwnMessage() throws {
        let fixture = Fixture(stored: Self.profile)
        let versionOne = """
        {"version": 1, "kind": "windscribe.hydra.profile",
         "fronts": [{"exit_hostname": "ca-056.example", "exit_ip": "198.51.100.10", "exit_port": 443,
                     "entry_ip": "203.0.113.5", "entry_port": 443}]}
        """
        let url = try writeTemporaryFile(versionOne)

        fixture.viewModel.entrySelected(fixture.hydraEntry!, action: .file(selecteURL: url, parentId: ConnectionSecondaryEntryIDs.hydraProfileImport.id))

        XCTAssertTrue(fixture.viewModel.showingHydraImportError)
        XCTAssertEqual(fixture.viewModel.hydraImportErrorMessage,
                       "This hydra profile is from an older hydra and names one server; ask for a new one")
        XCTAssertEqual(HydraProfile.saved(fixture.preferences.mockHydraProfile), Self.imported(Self.profile))
    }

    func testASavedProfileTheAppCannotDecodeIsListedAsNotInUse() {
        // A later app that can't decode an earlier save says so and offers Remove, rather than hiding it.
        let fixture = Fixture(stored: "{\"fronts\": 1}")

        XCTAssertEqual(fixture.hydraEntry, .hydraProfile(name: TextsAsset.Connection.hydraProfile, locations: HydraLocationSummary(
            names: [], more: nil, hint: TextsAsset.Connection.hydraProfileNotInUse)))
        XCTAssertEqual(fixture.hydraEntry?.makeSecondaryEntries().map(\.id), [
            ConnectionSecondaryEntryIDs.hydraProfileInfo.id,
            ConnectionSecondaryEntryIDs.hydraProfileName.id,
            ConnectionSecondaryEntryIDs.hydraProfileHint.id,
            ConnectionSecondaryEntryIDs.hydraProfileRemove.id
        ])
    }

    func testRemovingAProfileTheAppCannotDecodeShowsImport() {
        let fixture = Fixture(stored: "{\"fronts\": 1}")

        fixture.viewModel.entrySelected(fixture.hydraEntry!, action: .button(parentId: ConnectionSecondaryEntryIDs.hydraProfileRemove.id))

        XCTAssertNil(fixture.preferences.mockHydraProfile)
        XCTAssertEqual(fixture.hydraEntry, .hydraProfile(name: nil, locations: nil))
    }

    func testProfileWithoutIdIsNamedHydraProfile() {
        let fixture = Fixture(stored: Self.profile.replacingOccurrences(of: "\"hydra_id\": \"my-server\",", with: ""))

        guard case let .hydraProfile(name, _) = fixture.hydraEntry else {
            return XCTFail("Missing hydra profile entry")
        }
        XCTAssertEqual(name, TextsAsset.Connection.hydraProfile)
    }

    func testImportsAPickedFile() throws {
        let fixture = Fixture()
        let url = try writeTemporaryFile(Self.profile)

        fixture.viewModel.entrySelected(fixture.hydraEntry!, action: .file(selecteURL: url, parentId: ConnectionSecondaryEntryIDs.hydraProfileImport.id))

        XCTAssertEqual(HydraProfile.saved(fixture.preferences.mockHydraProfile), Self.imported(Self.profile))
        XCTAssertFalse(fixture.viewModel.showingHydraImportError)
        guard case let .hydraProfile(name, locations) = fixture.hydraEntry else {
            return XCTFail("Missing hydra profile entry")
        }
        XCTAssertEqual(name, "my-server")
        XCTAssertEqual(locations?.names.count, 2)
    }

    func testShowsTheValidationMessageForAnInvalidFile() throws {
        let fixture = Fixture(stored: Self.profile)
        let withKey = Self.profile.replacingOccurrences(of: "\"entry_port\": 443,", with: "\"entry_port\": 443, \"PrivateKey\": \"x\",")
        let url = try writeTemporaryFile(withKey)

        fixture.viewModel.entrySelected(fixture.hydraEntry!, action: .file(selecteURL: url, parentId: ConnectionSecondaryEntryIDs.hydraProfileImport.id))

        XCTAssertTrue(fixture.viewModel.showingHydraImportError)
        XCTAssertEqual(fixture.viewModel.hydraImportErrorMessage, "front 1: unknown field PrivateKey")
        XCTAssertEqual(HydraProfile.saved(fixture.preferences.mockHydraProfile), Self.imported(Self.profile))
    }

    func testRemoveClearsTheProfile() {
        let fixture = Fixture(stored: Self.profile)

        fixture.viewModel.entrySelected(fixture.hydraEntry!, action: .button(parentId: ConnectionSecondaryEntryIDs.hydraProfileRemove.id))

        XCTAssertNil(fixture.preferences.mockHydraProfile)
        XCTAssertEqual(fixture.hydraEntry, .hydraProfile(name: nil, locations: nil))
    }

    func testImportHandsTheOldAndNewProfileToTheReconnector() async throws {
        let fixture = Fixture()
        let url = try writeTemporaryFile(Self.profile)

        fixture.viewModel.entrySelected(fixture.hydraEntry!, action: .file(selecteURL: url, parentId: ConnectionSecondaryEntryIDs.hydraProfileImport.id))
        await fixture.viewModel.hydraReconnectTask?.value

        XCTAssertEqual(fixture.reconnector.changes.count, 1)
        XCTAssertNil(fixture.reconnector.changes.first?.old)
        XCTAssertEqual(fixture.reconnector.changes.first?.new?.hydraId, "my-server")
    }

    func testRemoveHandsTheOldProfileToTheReconnector() async {
        let fixture = Fixture(stored: Self.profile)

        fixture.viewModel.entrySelected(fixture.hydraEntry!, action: .button(parentId: ConnectionSecondaryEntryIDs.hydraProfileRemove.id))
        await fixture.viewModel.hydraReconnectTask?.value

        XCTAssertEqual(fixture.reconnector.changes.count, 1)
        XCTAssertEqual(fixture.reconnector.changes.first?.old?.hydraId, "my-server")
        XCTAssertNil(fixture.reconnector.changes.first?.new)
    }

    func testRefusedImportDoesNotReconnect() throws {
        let fixture = Fixture(stored: Self.profile)
        let url = try writeTemporaryFile("{}")

        fixture.viewModel.entrySelected(fixture.hydraEntry!, action: .file(selecteURL: url, parentId: ConnectionSecondaryEntryIDs.hydraProfileImport.id))

        XCTAssertNil(fixture.viewModel.hydraReconnectTask)
        XCTAssertTrue(fixture.reconnector.changes.isEmpty)
    }

    // MARK: - Helpers

    /// The first front is the server list's Toronto (datacenter 101); the second, London (201), isn't in the list
    /// by default.
    private static let profile = """
    {"version": 2, "kind": "windscribe.hydra.profile", "hydra_id": "my-server",
     "fronts": [
       {"location": "Toronto", "datacenter": "yyz-12-wg.example.com", "datacenter_id": 101, "exit_port": 443,
        "entry_ip": "203.0.113.5", "entry_port": 443, "protocol": "wireguard"},
       {"datacenter": "lhr-3-wg.example.com", "datacenter_id": 201, "exit_port": 443,
        "entry_ip": "203.0.113.5", "entry_port": 444}
     ]}
    """

    private static let canada = location(id: 1, name: "Canada", datacenter: datacenter(id: 101, city: "Toronto", nick: "The 6",
                                                                                         wgEndpoint: "yyz-12-wg.example.com"))
    private static let unitedKingdom = location(id: 2, name: "United Kingdom",
                                                datacenter: datacenter(id: 201, city: "London", nick: "Thames",
                                                                       wgEndpoint: "lhr-3-wg.example.com"))

    /// Five datacenters in the server list, ids 1-5, which `cityProfile(fronts:all:)` fronts in order.
    private static let cityDatacenters = [("Toronto", "The 6"), ("London", "Thames"), ("Paris", "Seine"), ("Tokyo", "Shibuya"),
                                          ("Sydney", "Harbour")].enumerated().map { index, city in
        datacenter(id: index + 1, city: city.0, nick: city.1, wgEndpoint: "dc-\(index + 1)-wg.example.com")
    }

    private static let cities = cityDatacenters.map { location(id: $0.id, name: $0.city, datacenter: $0) }

    /// A profile fronting the first `count` of `cityDatacenters`.
    private static func cityProfile(fronts count: Int, all: Bool = false) -> HydraProfile {
        HydraProfile(hydraId: "my-server", all: all, fronts: (1...count).map { id in
            HydraFront(datacenter: "dc-\(id)-wg.example.com", datacenterId: id,
                       entryIp: "203.0.113.5", entryPort: String(2000 + id))
        })
    }

    private static func datacenter(id: Int, city: String, nick: String, wgEndpoint: String) -> DatacenterModel {
        DatacenterModel(id: id, city: city, nick: nick, iata: "", status: 1, gps: "", tz: "", p2p: 1, isPremium: 0,
                        wgPubkey: "test-wg-key", wgEndpoint: wgEndpoint, ovpnX509: "", linkSpeed: 1000)
    }

    private static func location(id: Int, name: String, datacenter: DatacenterModel) -> LocationModel {
        LocationModel(id: id, name: name, countryCode: "", shortName: "", sortOrder: id, continent: "", datacenters: [datacenter])
    }

    /// The profile an import of the profile file `file` saves.
    private static func imported(_ file: String) -> HydraProfile? {
        (try? HydraProfileFile.parse(Data(file.utf8)))?.profile
    }

    private func writeTemporaryFile(_ contents: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("hydra-\(UUID().uuidString).json")
        try Data(contents.utf8).write(to: url)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: url)
        }
        return url
    }

    @MainActor
    private final class Fixture {
        let preferences = MockPreferences()
        let reconnector = RecordingHydraReconnector()
        let viewModel: ConnectionScreenViewModel

        init(stored: String? = nil,
             locations: [LocationModel]? = nil,
             serverProviding: (any ServerProviding)? = nil) {
            // A profile file is saved the way an import saves it; anything else as is.
            preferences.mockHydraProfile = stored.map { Self.savedOrRaw($0) }
            viewModel = ConnectionScreenViewModel(
                preferencesReading: StubPreferencesReading(),
                preferencesWriting: MockPreferencesWriting(),
                portMapProviding: StubPortMapProviding(),
                dnsSettingsManaging: StubDNSSettingsManaging(),
                hydraProfileStoring: HydraProfileStore(preferences: preferences, logger: MockLogger()),
                hydraReconnecting: reconnector,
                // By default the server list has the first front's datacenter.
                serverProviding: serverProviding ?? StubServerProviding(locations: locations ?? [ConnectionScreenHydraTests.canada]),
                logger: StubHydraLogStoring()
            )
        }

        private static func savedOrRaw(_ stored: String) -> String {
            ConnectionScreenHydraTests.imported(stored)?.savedJSON ?? stored
        }

        var hydraEntry: ConnectionsEntryType? {
            viewModel.entries.first {
                if case .hydraProfile = $0 { return true }
                return false
            }
        }

        var locationNames: [String] {
            guard case let .hydraProfile(_, locations) = hydraEntry else { return [] }
            return locations?.names ?? []
        }
    }
}

private final class RecordingHydraReconnector: HydraReconnecting, @unchecked Sendable {
    // @unchecked: tests await each change before reading.
    private(set) var changes: [(old: HydraProfile?, new: HydraProfile?)] = []

    func profileChanged(from old: HydraProfile?, to new: HydraProfile?) async {
        changes.append((old, new))
    }
}

/// A server list that can change while the screen is open.
private final class StubServerProviding: ServerProviding, @unchecked Sendable {
    // @unchecked: tests drive it from one task at a time.
    private(set) var locations: [LocationModel]
    private var continuations: [AsyncStream<[LocationModel]>.Continuation] = []

    init(locations: [LocationModel]) {
        self.locations = locations
    }

    var locationUpdates: AsyncStream<[LocationModel]> {
        AsyncStream { continuation in
            continuation.yield(locations)
            continuations.append(continuation)
        }
    }

    func send(_ value: [LocationModel]) {
        locations = value
        continuations.forEach { $0.yield(value) }
    }
}

private struct StubPortMapProviding: PortMapProviding {
    func getPorts(protocolType: String) -> [String]? { nil }
}

private struct StubDNSSettingsManaging: DNSSettingsManaging {
    func getDNSValue(from value: String,
                     completionDNS: @escaping @Sendable (DNSValue?) -> Void,
                     completion: @escaping @Sendable (Bool) -> Void) {}
}

private struct StubHydraLogStoring: LogStoring {
    func logI(_ tag: String, _ message: String) {}
    func logE(_ tag: String, _ message: String) {}
    func logD(_ tag: String, _ message: String) {}
    func getLogData() async throws -> String { "" }
    func getLogData(for _: LogExportPurpose) async throws -> String { "" }
    func clearLogs() async throws {}
}
