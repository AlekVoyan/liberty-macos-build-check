#pragma once
#include <cstdint>
#include <cstdlib>
#include <fstream>
#include <string>

namespace liberty_pad {

// Private, local profile: read on connection, never in the polling loop.
// Require an exact, non-empty SDL serial. Never substitute a controller model.
inline int RightStickPercent(const char* serial, const char* path) {
  if (!serial || !*serial || !path || !*path) return 0;
  std::ifstream profile(path);
  std::string expected, extra;
  int percent = 0;
  if (!std::getline(profile, expected) || expected != serial ||
      !(profile >> percent) || percent < 1 || percent > 99 || (profile >> extra)) {
    return 0;
  }
  return percent;
}

// XInput uses signed 16-bit axes. Use a circular gate in raw stick space.
// Preserve the game's response curve outside it, avoiding a second rescale.
constexpr bool CenterRightStick(int percent, std::int16_t x, std::int16_t y) {
  if (percent <= 0 || percent >= 100) return false;
  const std::int64_t radius = 32768LL * percent;
  const std::int64_t distance2 = 1LL * x * x + 1LL * y * y;
  return distance2 * 10000LL <= radius * radius;
}

}  // namespace liberty_pad
