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
