#!/usr/bin/env bash
# Run only on a public repository's standard GitHub-hosted macOS runner.
set -euo pipefail
test "${GITHUB_ACTIONS:-}" = true
test "${RUNNER_ENVIRONMENT:-}" = github-hosted
test "${RUNNER_OS:-}" = macOS
test "$(uname -m)" = arm64
test -n "$RUNNER_TEMP"
work="$RUNNER_TEMP/liberty-check"
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1
export CMAKE_BUILD_PARALLEL_LEVEL=2 VCPKG_MAX_CONCURRENCY=2
export GIT_TERMINAL_PROMPT=0
revision=af04970f582dc10157e5c8f2ee698a81dab2497e
section() {
  printf '\n== %s ==\n' "$1"
  df -h .
}

case "$1" in
  tools)
    mkdir "$work"
    cd "$work"
    section 'Apple toolchain'
    sw_vers
    xcodebuild -version
    xcrun --sdk macosx --show-sdk-version
    printf 'kernel void probe() {}\n' > probe.metal
    check_metal() {
      xcrun --sdk macosx metal -std=metal3.0 -c probe.metal -o probe.air &&
        xcrun --sdk macosx metallib probe.air -o probe.metallib
    }
    if ! check_metal; then
      xcodebuild -downloadComponent MetalToolchain
      check_metal
    fi
    ;;
  source)
    cd "$work"
    section 'Pinned upstream source'
    git init -q upstream
    cd upstream
    git remote add origin https://github.com/m0d16l14n1/LibertyRecomp.git
    git fetch --depth=1 --no-tags origin "$revision"
    git checkout -q --detach FETCH_HEAD
    test "$(git rev-parse HEAD)" = "$revision"

    section 'Build tools'
    brew install cmake ninja pkg-config llvm openssl@3 vulkan-loader molten-vk spirv-cross glslang
    cmake --version
    "$(brew --prefix llvm)/bin/clang++" --version
    python3 --version

    section 'Pinned dependencies'
    python3 tools/setup_repo.py --jobs 3
    ;;
  configure)
    cd "$work/upstream"
    section 'Configure ARM64 Release'
    cmake --preset macos-release -DCMAKE_OSX_DEPLOYMENT_TARGET=27.0
    ;;
  build)
    cd "$work/upstream"
    section 'Compile and package'
    cmake --build --preset macos-release --target LibertyRecomp --parallel 2
    ;;
  verify)
    cd "$work/upstream"
    section 'Verify bundle'
    app='out/build/macos-release/LibertyRecomp/Liberty Recompiled.app'
    test -d "$app"
    codesign --verify --deep --strict "$app"
    lipo "$app/Contents/MacOS/Liberty Recompiled" -verify_arch arm64
    minimum=$(plutil -extract LSMinimumSystemVersion raw "$app/Contents/Info.plist")
    du -sh "$app"
    printf 'Verified ARM64 build of %s. Minimum macOS version is %s.\n' "$revision" "$minimum" >> "$GITHUB_STEP_SUMMARY"
    ;;
  *) exit 2 ;;
esac
