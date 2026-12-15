#ifndef RUNNER_DUALSENSE_CONTROLLER_H_
#define RUNNER_DUALSENSE_CONTROLLER_H_

#include <array>
#include <cstddef>
#include <cstdint>
#include <optional>

namespace dualsense {

enum class ReportFormat { kUsb, kBluetoothSimple, kBluetoothEnhanced };

// The names match onDualSenseButton in the Flutter channel.
inline constexpr std::array<const char*, 18> kButtonNames = {
    "GUIDE", "X", "A", "B", "Y", "LB", "RB", "LT", "RT",
    "SELECT", "START", "L3", "R3", "CLICK", "UP", "RIGHT", "DOWN", "LEFT",
};
inline constexpr std::uint32_t kGuide = 1;
inline constexpr std::uint8_t kStickCenter = 128;

struct Stick {
  std::uint8_t x = kStickCenter;
  std::uint8_t y = kStickCenter;
};

struct State {
  std::uint32_t buttons = 0;
  std::array<Stick, 2> sticks{};
};

struct Report {
  ReportFormat format;
  State state;
};

bool IsSupportedDevice(std::uint32_t vendor, std::uint32_t product);
std::optional<Report> DecodeReport(const std::uint8_t* data, std::size_t size);
const char* FormatName(ReportFormat format);

}  // namespace dualsense

#endif  // RUNNER_DUALSENSE_CONTROLLER_H_
