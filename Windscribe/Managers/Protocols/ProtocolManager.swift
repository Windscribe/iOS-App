//
//  ProtocolManager.swift
//  Windscribe
//
//  Created by Thomas on 14/10/2022.
//  Copyright © 2022 Windscribe. All rights reserved.
//

import Foundation
import NetworkExtension
import Swinject
import Combine

struct ProtocolConnectionRequest {
    let protocolPort: ProtocolPort
    let connectionType: ConnectionType
    let forceReconnect: Bool
}

protocol ProtocolManagerType {
    var goodProtocol: ProtocolPort? { get set }
    var resetGoodProtocolTime: Date? { get set }

    var currentProtocolSubject: CurrentValueSubject<ProtocolPort?, Never> { get }
    var connectionProtocolSubject: CurrentValueSubject<ProtocolConnectionRequest?, Never> { get }
    var showProtocolSwitchTrigger: PassthroughSubject<Void, Never> { get }
    var showAllProtocolsFailedTrigger: PassthroughSubject<Void, Never> { get }
    var showNoInternetBeforeFailoverTrigger: PassthroughSubject<Void, Never> { get }
    var showConnectionModeTriggeer: PassthroughSubject<Void, Never> { get }
    var disconnectConnectionTrigger: PassthroughSubject<Void, Never> { get }

    var displayProtocolsSubject: CurrentValueSubject<[DisplayProtocolPort], Never> { get }

    var failOverTimerCompletedSubject: PassthroughSubject<Void, Never> { get }

    func refreshProtocols(shouldReset: Bool, shouldReconnect: Bool) async
    func refreshProtocolsForLocationChange() async
    func getRefreshedProtocols() async -> [DisplayProtocolPort]
    func getDisplayProtocols() async -> [DisplayProtocolPort]
    func getNextProtocol() async -> ProtocolPort
    func getProtocol() -> ProtocolPort
    func onProtocolFail() async
    func onUserSelectProtocol(proto: ProtocolPort, connectionType: ConnectionType)
    func useProtocol(named protocolName: String)
    func resetGoodProtocol()
    func onConnectStateChange(state: NEVPNStatus)
    func saveCurrentWifiNetworks()
    func cancelFailoverTimer()
    func stopFailoverCountdown()
}

class ProtocolManager: ProtocolManagerType {
    private let logger: FileLogger
    private var cancellables = Set<AnyCancellable>()
    private let connectivity: ConnectivityManager
    private let customConfigRepository: CustomConfigRepository
    private let securedNetwork: WifiNetworkRepository
    private let preferences: Preferences
    private let locationManager: LocationsManager
    private let vpnStateRepository: VPNStateRepository
    private let portMapRepository: PortMapRepository
    private let wifiManager: WifiManager

    private let defaultCountdownTime = 10
    private var countdownTimer: DispatchSourceTimer?
    private var countdownSeconds: Int = 10

    // MARK: - Properties

    /// Default protocol
    let defaultProtocol = ProtocolPort(VPNProtocolType.wireGuard.identifier, DefaultValues.port)
    /// Provides concurrent access to protocol list.
    private let accessQueue = DispatchQueue(label: "protocolManagerAccessQueve", attributes: .concurrent)
    /// List of Protocols in ordered by priority
    private(set) var protocolsToConnectList: [DisplayProtocolPort] = [] {
        didSet {
            displayProtocolsSubject.send(protocolsToConnectList)
        }
    }
    /// App selected this protocol automatcally or user selected it
    private var userSelected: ProtocolPort?
    /// Last successful protocol
    var goodProtocol: ProtocolPort?
    var resetGoodProtocolTime: Date?
    var failoverNetworkName: NetworkType = .none
    var manualProtocol: String = DefaultValues.protocol
    var manualPort: String = DefaultValues.port
    var connectionMode = DefaultValues.connectionMode

    let currentProtocolSubject = CurrentValueSubject<ProtocolPort?, Never>(nil)
    let connectionProtocolSubject = CurrentValueSubject<ProtocolConnectionRequest?, Never>(nil)
    let displayProtocolsSubject = CurrentValueSubject<[DisplayProtocolPort], Never>([])
    let showProtocolSwitchTrigger = PassthroughSubject<Void, Never>()
    let showAllProtocolsFailedTrigger = PassthroughSubject<Void, Never>()
    let showNoInternetBeforeFailoverTrigger = PassthroughSubject<Void, Never>()
    let showConnectionModeTriggeer = PassthroughSubject<Void, Never>()
    let disconnectConnectionTrigger = PassthroughSubject<Void, Never>()

    let failOverTimerCompletedSubject = PassthroughSubject<Void, Never>()

    init(logger: FileLogger,
         connectivity: ConnectivityManager,
         preferences: Preferences,
         securedNetwork: WifiNetworkRepository,
         customConfigRepository: CustomConfigRepository,
         locationManager: LocationsManager,
         portMapRepository: PortMapRepository,
         vpnStateRepository: VPNStateRepository,
         wifiManager: WifiManager) {
        self.logger = logger
        self.connectivity = connectivity
        self.preferences = preferences
        self.securedNetwork = securedNetwork
        self.customConfigRepository = customConfigRepository
        self.locationManager = locationManager
        self.vpnStateRepository = vpnStateRepository
        self.portMapRepository = portMapRepository
        self.wifiManager = wifiManager

        logger.logI("ProtocolManager", "Starting connection manager.")
        bindData()
        Task {
            await refreshProtocols(shouldReset: true, shouldReconnect: false)
        }
    }

    func bindData() {
        preferences.getConnectionMode()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] mode in
                guard let self = self else { return }
                self.connectionMode = mode ?? DefaultValues.connectionMode

                self.logger.logI("ProtocolManager", "updateConnectionMode for getNextProtocol")
                Task {
                    await self.refreshProtocols(shouldReset: true,
                                                shouldReconnect: false)
                }
            }
            .store(in: &cancellables)

        preferences.getSelectedProtocol()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] preferredProtocol in
                guard let self = self else { return }
                self.manualProtocol = preferredProtocol ?? DefaultValues.protocol

                self.logger.logI("ProtocolManager", "updateProtocol for getNextProtocol")
                Task {
                    await self.refreshProtocols(shouldReset: true,
                                                shouldReconnect: false)
                }
            }
            .store(in: &cancellables)

        preferences.getSelectedPort()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] preferredPort in
                guard let self = self else { return }
                self.manualPort = preferredPort ?? DefaultValues.port
                Task {
                    self.logger.logI("ProtocolManager", "updatePort for getNextProtocol")
                    await self.refreshProtocols(shouldReset: true, shouldReconnect: false)
                }
            }
            .store(in: &cancellables)

        connectivity.network
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { [weak self] completion in
                if case let .failure(error) = completion {
                    self?.logger.logE("ProtocolManager", "Connectivity Network error: \(error)")
                }
            }, receiveValue: { [weak self] network in
                Task { @MainActor in
                    guard let self = self else { return }
                    self.logger.logI("ProtocolManager", "RefreshProtocols for Connectivity Networks : \(network)")
                    guard self.canRefresh() else { return }
                    await self.refreshProtocols(shouldReset: false, shouldReconnect: false)
                }
            })
            .store(in: &cancellables)

        securedNetwork.networks
            .receive(on: DispatchQueue.main)
            .sink(receiveCompletion: { [weak self] completion in
                if case let .failure(error) = completion {
                    self?.logger.logE("ProtocolManager", "SecuredNetworks Network error: \(error)")
                }
            }, receiveValue: { [weak self] network in
                Task { @MainActor in
                    self?.logger.logI("ProtocolManager", "RefreshProtocols for Secured Networks : \(network)")
                    await self?.refreshProtocols(shouldReset: false, shouldReconnect: false)
                }
            })
            .store(in: &cancellables)
    }

    // MARK: - Actions

    /// reloads the protocols
    /// change their priority based on user settings.
    /// append port
    /// Priority order [Connected, User selected, Preferred, Manual, Good, Failed]
    ///
    @MainActor
    func refreshProtocols(shouldReset: Bool, shouldReconnect: Bool) async {
        await refreshProtocols(shouldReset: shouldReset, shouldReconnect: shouldReconnect, isFromFailover: false)
    }

    @MainActor
    func refreshProtocolsForLocationChange() async {
        await refreshProtocols(
            shouldReset: true,
            shouldReconnect: true,
            isFromFailover: false,
            forceReconnect: true
        )
    }

    @MainActor
    func refreshProtocols(
        shouldReset: Bool,
        shouldReconnect: Bool,
        isFromFailover: Bool,
        forceReconnect: Bool = false
    ) async {
        if failoverNetworkName != .none && failoverNetworkName != connectivity.getNetwork().networkType {
            logger.logI("ProtocolManager", "Network failover, reseting all protocols, network name: \(failoverNetworkName)")
            goodProtocol = nil
            userSelected = nil
            protocolsToConnectList.removeAll()
            getProtocolList()
        }
        failoverNetworkName = connectivity.getNetwork().networkType
        if shouldReset {
            logger.logI("ProtocolManager", "Should reset selected, reseting all protocols")
            getProtocolList()
            userSelected = nil
        }
        // Save all failed protocols
        let failedProtocols = protocolsToConnectList.filter { list in list.viewType == .fail }
        // Reset all protocol type to normal
        protocolsToConnectList.first { displayPortAndProtocol in
            displayPortAndProtocol.viewType == .connected
        }?.viewType = .normal

        if let goodProtocol = goodProtocol {
            appendPort(proto: goodProtocol.protocolName, port: goodProtocol.portName)
            setPriority(proto: goodProtocol.protocolName, type: .normal)
        }

        if preferences.getConnectionModeSync() == Fields.Values.manual {
            logger.logI("ProtocolManager", "Manual protocol : \(manualProtocol)")
            appendPort(proto: manualProtocol, port: manualPort)
            setPriority(proto: manualProtocol, type: .normal)
        }

        wifiManager.saveCurrentWifiNetworks()
        if let currentNetwork = securedNetwork.getCurrentNetwork(), currentNetwork.preferredProtocolStatus == true {
            let preferredProto = currentNetwork.preferredProtocol
            let preferredPort = currentNetwork.preferredPort
            appendPort(proto: preferredProto, port: preferredPort)
            setPriority(proto: preferredProto, type: .normal)
        }

        if let userSelected = userSelected {
            appendPort(proto: userSelected.protocolName, port: userSelected.portName)
            setPriority(proto: userSelected.protocolName, type: .normal)
        }

        for displayProtocol in failedProtocols {
            logger.logI("ProtocolManager", "Failed: \(displayProtocol.protocolPort.protocolName)")
            setPriority(proto: displayProtocol.protocolPort.protocolName, type: .fail)
        }

        let locationId = locationManager.getLastConnectionTarget()
        let customId = locationManager.getCustomId(location: locationId)
        if let connectionTargetType = locationManager.getConnectionTargetType(),
           connectionTargetType == .custom,
           let config = customConfigRepository.getCustomConfig(fileId: String(customId)) {
            let protocolName = config.protocolType
            appendPort(proto: protocolName, port: config.port)
            setPriority(proto: protocolName, type: .normal)
        }

        // Check if VPN is currently connected and mark the connected protocol
        let isVPNConnected = vpnStateRepository.isConnected()

        if !isFromFailover, !shouldReconnect,
           let info = vpnStateRepository.vpnInfo.value, info.status == .connected {
            // vpnInfo is populated with connection details
            appendPort(proto: info.selectedProtocol, port: info.selectedPort)
            setPriority(proto: info.selectedProtocol, type: .connected)
        } else if !isFromFailover && isVPNConnected {
            // VPN is connected but vpnInfo not populated yet (e.g., app restart)
            // Mark the first protocol as connected
            protocolsToConnectList.first?.viewType = .connected
        } else {
            // Not connected - mark first as next up
            protocolsToConnectList.first?.viewType = .nextUp(countdown: -1)
        }
        let log = "Protocols to connect List: " + protocolsToConnectList.map { "\($0.protocolPort.protocolName) \($0.protocolPort.portName) \($0.viewType)"}.joined(separator: ", ")
        logger.logI("ProtocolManager", log)

        let firstProtocol = getFirstProtocol()
        displayProtocolsSubject.send(protocolsToConnectList)
        currentProtocolSubject.send(firstProtocol)
        connectionProtocolSubject.send(
            shouldReconnect
                ? ProtocolConnectionRequest(
                    protocolPort: firstProtocol,
                    connectionType: .user,
                    forceReconnect: forceReconnect
                )
                : nil
        )
    }

    func getRefreshedProtocols() async -> [DisplayProtocolPort] {
        logger.logI("ProtocolManager", "RefreshProtocols for getRefreshedProtocols")
        await refreshProtocols(shouldReset: false, shouldReconnect: false)
        return protocolsToConnectList
    }

    func getDisplayProtocols() async -> [DisplayProtocolPort] {
        return protocolsToConnectList
    }

    private var called = false

    func getNextProtocol() async -> ProtocolPort {
        logger.logI("ProtocolManager", "RefreshProtocols for getNextProtocol")
        await refreshProtocols(shouldReset: false, shouldReconnect: false)
        return self.getFirstProtocol()
    }

    func getProtocol() -> ProtocolPort {
        getFirstProtocol()
    }

    /// Next protocol to connect.
    private func getFirstProtocol() -> ProtocolPort {
        accessQueue.sync {
            protocolsToConnectList.first.map { displayPort in
                displayPort.protocolPort
            } ?? defaultProtocol
        }
    }

    /// VPN state changed.
    func onConnectStateChange(state: NEVPNStatus) {
        accessQueue.async { [self] in
            userSelected = nil
            logger.logI("ProtocolManager", "Connection state changed to \(state).")
            if state == .connected {
                // Mark the first protocol (the one we're connecting to) as connected
                protocolsToConnectList.first?.viewType = .connected
                // Reset any other nextUp protocols back to normal
                protocolsToConnectList.dropFirst().filter { $0.viewType.isNextup }.forEach { $0.viewType = .normal }
            }
            if state == .disconnected {
                protocolsToConnectList.filter { $0.viewType.isNextup }.forEach { $0.viewType = .normal }
                protocolsToConnectList.first { $0.viewType == .connected
                }?.viewType = .normal
            }
        }
    }

    /// User/App selected this protocol to connect.
    func onUserSelectProtocol(proto: ProtocolPort, connectionType: ConnectionType) {
        logger.logI("ProtocolManager", "User selected \(proto) to connect.")
        stopCountdownTimer()
        userSelected = proto
        setPriority(proto: proto.protocolName)
        let firstProtocol = getFirstProtocol()
        currentProtocolSubject.send(firstProtocol)
        connectionProtocolSubject.send(
            ProtocolConnectionRequest(
                protocolPort: firstProtocol,
                connectionType: connectionType,
                forceReconnect: false
            )
        )
    }

    /// The app's pick was turned into `protocolName` (a hydra-fronted location connects with WireGuard only): make it the
    /// current protocol, so the header, the list and the preferred-protocol prompt show it, without another connect.
    func useProtocol(named protocolName: String) {
        logger.logI("ProtocolManager", "Using \(protocolName) for this connection.")
        setPriority(proto: protocolName)
        currentProtocolSubject.send(getFirstProtocol())
    }

    /// Resetting good Protocol after 12 hours(43200 seconds).
    @objc func resetGoodProtocol() {
        if goodProtocol != nil {
            let diff = Date().timeIntervalSince(resetGoodProtocolTime ?? Date())
            if diff >= 43200 {
                logger.logI("ProtocolManager", "Resetting good Protocol after 12 hours.")
                Task { @MainActor in
                    await reset()
                }
            }
        }
    }

    /// Current protocol failed to connect, lower its priority.
    func onProtocolFail() async {
        userSelected = nil
        let failedProtocol = await getNextProtocol()
        logger.logI("ProtocolManager", "\(failedProtocol.protocolName) failed to connect.")
        setPriority(proto: failedProtocol.protocolName, type: .fail)

        let preferredProtocolStatus = securedNetwork.getCurrentNetwork()?.preferredProtocolStatus
        if preferredProtocolStatus == true {
            // If the Network has a preferred protocol do not show Protocol Switch View
            return
        }

        let connectionMode = preferences.getConnectionModeSync()
        // Check Manual mode FIRST - always show warning regardless of preferred protocol
        guard Fields.Values.manual != connectionMode else {
            // The connection failed while user on Manual mode, show message to change to Auto mode
            showConnectionModeTriggeer.send(())
            return
        }

        let remainingProtocols = protocolsToConnectList.filter({ $0.viewType != .fail}).count
        if remainingProtocols <= 0 {
            logger.logI("ProtocolManager", "No more protocol left to connect.")
            await reset()
            showAllProtocolsFailedTrigger.send(())
        } else {
            logger.logI("ProtocolManager", "RefreshProtocols for onProtocolFail")
            await refreshProtocols(shouldReset: false, shouldReconnect: false, isFromFailover: true)

            //If allow lan on + IKEv2 Connectivity takes bit to go from requiresVPN > connected.
            try? await connectivity.awaitNetwork(maxTime: 1.0)
            let hasInternet = connectivity.internetConnectionAvailable()
            // Check internet connectivity before starting failover countdown
            if !hasInternet {
                logger.logI("ProtocolManager", "No internet connection detected - showing no internet alert instead of protocol failover")
                showNoInternetBeforeFailoverTrigger.send(())
            } else {
                logger.logI("ProtocolManager", "Internet connection available - proceeding with protocol failover")
                startCountdownTimer()
            }
        }
        currentProtocolSubject.send(getFirstProtocol())
    }

    func saveCurrentWifiNetworks() {
        wifiManager.saveCurrentWifiNetworks()
    }

    // MARK: - Helper

    private func getAppSupportedProtocol() -> [String] {
        return TextsAsset.General.protocols
    }

    private func reset() async {
        userSelected = nil
        goodProtocol = nil
        protocolsToConnectList.removeAll()
        logger.logI("ProtocolManager", "RefreshProtocols for reset")
        await refreshProtocols(shouldReset: true, shouldReconnect: false)
        return
    }

    private func setPriority(proto: String, type: ProtocolViewType = .normal) {
        accessQueue.sync {
            var copy = protocolsToConnectList
            if let index = copy.firstIndex(where: { displayPortAndProtocol in
                displayPortAndProtocol.protocolPort.protocolName == proto
            }) {
                let item = copy[index]
                item.viewType = type
                copy.remove(at: index)
                switch type {
                case .connected, .normal, .nextUp:
                    copy.insert(item, at: 0)
                default:
                    copy.append(item)
                }
            }
            protocolsToConnectList = copy
        }
    }

    private func canRefresh() -> Bool {
        if vpnStateRepository.isConnected() {
            if protocolsToConnectList.contains(where: { $0.viewType == .fail }),
            let currentProtocol = protocolsToConnectList.first,
               case .nextUp(countdown: let countdown) = currentProtocol.viewType,
               countdown != -1 {
                // This means new vpn connection failed, but the previous one is still connected, do not refresh
                return false
            }
        }
        return true
    }

    private func appendPort(proto: String, port: String) {
        protocolsToConnectList.first { $0.protocolPort.protocolName == proto }?.protocolPort.portName = port
    }

    /// Protocol list in app preferred order.
    private func getProtocolList() {
        if portMapRepository.currentPortMaps.isEmpty {
            protocolsToConnectList = [
                DisplayProtocolPort(protocolPort: ProtocolPort("WireGuard", "443"), viewType: .normal),
                DisplayProtocolPort(protocolPort: ProtocolPort("IKEv2", "500"), viewType: .normal),
                DisplayProtocolPort(protocolPort: ProtocolPort("UDP", "443"), viewType: .normal),
                DisplayProtocolPort(protocolPort: ProtocolPort("TCP", "443"), viewType: .normal),
                DisplayProtocolPort(protocolPort: ProtocolPort("Stealth", "443"), viewType: .normal),
                DisplayProtocolPort(protocolPort: ProtocolPort("WStunnel", "443"), viewType: .normal)
            ]
            return
        }
        let listProtocol = getAppSupportedProtocol()
        var lstConnection: [ProtocolPort] = []
        for protocolName in listProtocol {
            if let lstPort = portMapRepository.getPorts(protocolType: protocolName),
               let firstPort = lstPort.first {
                lstConnection.append((protocolName, firstPort))
            }
        }
        protocolsToConnectList = lstConnection.map { DisplayProtocolPort(protocolPort: $0, viewType: .normal) }
    }
}

// MARK: Countdown Timer Management
extension ProtocolManager {
    /// Starts the automatic failover countdown timer (10 seconds default)
    /// This is used in failure mode to automatically try the next protocol
    private func startCountdownTimer() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let proto = self.protocolsToConnectList.first(where: \.viewType.isNextup) else {
                return
            }

            self.countdownSeconds = self.defaultCountdownTime
            self.setPriority(proto: proto.protocolPort.protocolName,
                             type: .nextUp(countdown: self.countdownSeconds))

            // Cancel existing timer
            self.countdownTimer?.cancel()
            self.countdownTimer = nil

            // Start the new timer
            self.countdownTimer = DispatchSource.makeTimerSource(queue: DispatchQueue.main)
            self.countdownTimer?.schedule(deadline: .now() + 1.0, repeating: 1.0)
            self.countdownTimer?.setEventHandler { [weak self] in
                self?.updateCountdown()
            }
            self.countdownTimer?.resume()

            // Trigger subjects
            self.showProtocolSwitchTrigger.send(())
        }
    }

    private func updateCountdown() {
        guard let proto = self.protocolsToConnectList.first(where: \.viewType.isNextup) else {
            stopCountdownTimer()
            return
        }
        guard self.protocolsToConnectList.filter({ $0.viewType == .connected }).isEmpty else {
            self.setPriority(proto: proto.protocolPort.protocolName,type: .normal)
            stopCountdownTimer()
            return
        }

        countdownSeconds -= 1

        self.setPriority(proto: proto.protocolPort.protocolName,
                         type: .nextUp(countdown: self.countdownSeconds))

        if countdownSeconds <= 0 {
            logger.logI("ProtocolManager", "Countdown completed - triggering protocol switch")
            stopCountdownTimer()
            countdownCompleted()
        }
    }

    private func stopCountdownTimer() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            self.countdownTimer?.cancel()
            self.countdownTimer = nil
            failOverTimerCompletedSubject.send()
        }
    }

    private func countdownCompleted() {
        Task {
            guard let nextUpProtocol = await getRefreshedProtocols().first(where: { $0.viewType.isNextup }) else {
                logger.logI("ProtocolManager", "Countdown completed but no nextUp protocol found")
                return
            }

            if !vpnStateRepository.isConnected() {
                logger.logI("ProtocolManager",
                            "Countdown completed - auto selecting: \(nextUpProtocol.protocolPort)")
                onUserSelectProtocol(proto: nextUpProtocol.protocolPort, connectionType: .failover)
            }
        }
    }

    /// Cancels the failover countdown timer when user dismisses the protocol switch screen
    /// This prevents automatic protocol switching after user has dismissed the dialog
    func cancelFailoverTimer() {
        logger.logI("ProtocolManager", "Failover timer cancelled by user - stopping countdown")

        // Reset any nextUp protocols back to normal state
        if let nextUpProtocol = protocolsToConnectList.first(where: { $0.viewType.isNextup }) {
            setPriority(proto: nextUpProtocol.protocolPort.protocolName, type: .normal)
        }

        // Stop the timer
        stopCountdownTimer()
    }

    /// Stops a running failover countdown without changing protocol priority, so a connection
    /// the user started can't be replaced when the countdown ends.
    func stopFailoverCountdown() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.countdownTimer != nil else { return }
            self.logger.logI("ProtocolManager", "User started a connection - stopping failover countdown")
            self.stopCountdownTimer()
        }
    }
}
