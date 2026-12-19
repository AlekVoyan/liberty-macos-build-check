#!/usr/bin/env bash
set -euo pipefail
test "$GITHUB_ACTIONS" = true
test "$RUNNER_ENVIRONMENT" = github-hosted
test "$(uname -m)" = arm64
test "$(sw_vers -productVersion | cut -d. -f1)" = 15
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1
work="$RUNNER_TEMP/liberty-check"
cd "$work/upstream"
out=out/build/macos-release
app="$out/LibertyRecomp/Liberty Recompiled.app"

case "$1" in
  configure)
    xcrun clang++ -std=c++20 -Wall -Wextra -Werror "$GITHUB_WORKSPACE/ci/test_stick.cpp" -o "$work/stick-check"
    "$work/stick-check" "$work/sample-profile"
    python3 "$GITHUB_WORKSPACE/ci/sequoia.py"
    git diff --stat
    export MACOSX_DEPLOYMENT_TARGET=15.0
    llvm=$(brew --prefix llvm)
    # Use the Homebrew runtime AND its matching headers. Do not rely on
    # floating-point from_chars being present in Apple's system libc++.
    export CXXFLAGS="-nostdinc++ -isystem $llvm/include/c++/v1 -D_LIBCPP_DISABLE_AVAILABILITY"
    export OBJCXXFLAGS="$CXXFLAGS"
    export LDFLAGS="-L$llvm/lib/c++ -L$llvm/lib/unwind -Wl,-rpath,$llvm/lib/c++ -Wl,-rpath,$llvm/lib/unwind -lunwind"
    cat > "$work/parse.cpp" <<'CPP'
#include <charconv>
#include <string_view>
int main(int argc, char **argv) {
  if (argc != 2) return 1;
  std::string_view s(argv[1]);
  float f = 0;
  double d = 0;
  auto end = s.data() + s.size();
  auto a = std::from_chars(s.data(), end, f);
  auto b = std::from_chars(s.data(), end, d);
  return a.ec != std::errc{} || b.ec != std::errc{} || a.ptr != end ||
         b.ptr != end || f != 1.5f || d != 1.5;
}
CPP
    "$llvm/bin/clang++" -std=c++23 $CXXFLAGS "$work/parse.cpp" $LDFLAGS -o "$work/parse"
    otool -L "$work/parse"
    "$work/parse" 1.5
    echo "Sequoia floating-point from_chars passed"
    cmake --preset macos-release -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0 -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
    ;;
  preflight)
    ninja -C "$out" -t targets all > "$work/targets"
    fx=$(awk -F': ' '/temporal\/effects\.mm\.o: / {print $1;exit}' "$work/targets")
    test -n "$fx"
    ninja -C "$out" -j2 -k 3 liberty_launcher "$fx"
    ;;
  smoke)
    test "$(plutil -extract LSMinimumSystemVersion raw "$app/Contents/Info.plist")" = 15.0
    bin="$app/Contents/MacOS"
    for name in "Liberty Launcher" "Liberty Recompiled" librexruntime.dylib librexgpu-gta4-metal.dylib; do
      xcrun vtool -show-build "$bin/$name" | grep -E 'minos|sdk'
      otool -L "$bin/$name" | grep -E 'libc\+\+|librex|libunwind|Metal' || true
    done
    # A deliberately unknown diagnostics category exits in the real main()
    # before the SDL window and any game data access. Require the exact
    # diagnostic so a loader error cannot be mistaken for a passing test.
    python3 - "$bin" <<'PY'
from pathlib import Path
import subprocess
import sys
import time

bin_dir = Path(sys.argv[1]).resolve()
cmd = [bin_dir / "Liberty Recompiled", "--diagnostics", "--diagnostics_categories=ci_probe"]
test = subprocess.run(cmd, capture_output=True, timeout=30)
if test.returncode != 1 or b"diagnostics: unknown diagnostics category: ci_probe" not in test.stderr:
    print(test.stderr.decode(errors="replace")[-1200:])
    raise SystemExit(f"Unexpected result from the command line probe: {test.returncode}")
print("Entered main and verified the expected argument validation response")
launcher = subprocess.Popen([bin_dir / "Liberty Launcher"], stdout=subprocess.DEVNULL)
try:
    time.sleep(8)
    if launcher.poll() is not None:
        raise SystemExit(f"Launcher exited too early: {launcher.returncode}")
    print("Launcher stayed running for 8 seconds without game data")
finally:
    if launcher.poll() is None:
        launcher.terminate()
        try:
            launcher.wait(timeout=5)
        except subprocess.TimeoutExpired:
            launcher.kill()
            launcher.wait()
PY
    # Run a tiny loader
    # beside a disposable copy so @executable_path resolves as in the app.
    cp -R "$app/Contents" "$work/probe-contents"
    cd "$work/probe-contents/MacOS"
    cat > "$work/load.c" <<'C'
#include <dlfcn.h>
#include <stdio.h>
int main(int argc, char **argv) {
  for (int i = 1; i < argc; ++i) {
    if (!dlopen(argv[i], RTLD_NOW | RTLD_GLOBAL)) {
      fprintf(stderr, "%s\n", dlerror());
      return 1;
    }
    printf("Loaded %s\n", argv[i]);
  }
  return 0;
}
C
    xcrun clang -mmacosx-version-min=15.0 "$work/load.c" -o load
    ./load ./librexruntime.dylib ./librexgpu-gta4-metal.dylib
    echo "Loaded runtime and Metal plugin on macOS $(sw_vers -productVersion). No game data used." >> "$GITHUB_STEP_SUMMARY"
    ;;
  *) exit 2 ;;
esac
