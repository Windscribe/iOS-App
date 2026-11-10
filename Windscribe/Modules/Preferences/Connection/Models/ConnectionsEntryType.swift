//
//  ConnectionsEntryType.swift
//  Windscribe
//
//  Created by Andre Fonseca on 26/05/2025.
//  Copyright © 2025 Windscribe. All rights reserved.
//

import UniformTypeIdentifiers

enum ConnectionsEntryType: MenuEntryHeaderType, Hashable {
    case networkOptions,
         antiCensorshipOptions,
         connectionMode(currentOption: String, options: [MenuOption],
                        protocolSelected: String, protocolOptions: [MenuOption],
                        portSelected: String, portOptions: [MenuOption]),
         alwaysOn(isSelected: Bool),
         connectedDns(currentOption: String, customValue: String, options: [MenuOption]),
         allowLan(isSelected: Bool),
         ipStack(
            selectedEgressOption: String, egressOptions: [MenuOption],
            selectedIngressOption: String, ingressOptions: [MenuOption]
         ),
         // Both are nil while no profile is loaded.
         hydraProfile(name: String?, locations: HydraLocationSummary?)

    var id: Int {
        switch self {
        case .networkOptions: 1
        case .connectionMode: 2
        case .alwaysOn: 3
        case .connectedDns: 4
        case .allowLan: 5
        case .antiCensorshipOptions: 6
        case .ipStack: 8
        case .hydraProfile: 9
        }
    }
    var title: String {
        switch self {
        case .networkOptions: TextsAsset.Connection.networkOptions
        case .antiCensorshipOptions: TextsAsset.Connection.antiCensorshipOptions
        case .connectionMode: TextsAsset.Connection.connectionMode
        case .alwaysOn: TextsAsset.Connection.killSwitch
        case .connectedDns: TextsAsset.Connection.connectedDNS
        case .allowLan: TextsAsset.Connection.allowLan
        case .ipStack: TextsAsset.Connection.ipStack
        case .hydraProfile: TextsAsset.Connection.hydraProfile
        }
    }
    var icon: String {
        switch self {
        case .networkOptions: ""
        case .antiCensorshipOptions: ""
        case .connectionMode: ImagesAsset.Connection.connectionMode
        case .alwaysOn: ImagesAsset.Connection.killSwitch
        case .connectedDns: ImagesAsset.Connection.connectedDNS
        case .allowLan: ImagesAsset.Connection.allowLan
        case .ipStack: ImagesAsset.Connection.preferredProtocol
        case .hydraProfile: ""
        }
    }
    var iconSize: CGFloat { defaultIconSize }
    var message: String? {
        switch self {
        case .networkOptions: nil
        case .antiCensorshipOptions: nil
        case .connectionMode: nil
        case .alwaysOn: TextsAsset.Connection.killSwitchDescription
        case .connectedDns: nil
        case .allowLan: nil
        case .ipStack: nil
        case .hydraProfile: nil
        }
    }
    var action: MenuEntryActionType? {
        switch self {
        case .networkOptions: .button(title: "", parentId: id)
        case let .connectionMode(currentOption, options, _, _, _, _): .multiple(currentOption: currentOption, options: options, parentId: id)
        case let .alwaysOn(isSelected): .toggle(isSelected: isSelected, parentId: id)
        case let .connectedDns(currentOption, _, options): .multiple(currentOption: currentOption, options: options, parentId: id)
        case let .allowLan(isSelected): .toggle(isSelected: isSelected, parentId: id)
        case .antiCensorshipOptions: .button(title: "", parentId: id)
        case .ipStack: .none(title: "", parentId: id)
        case .hydraProfile: nil
        }
    }
    var secondaryEntries: [MenuSecondaryEntryItem] {
        makeSecondaryEntries()
            .map {
                MenuSecondaryEntryItem(entry: $0, hasSeparator: $0.hasSeparator)
            }
    }

    func makeSecondaryEntries() -> [ConnectionSecondaryType] {
        switch self {
        case .networkOptions:
            return [.networkOptionsInfo]
        case let .connectionMode(currentOption, _, protocolSelected, protocolOptions, portSelected, portOptions):
            if currentOption == TextsAsset.General.manual {
                return [.connectionModeInfo,
                        .protocolMenu(currentOption: protocolSelected, options: protocolOptions),
                        .portMenu(currentOption: portSelected, options: portOptions)]
            }
            return [.connectionModeInfo]
        case let .connectedDns(currentOption, customValue, _):
            if currentOption == TextsAsset.General.custom {
                let value: String = customValue.isEmpty ? TextsAsset.Connection.connectedDNSValueFieldDescription : customValue
                return [.connectedDnsInfo,
                 .connectedDnsCustom(value: value)]
            } else {
                return [.connectedDnsInfo]
            }
        case .allowLan:
            return [.allowLanInfo]
        case .antiCensorshipOptions:
            return []
        case let .ipStack(selectedEgress, egressOptions, _, _):
            return [.ipStackInfo, .egressMenu(currentOption: selectedEgress, options: egressOptions)]
        case let .hydraProfile(name, locations):
            guard let name else {
                return [.hydraProfileInfo, .hydraProfileImport]
            }
            var rows: [ConnectionSecondaryType] = [.hydraProfileInfo, .hydraProfileName(name: name)]
            if let locations {
                rows += locations.names.enumerated().map { ConnectionSecondaryType.hydraProfileLocation(index: $0.offset, name: $0.element) }
                if let more = locations.more {
                    rows.append(.hydraProfileMoreLocations(text: more))
                }
                if let hint = locations.hint {
                    rows.append(.hydraProfileHint(text: hint))
                }
            }
            return rows + [.hydraProfileRemove]

        default:
            return []
        }
    }
}

enum ConnectionSecondaryEntryIDs: Int {
    case networkOptionsInfo = 100,
         connectionModeInfo,
         protocolMenu,
         portMenu,
         connectedDnsInfo,
         connectedDnsCustom,
         allowLanInfo,
         ipStackInfo,
         ipStackEgressMenu,
         ipStackIngressMenu,
         hydraProfileImport,
         hydraProfileName,
         hydraProfileRemove,
         hydraProfileMoreLocations,
         hydraProfileHint,
         hydraProfileInfo,
         // One id per location line from here on.
         hydraProfileLocation = 1000

    var id: Int { rawValue }
}

enum ConnectionSecondaryType: MenuEntryItemType, Hashable {
    case networkOptionsInfo,
         connectionModeInfo,
         protocolMenu(currentOption: String, options: [MenuOption]),
         portMenu(currentOption: String, options: [MenuOption]),
         connectedDnsInfo,
         connectedDnsCustom(value: String),
         allowLanInfo,
         ipStackInfo,
         egressMenu(currentOption: String, options: [MenuOption]),
         ingressMenu(currentOption: String, options: [MenuOption]),
         hydraProfileImport,
         hydraProfileName(name: String),
         hydraProfileLocation(index: Int, name: String),
         hydraProfileRemove,
         hydraProfileMoreLocations(text: String),
         hydraProfileHint(text: String),
         hydraProfileInfo

    var id: Int {
        switch self {
        case .networkOptionsInfo:
            ConnectionSecondaryEntryIDs.networkOptionsInfo.id
        case .connectionModeInfo:
            ConnectionSecondaryEntryIDs.connectionModeInfo.id
        case .protocolMenu:
            ConnectionSecondaryEntryIDs.protocolMenu.id
        case .portMenu:
            ConnectionSecondaryEntryIDs.portMenu.id
        case .connectedDnsInfo:
            ConnectionSecondaryEntryIDs.connectedDnsInfo.id
        case .connectedDnsCustom:
            ConnectionSecondaryEntryIDs.connectedDnsCustom.id
        case .allowLanInfo:
            ConnectionSecondaryEntryIDs.allowLanInfo.id
        case .ipStackInfo:
            ConnectionSecondaryEntryIDs.ipStackInfo.id
        case .egressMenu:
            ConnectionSecondaryEntryIDs.ipStackEgressMenu.id
        case .ingressMenu:
            ConnectionSecondaryEntryIDs.ipStackIngressMenu.id
        case .hydraProfileImport:
            ConnectionSecondaryEntryIDs.hydraProfileImport.id
        case .hydraProfileName:
            ConnectionSecondaryEntryIDs.hydraProfileName.id
        case let .hydraProfileLocation(index, _):
            ConnectionSecondaryEntryIDs.hydraProfileLocation.id + index
        case .hydraProfileRemove:
            ConnectionSecondaryEntryIDs.hydraProfileRemove.id
        case .hydraProfileMoreLocations:
            ConnectionSecondaryEntryIDs.hydraProfileMoreLocations.id
        case .hydraProfileHint:
            ConnectionSecondaryEntryIDs.hydraProfileHint.id
        case .hydraProfileInfo:
            ConnectionSecondaryEntryIDs.hydraProfileInfo.id
        }
    }
    var title: String {
        switch self {
        case .protocolMenu: TextsAsset.Connection.protocolType
        case .portMenu: TextsAsset.Connection.port
        case .egressMenu: TextsAsset.Connection.egress
        case .ingressMenu: TextsAsset.Connection.ingress
        case let .hydraProfileName(name): name
        case .hydraProfileRemove: TextsAsset.remove
        default: ""
        }
    }
    var icon: String { "" }
    var iconSize: CGFloat { defaultIconSize }
    var message: String? { nil }
    var hasSeparator: Bool {
        switch self {
        case .hydraProfileImport: true
        // A row with a title always gets a separator. The first location line gets one too, setting the locations
        // apart from the profile name above them.
        case let .hydraProfileLocation(index, _): index == 0
        default: false
        }
    }
    var action: MenuEntryActionType? {
        switch self {
        case .networkOptionsInfo:
                .infoLink(message: TextsAsset.Connection.networkOptionsDescription, parentId: id)
        case .connectionModeInfo:
                .infoLink(message: TextsAsset.Connection.connectionModeDescription, parentId: id)
        case let .protocolMenu(currentOption, options),
            let .portMenu(currentOption, options),
            let .egressMenu(currentOption, options),
            let .ingressMenu(currentOption, options):
                .multiple(currentOption: currentOption, options: options, parentId: id)
        case .connectedDnsInfo:
                .infoLink(message: TextsAsset.Connection.connectedDNSDescription, parentId: id)
        case let .connectedDnsCustom(value):
                .field(value: value, placeHolder: TextsAsset.Connection.connectedDNSValueFieldDescription, parentId: id)
        case .allowLanInfo:
                .infoLink(message: TextsAsset.Connection.allowLanDescription, parentId: id)
        case .ipStackInfo:
                .infoLink(message: TextsAsset.Connection.ipStackDescription, parentId: id)
        case .hydraProfileImport:
                .buttonFile(title: TextsAsset.Connection.hydraProfileImport, fileTypes: [.json], parentId: id)
        case .hydraProfileName:
                nil
        case .hydraProfileRemove:
                .button(title: "", parentId: id)
        // Location names stand out from the description, so the user sees which location to select.
        case let .hydraProfileLocation(_, name):
                .text(value: name, style: .prominent, parentId: id)
        case let .hydraProfileMoreLocations(text), let .hydraProfileHint(text):
                .text(value: text, style: .secondary, parentId: id)
        case .hydraProfileInfo:
                .infoLink(message: TextsAsset.Connection.hydraProfileDescription, parentId: id)
        }
    }
}

/// What the hydra profile row says about the locations a profile fronts.
struct HydraLocationSummary: Hashable, Sendable {
    /// At most this many locations are named; the rest are counted.
    static let maxListed = 3

    /// Drawn prominently: "All locations", or the first fronts' location names.
    let names: [String]
    /// "+N more locations" for the fronts not named, nil when every front is named.
    let more: String?
    /// Asks the user to select a listed location, or says a saved profile is not in use; nil for "All locations".
    let hint: String?
}

extension HydraLocationSummary {
    /// A front is named by the server list's name for its datacenter, so the profile's free-text label can't disguise
    /// it, or else by that label marked as not in the server list.
    init(profile: HydraProfile, datacenters: [DatacenterModel]) {
        guard !profile.all else {
            self.init(names: [TextsAsset.Connection.hydraProfileAllLocations], more: nil, hint: nil)
            return
        }
        let names = profile.fronts.prefix(Self.maxListed).map { front -> String in
            if let datacenter = datacenters.first(where: { front.matches(datacenterId: $0.id) }) {
                return "\(datacenter.city) \(datacenter.nick)".trimmingCharacters(in: .whitespaces)
            }
            return String(format: TextsAsset.Connection.hydraProfileLocationNotListed, front.displayLocation)
        }
        let unnamed = profile.fronts.count - names.count
        let more: String?
        switch unnamed {
        case 0:
            more = nil
        case 1:
            more = TextsAsset.Connection.hydraProfileOneMoreLocation
        default:
            more = String(format: TextsAsset.Connection.hydraProfileMoreLocations, unnamed)
        }
        let hint = profile.fronts.count == 1
            ? TextsAsset.Connection.hydraProfileSelectLocation
            : TextsAsset.Connection.hydraProfileSelectOneOfLocations
        self.init(names: names, more: more, hint: hint)
    }
}
