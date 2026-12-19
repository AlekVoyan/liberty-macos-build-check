#include "right_stick.h"
#include <cassert>
#include <cstdio>

int main(int argc, char** argv) {
  using namespace liberty_pad;
  static_assert(CenterRightStick(40, 0, 0));
  static_assert(CenterRightStick(40, 13107, 0));
  static_assert(CenterRightStick(40, 0, -13107));
  static_assert(!CenterRightStick(40, -13108, 0));
  static_assert(!CenterRightStick(40, 0, 13108));
  static_assert(CenterRightStick(40, -9000, 9000));
  static_assert(!CenterRightStick(40, 9500, -9500));
  static_assert(!CenterRightStick(40, -32768, -32768));
  static_assert(!CenterRightStick(40, 32767, 32767));
  static_assert(!CenterRightStick(0, 1, 1));
  assert(argc == 2);
  const char* path = argv[1];
  std::ofstream(path) << "sample-b\n40\n";
  assert(RightStickPercent("sample-b", path) == 40);
  assert(RightStickPercent("sample-a", path) == 0);
  assert(RightStickPercent(nullptr, path) == 0);
  assert(RightStickPercent("", path) == 0);
  assert(RightStickPercent("sample-b", nullptr) == 0);
  std::ofstream(path) << "sample-b\n140\n";
  assert(RightStickPercent("sample-b", path) == 0);
  std::ofstream(path) << "sample-b\n40x\n";
  assert(RightStickPercent("sample-b", path) == 0);
  std::puts("Passed right stick boundary, diagonal, full-scale and device profile tests");
}
