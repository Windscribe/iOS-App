//
//  APIManagerImpl.swift
//  Windscribe
//
//  Created by Ginder Singh on 2023-12-21.
//  Copyright © 2023 Windscribe. All rights reserved.
//

import Foundation
import Swinject

class APIManagerImpl: APIManager {
    // MARK: - Properties

    let apiUtil: APIUtilService
    let preferences: Preferences
    let deviceAttesting: any DeviceAttesting
    let tunnelTest: any TunnelTesting
    private let logger: FileLogger

    var api: WSNetServerAPIType
    var bridgeApi: WSNetBridgeAPIType
    private var _userSessionRepository: UserSessionRepository?
    var userSessionRepository: UserSessionRepository? {
        get {
            if _userSessionRepository == nil {
                _userSessionRepository = Assembler.resolve(UserSessionRepository.self)
            }
            return _userSessionRepository
        }
        set {
            _userSessionRepository = newValue
        }
    }

    // MARK: - Initialization

    init(api: WSNetServerAPIType,
         bridgeApi: WSNetBridgeAPIType,
         logger: FileLogger,
         apiUtil: APIUtilService,
         preferences: Preferences,
         deviceAttesting: any DeviceAttesting,
         tunnelTest: any TunnelTesting = WSNetTunnelTestRunner()) {
        self.api = api
        self.bridgeApi = bridgeApi
        self.logger = logger
        self.apiUtil = apiUtil
        self.preferences = preferences
        self.deviceAttesting = deviceAttesting
        self.tunnelTest = tunnelTest
    }
}
