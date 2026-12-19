"""Build-time edits for the upstream revision pinned in ci/build.sh."""
from pathlib import Path


def replace(path, before, after):
    path = Path(path)
    data = path.read_text()
    if data.count(before) != 1:
        raise RuntimeError(f"Unexpected upstream context in {path} for {before!r}")
    path.write_text(data.replace(before, after))


# Keep the CMake compile + link probe. The corresponding runtime test happens
# on the actual deployment OS before the full build.
replace("cmake/CheckMacOSToolchain.cmake", 'VERSION_LESS "26.0"', 'VERSION_LESS "15.0"')
replace("cmake/CheckMacOSToolchain.cmake",
        "The current desktop runtime requires macOS 26.0 or later.",
        "The experimental build requires macOS 15.0 or later.")
replace("cmake/CheckMacOSToolchain.cmake", "TARGET=26.0", "TARGET=15.0")
# Both archives select their target separately from the native passes.
replace("tools/metal/shader_archive.py", '"macosx", "26.0"', '"macosx", "15.0"')
replace("tools/metal/override_archive.py", "'macosx', '26.0'", "'macosx', '15.0'")

fx = "glue/rexglue-sdk-main/src/graphics/gta4_metal/temporal/effects.mm"
# Xcode 26 does not declare the interpolator matrix properties even inside
# an @available block. Keep them available to future SDKs.
replace(fx, "    if (@available(macOS 27.0, *)) {",
        "#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 270000\n    if (@available(macOS 27.0, *)) {")
replace(fx, "      fx.viewToClipMatrix = view_to_clip;\n    }",
        "      fx.viewToClipMatrix = view_to_clip;\n    }\n#endif")
# Keep the existing Metal 3 path and temporal scaling. Do not query
# frame interpolation or denoised Metal 4 scaling on pre-Tahoe systems.
replace(fx, "  return {[MTLFXTemporalScalerDescriptor supportsDevice:device] != NO,",
        "  bool has_interpolation = false;\n"
        "  if (@available(macOS 26.0, *)) {\n"
        "    has_interpolation = [MTLFXFrameInterpolatorDescriptor supportsDevice:device] != NO;\n"
        "  }\n  return {[MTLFXTemporalScalerDescriptor supportsDevice:device] != NO,")
replace(fx, "          [MTLFXFrameInterpolatorDescriptor supportsDevice:device] != NO,",
        "          has_interpolation,")
replace(fx, "  if (!device || !iw || !ih || g_denoiser_failed.load",
        "  if (@available(macOS 26.0, *)) {} else { return false; }\n"
        "  if (!device || !iw || !ih || g_denoiser_failed.load")


# Controller compatibility: read a serial-specific profile once at hotplug.
sdk = Path("glue/rexglue-sdk-main")
driver = sdk / "src/input/sdl/sdl_input_driver.cpp"
state = sdk / "include/rex/input/sdl/sdl_input_driver.h"
(driver.parent / "liberty_right_stick.h").write_bytes(
    Path(__file__).with_name("right_stick.h").read_bytes())
replace(driver, '#include "sdl_axis_policy.h"',
        '#include "sdl_axis_policy.h"\n#include "liberty_right_stick.h"')
replace(state, "    SDL_Gamepad* sdl = nullptr;",
        "    SDL_Gamepad* sdl = nullptr;\n    int right_stick_percent = 0;")
replace(driver, "    state.sdl = controller;",
        """    state.sdl = controller;
    state.right_stick_percent = liberty_pad::RightStickPercent(
        serial, std::getenv("LIBERTY_RIGHT_STICK_PROFILE"));
    if (state.right_stick_percent > 0) {
      REXLOG_INFO("Local right-stick dead zone: {}% for player-index={}",
                  state.right_stick_percent, user_id);
    }""")
anchor = "  polled.thumb_ry = ToXInputThumbY(SDL_GetGamepadAxis(state.sdl, SDL_GAMEPAD_AXIS_RIGHTY));"
replace(driver, anchor, anchor + """
  if (liberty_pad::CenterRightStick(state.right_stick_percent,
                                  static_cast<int16_t>(polled.thumb_rx),
                                  static_cast<int16_t>(polled.thumb_ry))) {
    polled.thumb_rx = 0;
    polled.thumb_ry = 0;
  }""")
