#include "dualsense_controller.h"

#include <algorithm>

namespace dualsense {
namespace {

constexpr std::uint32_t kSonyVendor = 0x054c;
constexpr std::uint32_t kDualSenseProduct = 0x0ce6;
constexpr std::uint32_t kDualSenseEdgeProduct = 0x0df2;
constexpr std::uint8_t kStandardReport = 0x01;
constexpr std::uint8_t kEnhancedBluetoothReport = 0x31;
constexpr std::size_t kSimpleSize = 10;
constexpr std::size_t kUsbSize = 64;
constexpr std::size_t kEnhancedBluetoothSize = 78;
constexpr std::uint8_t kBluetoothInputHeader = 0xa1;
constexpr std::uint32_t kCrc32Polynomial = 0xedb88320;

constexpr std::uint32_t kUp = 1u << 14;
constexpr std::uint32_t kRight = 1u << 15;
constexpr std::uint32_t kDown = 1u << 16;
constexpr std::uint32_t kLeft = 1u << 17;
constexpr std::array<std::uint32_t, 9> kDpad = {
    kUp, kUp | kRight, kRight, kRight | kDown, kDown,
    kDown | kLeft, kLeft, kLeft | kUp, 0,
};

State DecodeState(const std::uint8_t* axes, const std::uint8_t* buttons) {
  const auto face = static_cast<std::uint32_t>(buttons[0]);
  const auto shoulders = static_cast<std::uint32_t>(buttons[1]);
  const auto system = static_cast<std::uint32_t>(buttons[2]);
  const auto dpad = kDpad[std::min<std::size_t>(face & 0x0f, kDpad.size() - 1)];

  State state;
  // Pack the face buttons, shoulders/menus and touchpad click in kButtonNames order.
  state.buttons = (system & 0x01) | ((face & 0xf0) >> 3) | (shoulders << 5) |
                  ((system & 0x02) << 12) | dpad;
  state.sticks = {Stick{axes[0], axes[1]}, Stick{axes[2], axes[3]}};
  return state;
}

std::uint32_t UpdateCrc32(std::uint32_t crc, std::uint8_t byte) {
  crc ^= byte;
  for (int bit = 0; bit < 8; ++bit) {
    crc = (crc >> 1) ^ ((crc & 1) != 0 ? kCrc32Polynomial : 0);
  }
  return crc;
}

bool HasValidBluetoothCrc(const std::uint8_t* data) {
  constexpr std::size_t crc_offset = kEnhancedBluetoothSize - sizeof(std::uint32_t);
  auto crc = UpdateCrc32(0xffffffffu, kBluetoothInputHeader);
  for (std::size_t index = 0; index < crc_offset; ++index) {
    crc = UpdateCrc32(crc, data[index]);
  }

  std::uint32_t report_crc = 0;
  for (std::size_t index = 0; index < sizeof(report_crc); ++index) {
    report_crc |= static_cast<std::uint32_t>(data[crc_offset + index]) << (8 * index);
  }
  return ~crc == report_crc;
}

}  // namespace

bool IsSupportedDevice(std::uint32_t vendor, std::uint32_t product) {
  return vendor == kSonyVendor &&
         (product == kDualSenseProduct || product == kDualSenseEdgeProduct);
}

std::optional<Report> DecodeReport(const std::uint8_t* data, std::size_t size) {
  if (size == 0) return std::nullopt;

  // SDL's PS5SimpleStatePacket_t and PS5StatePacketCommon_t define the layouts.
  // USB and enhanced Bluetooth carry the same state at different offsets.
  if (data[0] == kEnhancedBluetoothReport && size == kEnhancedBluetoothSize) {
    if (!HasValidBluetoothCrc(data)) return std::nullopt;
    return Report{ReportFormat::kBluetoothEnhanced, DecodeState(data + 2, data + 9)};
  }
  if (data[0] != kStandardReport) return std::nullopt;
  if (size == kUsbSize) {
    return Report{ReportFormat::kUsb, DecodeState(data + 1, data + 8)};
  }
  // Windows can return the simple report in a buffer sized for the longest one.
  if (size == kSimpleSize || size == kEnhancedBluetoothSize) {
    return Report{ReportFormat::kBluetoothSimple, DecodeState(data + 1, data + 5)};
  }
  return std::nullopt;
}

const char* FormatName(ReportFormat format) {
  switch (format) {
    case ReportFormat::kUsb:
      return "USB";
    case ReportFormat::kBluetoothSimple:
      return "Bluetooth simple";
    case ReportFormat::kBluetoothEnhanced:
      return "Bluetooth enhanced";
  }
  return "unknown";
}

}  // namespace dualsense
