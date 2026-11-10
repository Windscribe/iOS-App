# Impact map

What triggers what in the iOS app, so a test plan can include the **neighbour checks** a change needs. Find the area your change touches, read what it sets off and what sets it off, and add checks for those areas even when the issue doesn't mention them.

This map was traced from `main` at `5fc56276d` (October 2026). Paths are relative to the repo root. `neo-5.0` restructures the app, but most of these chains still exist there. When a plan turns up a chain that's missing or wrong, fix it here in the same MR.

Shorthand: **SM** `Windscribe/Managers/Session/SessionManager.swift` · **USR** `Windscribe/Repository/User/UserSessionRepository.swift` · **LM** `Windscribe/Managers/Lifecycle/LifecycleManager.swift` · **CVM** `Windscribe/ViewControllers/MainViewController/Models/ConnectionViewModel.swift` · **LLR** `Windscribe/Repository/Locations and Servers/LocationListRepository.swift`

## Session update: the hub

Almost everything account-related flows through one place. `getSession` (SM:207) → `updateFrom` (SM:243) → `USR.update` (USR:78):

- Saves the session (USR:82) and the AmneziaWG config id (USR:83).
- Applies the **server inventory diff**, which republishes the server list (LLR:262). See [Server list refresh](#server-list-refresh).
- Publishes `sessionModelSubject` (USR:96) and saves the auth hash to the shared keychain (USR:98), which the tunnel extensions read.
- Refreshes anti-censorship params when needed (SM:245). In Auto mode this can flip the circumvent-censorship preference (USR:83 → `AntiCensorshipRepository.swift:100-113`).

`sessionModelSubject` then drives:

| Reaction | Where |
| --- | --- |
| Status ≠ active deletes the WireGuard keys; banned, or out of data without a custom config, disables the VPN | `checkForStatus` (SM:281) |
| Location change → server list refresh. Static IP count change → static IPs and their pings. Pro↔free → server list, OpenVPN/IKEv2 credentials, WireGuard keys deleted. Ban or out-of-data lifted → credentials. Missing WireGuard port map → server list and port map. Last step: `userStatus` saved to shared storage | `checkForSessionChange` (SM:302–338) |
| Full re-ping and best-location pick, only while disconnected | `latencyRepo.checkLocationsValidity` (SM:261) |
| Main screen: pro icon, footers, table reloads, ghost-claim prompt, banned / out-of-data / pro-expired popups | `MainViewController+Selector.swift:51` (`updateUIForSession`) |
| Data-left footer, location and favourites tables, account settings, confirm email | `FreeAccountFooterView.swift:23`, `LocationsListTableViewDelegate.swift:115`, `FavNodesListTableViewDataSource+Delegate.swift:85`, `AccountSettingsViewModel.swift:103`, `ConfirmEmailViewModel.swift:71` |
| Newer screens (Preferences, Account, Ghost account, Confirm email, Enter email) | through `LegacySessionProvider.sessionUpdates` (`Windscribe/Services/Protocols/SessionProviding.swift:38`) |

**What triggers a session update:** app launch (LM:109) · foreground (LM:216) · a **60s timer** started by the main screen (SM:119) · routing-type change (SM:110) · login, signup and ghost claim · purchase and restore · push `user_downgraded` / `user_expired` (`PushNotificationManagerImpl.swift:64-70`) · VPN auth failure (`VPNManager+Connect.swift:165,214`) · disconnect for an invalid session or account limit (`VPNManager+ConnectionStatus.swift:97` → LM:99) · a failed fetch (SM:211) · the tunnel health check (`ControlPlane.swift:66`) on the next foreground · closing the in-app Safari sheet, opening account settings, returning to confirm email.

**Neighbour checks when the session or account state changes:** the main screen's pro/free UI and popups, the location list (pro locations unlocked or locked), the selected and best location, WireGuard connect (keys may have been deleted), the tunnel staying up, and the Preferences and Account screens.

## Login, signup, logout

| Trigger | What it sets off |
| --- | --- |
| Login / signup (`LoginAuthenticating.swift:78`, `SignUpAuthenticating.swift:118`) | Saves login date and current Wi-Fi networks → clears WireGuard material (SM:234) → full server list and another session fetch (SM:238) → `prepareUserData` (`UserDataRepository.swift:41`): best location, quick ping of 10 nearby servers, OpenVPN/IKEv2/server config, port map, notifications, static IPs |
| Login with a code (`login(auth:)`, SM:221) | Same, but in a detached Task: the call returns before the data is ready |
| Sign in with Apple (`SSOManager.swift:105`) | Calls `USR.update` directly, skipping the anti-censorship refresh; clears WireGuard only on sign-in |
| Ghost account claim (`SignUpScreenViewModel.swift:370`) | Free → session refresh; pro → `prepareUserData`. tvOS also has ghost token signup (`WindscribeTV/UI/Authentication/Welcome/Models/WelcomeViewModel.swift:69`) |
| Emergency connect | Login checks whether emergency configs need cleaning up (`EmergencyRepositoryImpl.swift:66`), then `refreshProtocols` (`WelcomeScreenViewModel.swift:143`) |
| Logout (SM:341), also from a `.sessionLogout` connect error (`ConnectionViewModel.swift:653`) or an invalid session on refresh (SM:154) | Welcome screen → VPN profiles removed → SSO sign-out → server session deleted → `userLoggedOut` stops the timer → session, auth, WireGuard material, connection count, badge, custom configs and the whole local database cleared (publishers emit empty, `LocalDatabaseImpl+Utility.swift:104`) → favourites, selected location and timestamps cleared → user scope reset |

**Neighbour checks:** after login, the location list, the best location and the first connect on each protocol. After logout and logging back in (same app launch), push handling and the widget.

## Purchase and restore

Purchase → `verifyReceipt` → session refresh (`ReceiptVerificationServiceImpl.swift:159`) → `upgrade()` → another refresh (`PlanUpgradeViewModel.swift:179`) → the [session hub](#session-update-the-hub), where free→pro reloads the server list, renews credentials and deletes the WireGuard keys. A failed verification saves the receipt and retries on the next launch (`AppDelegate` → `verifyPendingReceipt`). Restore waits for the running session update and fails unless the account is now pro (`PlanUpgradeViewModel.swift:192`).

**Neighbour checks:** pro locations unlocked, footer gone, pro icon, ghost-claim prompt for a pro ghost user, WireGuard connect after the keys were deleted, and an existing tunnel not dropping (see coupling 2).

## VPN connect, disconnect and status

`NEVPNStatusDidChange` → `VPNManager.swift:98` → debounced 250ms → `configureForConnectionState` (`VPNManager+ConnectionStatus.swift:19`) → `vpnInfo` → `getStatus()`, debounced 100ms (`VPNStateRepository.swift:154`). Listeners:

- **Main screen state** (CVM:189): sounds, local IP refresh on disconnect, and widget data saved and reloaded (CVM:619). Connect button, flags, location name, status line (`ConnectButtonView:24`, `CustomFlagsBackgroundView:66`, `LocationNameView:57`, `ConnectionStateInfoView:54`). SSID shown (`MainViewController+Bindings.swift:29`).
- **WSNet and bridge**: disconnect tells WSNet the VPN is down (`BridgeApiRepository.swift:56`).
- **Latency**: connected→disconnected runs a full ping; any other state cancels a ping run (`LatencyRepository.swift:102,116`).
- **Per state** (`VPNManager+ConnectionStatus.swift`):
  - `.connecting`: out of data → disable (`:40,101`).
  - `.connected`: clears failed servers and the one-time untrusted SSID; refreshes the IP for on-demand connects (`:44-65`).
  - `.disconnected`: `handleConnectError` (`:86`). An invalid session leads to logout or a profile reset plus forced session update (LM:99).

**The status label reads the cached manager, not the running tunnel.** `getVPNConnectionInfo` parses the protocol from the cached OpenVPN manager's saved `.ovpn` (`ConfigurationsManager+Info.swift:22`). A switch inside the OpenVPN family (UDP, TCP, Stealth, WStunnel) stops the tunnel in `prepareNextManager`. The disconnect runs `getGeneralConnectError` → `loadTunnelManagers`, which replaces the cached instances (`ConfigurationsManager+Connect.swift:293`, `ConfigurationsManager.swift:142`). The connect then caches the instance it saved (`cacheTunnelManager`). Check the label, the result popup and the extension's `Starting local proxy: type=` line together (#1216).

**On a successful connect** (`ConfigurationsManager+Connect.swift`): the bridge host is cleared (`:94`), and the connection count goes up (`:148`), which drives prompts (CVM:563: 2nd connect → push permission, 5th → Siri, every 3rd → review). Then IP pinning and a connectivity test (`:411-441`). A failover connect offers to save the protocol as preferred.

**Building the config goes through the current tunnel.** The WireGuard key request and other API calls run before the old tunnel is stopped. If they fail as unreachable (`failOverFailed`, `unknownError` or the 30 s build timeout) while one of our tunnels is up, the app disconnects every profile the way a user disconnect does and retries the build once (`tryBuildingConfig`, #1249). The "Ignore SSL errors?" prompt (`APIUtil.swift`) is skipped while our tunnel is connected, so the user doesn't see it for a dead tunnel; with no tunnel it still shows on any failover failure.

**A hydra-fronted location is WireGuard only** (`ConfigurationsManager+Hydra.swift`, !1703). A connect request for another protocol is turned into WireGuard through the entry, or refused with "Hydra needs WireGuard" when the saved mode is Manual with another protocol. A pick in the Change Protocol drawer is always refused with that alert, whatever the mode, and nothing connects (`ProtocolSwitchViewModel.selectProtocol`, #1252). There is no protocol failover on a fronted location: where `ConnectionViewModel` would start it after a failed connect, it ends at "Can't reach your hydra server" instead (`failOverUnlessHydra`, #1252, as Android's `endHydraWalk`). When the app's own protocol is turned into WireGuard (Auto mode), `ProtocolManager.useProtocol(named:)` makes WireGuard the current protocol, so the header and the preferred-protocol prompt show it.

**On a connect failure:** retries first (`VPNManager+Connect.swift:107-185`):
- WireGuard registration error → one forced credential refresh.
- Timeout → next node.
- Auth failure → session, credentials and location refreshed, then retry.

After that it goes to `checkAutoModeFail` (CVM:673) → `ProtocolManager.onProtocolFail` (`:399`). Depending on mode, this shows the connection-mode prompt, the all-protocols-failed popup, or a 10s countdown to the next protocol (`:528,588`).

**Neighbour checks for connection changes (device only):** widget and Shortcuts state, the IP shown after connect and disconnect, latency after disconnect, the connect-count prompts, failover to the next protocol, and the kill switch (a connect while it's on disconnects first, `VPNManager+Connect.swift:88`).

## Network changes

`NWPathMonitor` → `ConnectivityManager.emit` (`:156`), with a 1.5s debounce for handoffs (`:33-40`):

- tells WSNet the new state (`:158`)
- posts `reachabilityChanged` → internet check, local IP, saved Wi-Fi networks, SSID (`MainViewController+Selector.swift:266`)
- publishes `network`:
  - `ProtocolManager.swift:166` → `refreshProtocols`; a change of network type wipes the failover history (`:226`)
  - CVM:232: a new SSID whose preferred protocol differs → disconnect and reconnect (CVM:369)
  - `WifiManager.swift:121,141`: an unknown SSID is saved as secured or unsecured, and the on-demand rules are rebuilt

Network rules screen (`NetworkSettingsViewModel.swift`): a trust toggle rebuilds the on-demand rules (`:159`, `VPNManager.swift:165`). Marking the current network trusted while connected disconnects (CVM:247). A preferred-protocol change refreshes protocols and reconnects if connected (`:136`).

## Server list refresh

**Triggers:** app start (LM:122) · every session update, so **every 60s** (USR:85-88) · routing-type change (LLR:97) · location or pro status change and missing port map (SM:303-335) · login (SM:228,239) · `MainViewModelImpl.swift:579` · a `locationNotFound` connect error (`MainViewController+Bindings.swift:233`). Pull-to-refresh does **not** refetch the list, it only pings (`RefreshControls.swift:25`).

**Reactions** (`recomputeAndPublish`, LLR:148-150):
- datacenters → latency run (`LatencyRepository.swift:90`)
- locations → `LocationsManager.swift:97` → selected location updated (name, flag, IP favourite) and the main list
- servers → `checkForForceDisconnect` (CVM:269): reconnect to a sibling node, or disconnect after a pro downgrade

**Neighbour checks:** latency values and ordering, the selected location still valid, the best location, favourites, static IPs, and a connected tunnel not being dropped.

## Latency

**Triggers:** a server list publish (throttled 1s), the VPN disconnect edge, a session change, a static IP count change (SM:317), the quick ping after login, pull-to-refresh (disabled while connected), and 2s after a disconnect when flagged (CVM:520). Pings are skipped while connected and cancelled when a connect starts.

**Consumers:** the list re-sorts or reloads (`MainViewController+Bindings.swift:15`). `refreshBestLocation` → `LocationsManager.saveBestLocation` (`:234`) → `checkLocationValidity` (`:297`) can move the selected location to a sibling or to the best location.

## Preferences

| Setting | What it sets off |
| --- | --- |
| Protocol, port, connection mode | `refreshProtocols(reset)` (`ProtocolManager.swift:126-162`); no reconnect |
| Kill switch, allow LAN, DNS | Saved only (`ConnectionSettingsViewModel.swift:203-217`). Applied at the next connect (`VPNManager.swift:144`, `VPNUserSettings.swift:59,125`), or when the OS restarts the tunnel on demand |
| Circumvent censorship | Read when a config is built (`ConfigurationsManager+config.swift:349`) and inside the tunnels. The WSNet API's TLS padding is set only at launch (`CoreModule.swift:88`), so API traffic changes only after a relaunch |
| Routing type | Server list refetch and session update (SM:110) |
| Language | Selected location re-published (`LocationsManager.swift:93`): name, flag and lists refresh |
| Appearance | UI only (`LookAndFeelRepository.swift:63`) |

## App lifecycle

- **Launch** (`AppDelegate.swift:52-57`): migrations, language, `onAppStart` (LM:109), install record, country-override reset, pending receipt check. `onAppStart` does:
  - profile recovery after an app update
  - session update
  - anti-censorship refresh
  - the daily update check
  - notifications, locations and servers

  Several services also start work as soon as they're created: the protocol refresh, best location, and the session timer.
- **Foreground**:
  - Resets the remembered good protocol after 12h (`SceneLifecycleHandler.swift:46`).
  - Then `appEnteredForeground` (LM:216):
    - the kill-switch check (a disconnected kill-switch profile is disabled; a connected one gets one WSNet tunnel test, and a failure leads to location validation and a reconnect, but only while the VPN is still connected and the app isn't connecting or disconnecting, so a test that fails after the user disconnected or switched location does nothing (#1248)). That reconnect stops the failed tunnel before building the config (`stopActiveTunnelFirst`), so the WireGuard key request doesn't time out through it (#1249)
    - on a cold launch the VPN state isn't loaded yet when the app becomes active, so the check waits up to 5 s for it and then runs only the tunnel test; the kill-switch cleanup stays warm-foreground only (#1249)
    - session recovery, anti-censorship refresh
    - notifications (hourly)
    - server config
    - pending URLs, Siri activities and shortcuts (`MainViewController.swift:175-181`)
- **Background / terminate**: WSNet persistent settings are saved (`SceneLifecycleHandler.swift:41,58`). Background also cancels an in-flight foreground tunnel test (`appEnteredBackground`), so a test left hanging during suspension doesn't count as "no internet" and reconnect (#1238). The next foreground runs a fresh test.

## What the extensions share with the app

Preferences live in the `group.com.windscribe.vpn` app group (`PreferencesImpl.swift:27`); secrets in the shared keychain group.

| Extension | Reads | Writes |
| --- | --- | --- |
| WireGuardTunnel (`WireGuardTunnel/PacketTunnelProvider.swift`) | Custom config flag (`:81`); WireGuard address, PSK, allowed IPs, endpoint, public key, port, DNS (`WgCredentials.swift:12-25`); private key from the keychain (`:65,81`); circumvent flag and unblock params (`:228`); DNS (`:119`) | `TunnelStoppedForAppUpdate` (`:191`), wake time (`:226`) |
| PacketTunnel (OpenVPN) | `.ovpn` and credentials from the profile's provider configuration (`:88-119`); TLS server name and circumvent flag (`:192-199`); DNS (`:294`) | — |
| Both, through `ControlPlane.swift` | Session auth hash, revision, routing type, `userStatus` (`:84,125-129`) | `DisconnectReason` (`:113`), which the app acts on at the next foreground (LM:166) |
| HomeWidget, AppIntents | Active manager; city, nickname, country code (`HomeWidget.swift:50,73-75`); last node and pinned IP (`AppIntents/Intents/Connect.swift:90-103`) | — |

## Couplings that are easy to miss

1. **Free users re-ping every server every minute.** Session equality includes `trafficUsed`, so each 60s tick for a free user using data counts as a change. That runs `checkForSessionChange` and a full re-ping, and the best location can jump.
2. **A fresh upgrade or downgrade can drop the tunnel.** `userStatus` reaches shared storage only at the end of `checkForSessionChange`, after network calls and a 3s wait. A tunnel health check in that window disconnects with `userStatusChanged`.
3. **A removed server can make the app connect twice.** When the connected location's servers disappear from a server list update (`checkForForceDisconnect`, `LocationsManager.swift:186`), `moveToSisterLocation` saves the new target with reconnect on (`LocationsManager.swift:211`), which calls `enableConnection` through `selectedLocationUpdated` (CVM:227), and `checkForForceDisconnect` in CVM:430 calls it again.
4. **Some screens read a stale session.** A non-forced update returns at once if one is already running (SM:193), so account settings and `upgrade()` can read the old pro/ghost state. Restore avoids this by waiting.
5. **After logout and re-login in the same launch, push may stop working.** `AppDelegate` and `SceneDelegate` keep `lazy` references from before logout. Their old repository has no auth hash, so downgrade/expiry pushes and token refreshes may silently do nothing. Not yet reproduced.
6. **Banned or out-of-data hides the pro-expired popup**, because those popups return early (`MainViewController+Selector.swift:70,80`).
7. **A failing refresh can loop.** It fires the disconnect-reason trigger, which reloads managers and forces another refresh; with a stored connect error (`authFailure` offline) each failure resets the profiles again.
8. **Any account status change deletes the WireGuard keys**, so the next WireGuard connect re-registers.
9. **Switching between Wi-Fi and cellular resets the protocol failover history.**
10. **Marking the current Wi-Fi trusted disconnects at once** and rewrites the on-demand rules.
11. **DNS and circumvent changes can take effect without the app reconnecting**, when the OS restarts the tunnel on demand and the extension re-reads shared storage.
12. **Siri, widget and Shortcuts connects don't rebuild the config.** They start the last saved profile (`AppIntents/Intents/Connect.swift:61-64`); the app finds out only through the status notification. The foreground kill-switch reconnect (LM:339) also bypasses the main screen: no sounds, counters or failover.
13. **Tapping a location connects even when disconnected** (`LocationListViewModel.swift:70` → `forceReconnect`).
14. **Logout leaves the widget showing the last location.** Its location keys aren't cleared.
15. **Dead wiring to ignore:** `SessionRepository.swift` isn't registered anywhere, `becameActiveTrigger` has no subscriber, `ProtocolManager.onConnectStateChange` has no caller, and `isFromProtocolFailover` / `isFromProtocolChange` are set (`ProtocolSwitchViewModel.swift:114-115`) but never reset.
