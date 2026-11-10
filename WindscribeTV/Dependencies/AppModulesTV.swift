//
//  AppModulesTV.swift
//  WindscribeTV
//
//  Created by Bushra Sagir on 08/07/24.
//  Copyright © 2024 Windscribe. All rights reserved.
//

import Foundation
import NetworkExtension
import RealmSwift
import Swinject
import UIKit

typealias LocationsManagerType = LocationsManager

// MARK: - TV Manager Overrides

class TVManagerOverrides: Assembly {
    func assemble(container: Swinject.Container) {
        container.register(WindowSetupService.self) { r in
            TVWindowSetupServiceImpl(
                preferences: r.resolve(Preferences.self)!)
        }.inObjectScope(.container)
    }
}

// MARK: - ViewModels

class TVViewModels: Assembly {
    func assemble(container: Swinject.Container) {
        container.register(PrivacyStateManaging.self) { r in
            PrivacyStateManager(logger: r.resolve(FileLogger.self)!)
        }.inObjectScope(.container)

        container.register(LoginViewModel.self) { r in
            LoginViewModelImpl(apiCallManager: r.resolve(APIManager.self)!, userSessionRepository: r.resolve(UserSessionRepository.self)!,
                               sessionManager: r.resolve(SessionManager.self)!,
                               connectivity: r.resolve(ConnectivityManager.self)!,
                               preferences: r.resolve(Preferences.self)!,
                               emergencyConnectRepository: r.resolve(EmergencyRepository.self)!,
                               userDataRepository: r.resolve(UserDataRepository.self)!,
                               vpnManager: r.resolve(VPNManager.self)!,
                               protocolManager: r.resolve(ProtocolManagerType.self)!,
                               latencyRepository: r.resolve(LatencyRepository.self)!,
                               logger: r.resolve(FileLogger.self)!,
                               lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!,
                               wifiManager: r.resolve(WifiManager.self)!)
        }.inObjectScope(.transient)
        container.register(WelcomeViewModel.self) { r in
            WelcomeViewModelImpl(userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                 sessionManager: r.resolve(SessionManager.self)!,
                                 keyChainDatabase: r.resolve(KeyChainDatabase.self)!,
                                 userDataRepository: r.resolve(UserDataRepository.self)!,
                                 apiManager: r.resolve(APIManager.self)!,
                                 preferences: r.resolve(Preferences.self)!,
                                 vpnStateRepository: r.resolve(VPNStateRepository.self)!,
                                 logger: r.resolve(FileLogger.self)!)
        }.inObjectScope(.transient)
        container.register(SignUpViewModel.self) { r in
            SignUpViewModelImpl(apiCallManager: r.resolve(APIManager.self)!,
                                userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                sessionManager: r.resolve(SessionManager.self)!,
                                userDataRepository: r.resolve(UserDataRepository.self)!,
                                preferences: r.resolve(Preferences.self)!,
                                connectivity: r.resolve(ConnectivityManager.self)!,
                                vpnManager: r.resolve(VPNManager.self)!,
                                protocolManager: r.resolve(ProtocolManagerType.self)!,
                                latencyRepository: r.resolve(LatencyRepository.self)!,
                                emergencyConnectRepository: r.resolve(EmergencyRepository.self)!,
                                logger: r.resolve(FileLogger.self)!,
                                lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!)
        }.inObjectScope(.transient)
        container.register(GeneralViewModelType.self) { r in
            GeneralViewModel(preferences: r.resolve(Preferences.self)!, lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!, languageManager: r.resolve(LanguageManager.self)!, pushNotificationManager: r.resolve(PushNotificationManager.self)!)
        }.inObjectScope(.transient)
        container.register(GeneralViewModelType.self) { r in
            GeneralViewModel(preferences: r.resolve(Preferences.self)!, lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!, languageManager: r.resolve(LanguageManager.self)!, pushNotificationManager: r.resolve(PushNotificationManager.self)!)
        }.inObjectScope(.transient)
        container.register(AccountViewModelType.self) { r in
            AccountViewModel(apiCallManager: r.resolve(APIManager.self)!,
                             alertManager: r.resolve(AlertManager.self)!,
                             lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!,
                             sessionManager: r.resolve(SessionManager.self)!,
                             logger: r.resolve(FileLogger.self)!,
                             languageManager: r.resolve(LanguageManager.self)!,
                             userSessionRepository: r.resolve(UserSessionRepository.self)!)
        }.inObjectScope(.transient)
        container.register(ConnectionsViewModelType.self) { r in
            ConnectionsViewModel(preferences: r.resolve(Preferences.self)!,
                                 lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!,
                                 portMapRepository: r.resolve(PortMapRepository.self)!,
                                 connectivity: r.resolve(ConnectivityManager.self)!,
                                 networkRepository: r.resolve(WifiNetworkRepository.self)!,
                                 languageManager: r.resolve(LanguageManager.self)!,
                                 protocolManager: r.resolve(ProtocolManagerType.self)!,
                                 dnsSettingsManager: r.resolve(DNSSettingsManagerType.self)!)
        }.inObjectScope(.transient)
        container.register(ViewLogViewModel.self) { r in
            ViewLogViewModelImpl(logger: r.resolve(FileLogger.self)!, lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!)
        }.inObjectScope(.transient)
        container.register(UpgradeViewModel.self) { r in
            UpgradeViewModelImpl(alertManager: r.resolve(AlertManager.self)!,
                                 apiManager: r.resolve(APIManager.self)!,
                                 sessionManager: r.resolve(SessionManager.self)!,
                                 userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                 preferences: r.resolve(Preferences.self)!,
                                 inAppManager: r.resolve(InAppPurchaseManager.self)!,
                                 pushNotificationManager: r.resolve(PushNotificationManager.self)!,
                                 mobilePlanRepository: r.resolve(MobilePlanRepository.self)!,
                                 logger: r.resolve(FileLogger.self)!,
                                 lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!,
                                 receiptVerificationService: r.resolve(ReceiptVerificationService.self)!)
        }.inObjectScope(.transient)
        container.register(ConnectionViewModelType.self) { r in
            ConnectionViewModel(logger: r.resolve(FileLogger.self)!,
                                apiManager: r.resolve(APIManager.self)!,
                                vpnManager: r.resolve(VPNManager.self)!,
                                vpnStateRepository: r.resolve(VPNStateRepository.self)!,
                                locationsManager: r.resolve(LocationsManagerType.self)!,
                                protocolManager: r.resolve(ProtocolManagerType.self)!,
                                preferences: r.resolve(Preferences.self)!,
                                connectivity: r.resolve(ConnectivityManager.self)!,
                                wifiManager: r.resolve(WifiManager.self)!,
                                wifiNetworkRepository: r.resolve(WifiNetworkRepository.self)!,
                                credentialsRepository: r.resolve(CredentialsRepository.self)!,
                                ipRepository: r.resolve(IPRepository.self)!,
                                customSoundPlaybackManager: r.resolve(CustomSoundPlaybackManaging.self)!,
                                privacyStateManager: r.resolve(PrivacyStateManaging.self)!,
                                sessionManager: r.resolve(SessionManager.self)!,
                                userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                locationListRepository: r.resolve(LocationListRepository.self)!,
                                hydraProtocolChecking: r.resolve(ConfigurationsManager.self)!)
        }.inObjectScope(.transient)
        container.register(MainViewModel.self) { r in
            MainViewModelImpl(vpnManager: r.resolve(VPNManager.self)!,
                              logger: r.resolve(FileLogger.self)!,
                              locationListRepository: r.resolve(LocationListRepository.self)!,
                              portMapRepo: r.resolve(PortMapRepository.self)!,
                              staticIpRepository: r.resolve(StaticIpRepository.self)!,
                              preferences: r.resolve(Preferences.self)!,
                              latencyRepo: r.resolve(LatencyRepository.self)!,
                              lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!,
                              pushNotificationsManager: r.resolve(PushNotificationManager.self)!,
                              notificationsRepo: r.resolve(NotificationRepository.self)!,
                              credentialsRepository: r.resolve(CredentialsRepository.self)!,
                              connectivity: r.resolve(ConnectivityManager.self)!,
                              lifecycleManager: r.resolve(LifecycleManagerType.self)!,
                              locationsManager: r.resolve(LocationsManagerType.self)!,
                              protocolManager: r.resolve(ProtocolManagerType.self)!,
                              hapticFeedbackManager: r.resolve(HapticFeedbackManager.self)!,
                              userSessionRepository: r.resolve(UserSessionRepository.self)!,
                              wifiNetworkRepository: r.resolve(WifiNetworkRepository.self)!,
                              sessionManager: r.resolve(SessionManager.self)!,
                              customConfigRepository: r.resolve(CustomConfigRepository.self)!,
                              alertManager: r.resolve(AlertManager.self)!,
                              wifiManager: r.resolve(WifiManager.self)!,
                              checkUpdateRepository: r.resolve(CheckUpdateRepository.self)!)
        }.inObjectScope(.transient)
        container.register(LatencyViewModel.self) { r in
            LatencyViewModelImpl(latencyRepo: r.resolve(LatencyRepository.self)!, locationListRepository: r.resolve(LocationListRepository.self)!, staticIpRepository: r.resolve(StaticIpRepository.self)!)
        }.inObjectScope(.transient)

        container.register(BasePopupViewModelType.self) { _ in
            BasePopupViewModel()
        }.inObjectScope(.transient)

        container.register(RateUsPopupModelType.self) { r in
            RateUsPopupModel(preferences: r.resolve(Preferences.self)!)
        }.inObjectScope(.transient)

        container.register(EnterEmailViewModel.self) { r in
            EnterEmailViewModelImpl(userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                    alertManager: r.resolve(AlertManager.self)!,
                                    lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!,
                                    apiManager: r.resolve(APIManager.self)!)
        }.inObjectScope(.transient)

        container.register(ConfirmEmailViewModel.self) { r in
            ConfirmEmailViewModelImpl(alertManager: r.resolve(AlertManager.self)!,
                                      apiManager: r.resolve(APIManager.self)!)
        }.inObjectScope(.transient)

        container.register(NewsFeedModelType.self) { r in
            NewsFeedModel(
                sessionManager: r.resolve(SessionManager.self)!,
                fileLogger: r.resolve(FileLogger.self)!,
                htmlParser: r.resolve(HTMLParsing.self)!,
                notificationRepository: r.resolve(NotificationRepository.self)!)
        }.inObjectScope(.transient)

        container.register(PreferencesMainViewModelOld.self) { r in
            PreferencesMainViewModelImpOld(userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                           sessionManager: r.resolve(SessionManager.self)!,
                                           logger: r.resolve(FileLogger.self)!,
                                           alertManager: r.resolve(AlertManager.self)!,
                                           lookAndFeelRepository: r.resolve(LookAndFeelRepositoryType.self)!,
                                           preferences: r.resolve(Preferences.self)!,
                                           languageManager: r.resolve(LanguageManager.self)!)
        }.inObjectScope(.transient)

        container.register(SubmitLogViewModel.self) { r in
            SubmitLogViewModelImpl(userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                   apiManager: r.resolve(APIManager.self)!,
                                   alertManager: r.resolve(AlertManager.self)!,
                                   connectivity: r.resolve(ConnectivityManager.self)!)
        }.inObjectScope(.transient)

        container.register(PrivacyViewModelType.self) { r in
            PrivacyViewModel(preferences: r.resolve(Preferences.self)!,
                             networkRepository: r.resolve(WifiNetworkRepository.self)!,
                             logger: r.resolve(FileLogger.self)!,
                             portMapRepository: r.resolve(PortMapRepository.self)!)
        }.inObjectScope(.transient)

        container.register(OutOfDataAccountPopupModelType.self) { r in
            OutOfDataAccountPopupModel(userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                       router: r.resolve(HomeRouter.self)!)
        }.inObjectScope(.transient)
        container.register(AccountPopupModelType.self) { r in
            AccountPopupModel(userSessionRepository: r.resolve(UserSessionRepository.self)!,
                              router: r.resolve(HomeRouter.self)!)
        }.inObjectScope(.transient)
        container.register(ProPlanExpiredAccountPopupModelType.self) { r in
            ProPlanExpiredAccountPopupModel(userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                            router: r.resolve(HomeRouter.self)!)
        }.inObjectScope(.transient)
        container.register(BannedAccountPopupModelType.self) { r in
            BannedAccountPopupModel(userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                    router: r.resolve(HomeRouter.self)!)
        }.inObjectScope(.transient)
        container.register(ServerListViewModelType.self) { r in
            LocationListViewModel(logger: r.resolve(FileLogger.self)!,
                                  vpnStateRepository: r.resolve(VPNStateRepository.self)!,
                                  connectivity: r.resolve(ConnectivityManager.self)!,
                                  userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                  locationsManager: r.resolve(LocationsManager.self)!,
                                  protocolManager: r.resolve(ProtocolManagerType.self)!,
                                  locationListRepository: r.resolve(LocationListRepository.self)!)
        }.inObjectScope(.transient)
        container.register(FavouriteListViewModelType.self) { r in
            FavouriteListViewModel(logger: r.resolve(FileLogger.self)!,
                                   vpnStateRepository: r.resolve(VPNStateRepository.self)!,
                                   connectivity: r.resolve(ConnectivityManager.self)!,
                                   userSessionRepository: r.resolve(UserSessionRepository.self)!,
                                   locationsManager: r.resolve(LocationsManagerType.self)!,
                                   protocolManager: r.resolve(ProtocolManagerType.self)!,
                                   locationListRepository: r.resolve(LocationListRepository.self)!)
        }.inObjectScope(.transient)
        container.register(StaticIPListViewModelType.self) { r in
            StaticIPListViewModel(logger: r.resolve(FileLogger.self)!,
                                  vpnStateRepository: r.resolve(VPNStateRepository.self)!,
                                  connectivity: r.resolve(ConnectivityManager.self)!,
                                  locationsManager: r.resolve(LocationsManagerType.self)!,
                                  protocolManager: r.resolve(ProtocolManagerType.self)!)
        }.inObjectScope(.transient)
        container.register(IPInfoViewModelType.self) { r in
            IPInfoViewModel(logger: r.resolve(FileLogger.self)!,
                            ipRepository: r.resolve(IPRepository.self)!,
                            preferences: r.resolve(Preferences.self)!,
                            locationManager: r.resolve(LocationsManager.self)!,
                            apiManager: r.resolve(APIManager.self)!,
                            userSessionRepository: r.resolve(UserSessionRepository.self)!,
                            bridgeApiRepository: r.resolve(BridgeApiRepository.self)!,
                            locationListRepository: r.resolve(LocationListRepository.self)!,
                            hapticFeedbackManager: r.resolve(HapticFeedbackManager.self)!)
        }.inObjectScope(.transient)
    }
}

// MARK: - ViewControllers

class TVViewControllers: Assembly {
    func assemble(container: Swinject.Container) {
        // swiftlint:disable force_cast
        container.register(MainViewController.self) { _ in
            UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "MainViewController") as! MainViewController
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(MainViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.latencyViewModel = r.resolve(LatencyViewModel.self)
            vc.serverListViewModel = r.resolve(ServerListViewModelType.self)
            vc.favNodesListViewModel = r.resolve(FavouriteListViewModelType.self)
            vc.staticIPListViewModel = r.resolve(StaticIPListViewModelType.self)
            vc.vpnConnectionViewModel = r.resolve(ConnectionViewModelType.self)
            vc.ipInfoViewModel = r.resolve(IPInfoViewModelType.self)
            vc.router = r.resolve(HomeRouter.self)
        }.inObjectScope(.transient)
        container.register(WelcomeViewController.self) { _ in
            UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "WelcomeViewController") as! WelcomeViewController
        }.initCompleted { r, vc in
            vc.viewmodal = r.resolve(WelcomeViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.router = r.resolve(WelcomeRouter.self)
        }.inObjectScope(.transient)
        container.register(SignUpViewController.self) { _ in
            UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "SignUpViewController") as! SignUpViewController
        }.initCompleted { r, vc in
            vc.router = r.resolve(SignupRouter.self)
            vc.viewModel = r.resolve(SignUpViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
        }.inObjectScope(.transient)
        container.register(LoginViewController.self) { _ in
            UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "LoginViewController") as! LoginViewController
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(LoginViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.router = r.resolve(LoginRouter.self)
        }.inObjectScope(.transient)
        container.register(ForgotPasswordViewController.self) { _ in
            UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "ForgotPasswordViewController") as! ForgotPasswordViewController
        }.initCompleted { r, vc in
            vc.logger = r.resolve(FileLogger.self)
        }.inObjectScope(.transient)

        container.register(PreferencesMainViewController.self) { _ in
            PreferencesMainViewController(nibName: "PreferencesMainViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(PreferencesMainViewModelOld.self)
            vc.generalViewModel = r.resolve(GeneralViewModelType.self)
            vc.accountViewModel = r.resolve(AccountViewModelType.self)
            vc.connectionsViewModel = r.resolve(ConnectionsViewModelType.self)
            vc.viewLogViewModel = r.resolve(ViewLogViewModel.self)
            vc.helpViewModel = r.resolve(SubmitLogViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.router = r.resolve(HomeRouter.self)
        }.inObjectScope(.transient)

        container.register(ServerListViewController.self) { _ in
            UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "ServerListViewController") as! ServerListViewController
        }.initCompleted { _, _ in
        }.inObjectScope(.transient)

        container.register(UpgradePopViewController.self) { _ in UpgradePopViewController(nibName: "UpgradePopViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(UpgradeViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
        }.inObjectScope(.transient)

        container.register(BasePopUpViewController.self) { _ in BasePopUpViewController(nibName: "BasePopUpViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.logger = r.resolve(FileLogger.self)
        }.inObjectScope(.transient)

        container.register(RatePopupViewController.self) { _ in RatePopupViewController(nibName: "RatePopupViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.ruViewModel = r.resolve(RateUsPopupModelType.self)
        }.inObjectScope(.transient)

        container.register(GetMoreDataPopupViewController.self) { _ in GetMoreDataPopupViewController(nibName: "GetMoreDataPopupViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.router = r.resolve(HomeRouter.self)
            vc.signupRouter = r.resolve(SignupRouter.self)
        }.inObjectScope(.transient)

        container.register(ConfirmEmailPopupViewController.self) { _ in ConfirmEmailPopupViewController(nibName: "ConfirmEmailPopupViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.ceViewModel = r.resolve(ConfirmEmailViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.router = r.resolve(HomeRouter.self)
        }.inObjectScope(.transient)

        container.register(AddEmailPopupViewController.self) { _ in AddEmailPopupViewController(nibName: "AddEmailPopupViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.aeViewModel = r.resolve(EnterEmailViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.router = r.resolve(HomeRouter.self)
        }.inObjectScope(.transient)

        container.register(NewsFeedViewController.self) { _ in NewsFeedViewController(nibName: "NewsFeedViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(NewsFeedModelType.self)
            vc.router = r.resolve(HomeRouter.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.alertManager = r.resolve(AlertManager.self)
        }.inObjectScope(.transient)

        container.register(ServerListViewController.self) { _ in
            UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "ServerListViewController") as! ServerListViewController
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(MainViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.serverListViewModel = r.resolve(ServerListViewModelType.self)
            vc.router = r.resolve(ServerListRouter.self)
        }.inObjectScope(.transient)

        container.register(ServerDetailViewController.self) { _ in
            ServerDetailViewController(nibName: "ServerDetailViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(MainViewModel.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.serverListViewModel = r.resolve(ServerListViewModelType.self)
        }.inObjectScope(.transient)

        container.register(PrivacyPopUpViewController.self) { _ in PrivacyPopUpViewController(nibName: "PrivacyPopUpViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.privacyViewModel = r.resolve(PrivacyViewModelType.self)
        }.inObjectScope(.transient)

        container.register(AccountPopupViewController.self) { _ in AccountPopupViewController(nibName: "AccountPopupViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.accountPopupViewModel = r.resolve(AccountPopupModelType.self)
        }.inObjectScope(.transient)

        container.register(BannedAccountPopupViewController.self) { _ in BannedAccountPopupViewController(nibName: "AccountPopupViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.accountPopupViewModel = r.resolve(BannedAccountPopupModelType.self)
        }.inObjectScope(.transient)

        container.register(OutOfDataAccountPopupViewController.self) { _ in OutOfDataAccountPopupViewController(nibName: "AccountPopupViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.logger = r.resolve(FileLogger.self)
            vc.accountPopupViewModel = r.resolve(OutOfDataAccountPopupModelType.self)
        }.inObjectScope(.transient)

        container.register(ProPlanExpiredAccountPopupViewController.self) { _ in ProPlanExpiredAccountPopupViewController(nibName: "AccountPopupViewController", bundle: nil)
        }.initCompleted { r, vc in
            vc.viewModel = r.resolve(BasePopupViewModelType.self)
            vc.accountPopupViewModel = r.resolve(ProPlanExpiredAccountPopupModelType.self)
        }.inObjectScope(.transient)

        // swiftlint:enable force_cast
    }
}

class TVRouters: Assembly {
    func assemble(container: Container) {
        container.register(WelcomeRouter.self) { _ in
            WelcomeRouter()
        }.inObjectScope(.transient)
        container.register(LoginRouter.self) { _ in
            LoginRouter()
        }.inObjectScope(.transient)
        container.register(SignupRouter.self) { _ in
            SignupRouter()
        }.inObjectScope(.transient)
        container.register(HomeRouter.self) { _ in
            HomeRouter()
        }
        container.register(ServerListRouter.self) { _ in
            ServerListRouter()
        }
    }
}
