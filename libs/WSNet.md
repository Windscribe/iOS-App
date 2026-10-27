# Vendored WSNet

- Release: **1.5.44** (`1.5.44-0-ge56b959`).
- Source: [`e56b9590f3e69d602289a936c25837adfb82a250`](https://gitlab.int.windscribe.com/ws/client/client-libs/wsnet/-/tree/e56b9590f3e69d602289a936c25837adfb82a250).
- Producer: [pipeline 372222](https://gitlab.int.windscribe.com/ws/client/client-libs/wsnet/-/pipelines/372222), [Apple build job 1842758](https://gitlab.int.windscribe.com/ws/client/client-libs/wsnet/-/jobs/1842758).
- Artifact path: `tools/build/WSNet.xcframework.zip` (CI artifacts expire; the complete framework is vendored here).
- ZIP SHA-256: `85c4bcb8bd4a9d0b420a20dc1774a60f9f92b518f50000aa01e7ce4964aef51d`.
- Includes the CA bundle replacement for [wsnet#43](https://gitlab.int.windscribe.com/ws/client/client-libs/wsnet/-/work_items/43) (Mozilla bundle as of 2026-10-20, without the compromised `Comodo AAA Services root`).

The XCFramework contains arm64 iOS/tvOS device and simulator slices, with matching dSYMs. Update the complete artifact, not individual headers or binaries.

Connection validation uses `WSNet.tunnelTest().start(isBridgeAllowed:callback:)`; the callback returns success, IPv4 and IPv6, not ServerAPI status/JSON. Set the selected inventory node ID on BridgeAPI for every Windscribe protocol. Static/custom profiles and restored pre-upgrade connections without a saved inventory ID use 0 (no persisted token identity). Custom profiles disable the bridge leg of the test. Hostnames remain separate for configuration and IP pinning.
