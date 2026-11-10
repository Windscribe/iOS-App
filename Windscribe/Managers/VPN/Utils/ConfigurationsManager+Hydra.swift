//
//  ConfigurationsManager+Hydra.swift
//  Windscribe
//
//  Copyright © 2026 Windscribe. All rights reserved.
//

import Foundation

/// The front a location's datacenter connects through.
struct HydraFronting {
    let front: HydraFront
    /// "City Nick", for messages.
    let locationName: String
}

/// How a connect request to a hydra-fronted location must go.
enum HydraConnectDecision: Equatable {
    /// No front names the location's datacenter: connect as requested.
    case unfronted
    /// Connect with WireGuard through the front, using `port` as the requested WireGuard port.
    case wireGuard(port: String)
    /// Do not connect.
    case refuse(VPNConfigurationErrors)
}

/// Fail-closed rules for hydra-fronted locations: such a location is only ever reached with WireGuard through its
/// front. Never another protocol or a server's own address, on any retry, failover or reconnect. The server is picked
/// as usual; hydra forwards the connection to one of the datacenter's servers.
extension ConfigurationsManager {
    /// The front for `datacenter`, matched by its id, or nil when no front names it.
    func hydraFront(for datacenter: DatacenterModel) -> HydraFront? {
        HydraProfileStore(preferences: preferences, logger: logger).loadProfile()?
            .front(forDatacenter: datacenter.id)
    }

    /// The front a regular server location connects through, or nil when the location is not fronted.
    /// Static IPs and custom configs are never fronted.
    func hydraFronting(locationID: String) -> HydraFronting? {
        guard locationsManager.getConnectionTargetType(id: locationID) == .server,
              let datacenter = try? locationsManager.getLocationDatacenter(from: locationID).1,
              let front = hydraFront(for: datacenter) else {
            return nil
        }
        let locationName = "\(datacenter.city) \(datacenter.nick)".trimmingCharacters(in: .whitespaces)
        return HydraFronting(front: front, locationName: locationName)
    }

    /// Decides how a connect request to `locationID` may go. In Auto mode a fronted location uses WireGuard whatever
    /// protocol was asked for; when the user set Manual mode to another protocol, the connect is refused (error b).
    func hydraConnectDecision(locationID: String, proto: String, port: String) -> HydraConnectDecision {
        guard let fronting = hydraFronting(locationID: locationID) else {
            return .unfronted
        }
        let wireGuard = VPNProtocolType.wireGuard.identifier
        if proto == wireGuard {
            return .wireGuard(port: port)
        }
        let manualProtocol: String? = preferences.getSelectedProtocolSync()
        if preferences.getConnectionModeSync() == Fields.Values.manual, (manualProtocol ?? wireGuard) != wireGuard {
            logger.logE("ConfigurationsManager", "Hydra front for \(fronting.front.datacenter) needs WireGuard; not connecting with \(proto)")
            return .refuse(.hydraNeedsWireGuard(location: fronting.locationName))
        }
        logger.logI("ConfigurationsManager", "Hydra front for \(fronting.front.datacenter): using WireGuard instead of \(proto)")
        return .wireGuard(port: DefaultValues.port)
    }

    /// For a fronted location, a tunnel that never came up through the entry ends the connect as `.hydraUnreachable`,
    /// and the app stays disconnected. Other failures keep their usual alerts: any retry they lead to is still forced
    /// through the front by `hydraConnectDecision`.
    func hydraFailClosed(_ error: Error, locationID: String) -> Error {
        guard ConfigurationsManager.isTunnelFailure(error) || (!failedServerHostnames.isEmpty && Self.isNoServerLeft(error)),
              let fronting = hydraFronting(locationID: locationID) else {
            return error
        }
        logger.logE("ConfigurationsManager", "Hydra entry \(fronting.front.redactedEntryEndpoint) for \(fronting.front.datacenter) failed; not connecting without it")
        return VPNConfigurationErrors.hydraUnreachable(entry: fronting.front.entryEndpoint)
    }

    /// Whether `error` says the tunnel itself failed, rather than the account, the API or the device's network.
    static func isTunnelFailure(_ error: Error) -> Bool {
        guard let error = error as? VPNConfigurationErrors else {
            return false
        }
        switch error {
        case .connectionTimeout, .connectivityTestFailed:
            return true
        case let .classified(failure):
            return failure.evidence.stage != .configuration && failure.reason.disposition == .protocolFailover
        default:
            return false
        }
    }

    /// Whether `error` says no server is left to try. After tunnel failures that means every server failed through the
    /// entry. WireGuard wraps it as a configuration failure; API errors are classified as registration failures instead.
    static func isNoServerLeft(_ error: Error) -> Bool {
        switch error as? VPNConfigurationErrors {
        case .noValidServerFound:
            return true
        case let .classified(failure):
            return failure.evidence.stage == .configuration && failure.reason == .wireGuardConfiguration
        default:
            return false
        }
    }
}

/// Whether a protocol the user picks may be used for the location they are connecting to.
protocol HydraProtocolChecking {
    /// The refusal for `proto` on the current connection target, or nil when it may be used.
    func hydraRefusal(forProtocol proto: String) -> VPNConfigurationErrors?
    /// How a connect to `locationID` with `proto` must go.
    func hydraConnectDecision(locationID: String, proto: String, port: String) -> HydraConnectDecision
    /// The hydra entry, `ip:port`, that `locationID` connects through, or nil when it isn't fronted.
    func hydraEntry(forLocationID locationID: String) -> String?
}

extension ConfigurationsManager: HydraProtocolChecking {
    /// A fronted location only works with WireGuard, so an explicit pick of another protocol is refused rather than
    /// turned into WireGuard: the user would otherwise connect with a protocol they didn't choose, without being told.
    func hydraRefusal(forProtocol proto: String) -> VPNConfigurationErrors? {
        guard proto != VPNProtocolType.wireGuard.identifier,
              let fronting = hydraFronting(locationID: locationsManager.getLastConnectionTarget()) else {
            return nil
        }
        logger.logE("ConfigurationsManager", "Hydra front for \(fronting.front.datacenter) needs WireGuard; not switching to \(proto)")
        return .hydraNeedsWireGuard(location: fronting.locationName)
    }

    func hydraEntry(forLocationID locationID: String) -> String? {
        hydraFronting(locationID: locationID)?.front.entryEndpoint
    }
}
