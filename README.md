# LibertyRecomp macOS build checks

Manual GitHub Actions checks only. The default workflow targets macOS 27.
The experimental Sequoia workflow uses the same pinned upstream revision on
a standard macOS 15 ARM64 runner with the Xcode 26 SDK. It targets 15.0,
including Metal shader archives, and tests the C++ runtime, bundle and
Metal plugin on the runner. Compatibility with a particular GPU or game
installation requires separate testing.

By default the checks do not upload artifacts. Only the Sequoia workflow
accepts an optional public age recipient for delivery. When supplied, the
runner pipes only the signed app into age. The resulting ciphertext is the
only file uploaded, with a one-day retention limit. Artifacts on a public
repository can be downloaded by other readers, so never supply a secret key
or passphrase. Keep the corresponding identity off GitHub.

No workflow creates a release or uploads a plaintext app or game files.
