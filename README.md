# LibertyRecomp macOS build checks

Manual GitHub Actions checks only. The default workflow targets macOS 27.
The experimental Sequoia workflow uses the same pinned upstream revision on
a standard macOS 15 ARM64 runner with the Xcode 26 SDK. It targets 15.0,
including Metal shader archives, and tests the C++ runtime, bundle and
Metal plugin on the runner. Compatibility with a particular GPU or game
installation requires separate testing.

Neither workflow uploads app artifacts, game data or releases.
