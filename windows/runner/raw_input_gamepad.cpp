#include "raw_input_gamepad.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <utility>

namespace {

constexpr USHORT kGenericDesktop = 0x01;
constexpr USHORT kJoystick = 0x04;
constexpr USHORT kGamepad = 0x05;
constexpr UINT kInputError = static_cast<UINT>(-1);
constexpr std::size_t kReportOffset =
    offsetof(RAWINPUT, data) + offsetof(RAWHID, bRawData);
constexpr std::array<const char*, 2> kStickNames = {"L", "R"};
constexpr int kAnalogChangeThreshold = 5;

void LogWindowsError(const char* operation, DWORD error) {
  char message[128];
  sprintf_s(message, "[GAMEPAD] %s failed (Win32 %lu)\n", operation, error);
  OutputDebugStringA(message);
}

void LogDualSenseReport(DWORD vendor, DWORD product, BYTE report_id, DWORD size,
                        DWORD count, const char* format) {
  char message[160];
  sprintf_s(message,
            "[GAMEPAD] DualSense %04lX:%04lX report 0x%02X size=%lu count=%lu (%s)\n",
            vendor, product, static_cast<unsigned int>(report_id), size, count, format);
  OutputDebugStringA(message);
}

}  // namespace

RawInputGamepad::RawInputGamepad(Callbacks callbacks)
    : callbacks_(std::move(callbacks)) {}

bool RawInputGamepad::Register(HWND window) {
  if (registered_) return true;

  constexpr DWORD flags = RIDEV_INPUTSINK | RIDEV_DEVNOTIFY;
  const RAWINPUTDEVICE devices[] = {
      {kGenericDesktop, kGamepad, flags, window},
      {kGenericDesktop, kJoystick, flags, window},
  };
  if (!RegisterRawInputDevices(devices, 2, sizeof(RAWINPUTDEVICE))) {
    LogWindowsError("RegisterRawInputDevices", GetLastError());
    return false;
  }

  registered_ = true;
  OutputDebugStringA("[GAMEPAD] Raw Input registered (gamepad and joystick)\n");
  DiscoverDevices();
  return true;
}

void RawInputGamepad::DiscoverDevices() {
  UINT count = 0;
  if (GetRawInputDeviceList(nullptr, &count, sizeof(RAWINPUTDEVICELIST)) == kInputError) {
    LogWindowsError("GetRawInputDeviceList", GetLastError());
    return;
  }

  std::vector<RAWINPUTDEVICELIST> devices(count);
  while (!devices.empty()) {
    const UINT found = GetRawInputDeviceList(devices.data(), &count,
                                             sizeof(RAWINPUTDEVICELIST));
    if (found != kInputError) {
      for (UINT index = 0; index < found; ++index) {
        if (devices[index].dwType == RIM_TYPEHID) FindDevice(devices[index].hDevice);
      }
      return;
    }

    const DWORD error = GetLastError();
    if (error != ERROR_INSUFFICIENT_BUFFER || count <= devices.size()) {
      LogWindowsError("GetRawInputDeviceList", error);
      return;
    }
    devices.resize(count);
  }
}

RawInputGamepad::Device* RawInputGamepad::FindDevice(HANDLE handle) {
  if (!handle) return nullptr;
  const auto known = devices_.find(handle);
  if (known != devices_.end()) return &known->second;

  RID_DEVICE_INFO info{};
  info.cbSize = sizeof(info);
  UINT size = sizeof(info);
  if (GetRawInputDeviceInfoW(handle, RIDI_DEVICEINFO, &info, &size) == kInputError ||
      info.dwType != RIM_TYPEHID) {
    return nullptr;
  }

  const auto& hid = info.hid;
  const bool is_gamepad = hid.usUsagePage == kGenericDesktop && hid.usUsage == kGamepad;
  const bool is_joystick = hid.usUsagePage == kGenericDesktop && hid.usUsage == kJoystick;
  DeviceKind kind = DeviceKind::kOther;
  if ((is_gamepad || is_joystick) &&
      dualsense::IsSupportedDevice(hid.dwVendorId, hid.dwProductId)) {
    kind = DeviceKind::kDualSense;
  } else if (is_gamepad && hid.dwVendorId != 0x054c) {
    // Keep the existing Xbox GUIDE fallback. XInput takes priority in Dart.
    kind = DeviceKind::kLegacyXboxGuide;
  }

  auto& device = devices_.emplace(handle, Device{kind, hid.dwVendorId, hid.dwProductId})
                     .first->second;
  if (is_gamepad || is_joystick) {
    char message[96];
    const char* label = kind == DeviceKind::kDualSense ? "DualSense" : "Raw HID";
    sprintf_s(message, "[GAMEPAD] %s connected (VID=%04lX PID=%04lX usage=0x%02X)\n",
              label, device.vendor, device.product, static_cast<unsigned int>(hid.usUsage));
    OutputDebugStringA(message);
  }
  if (kind == DeviceKind::kDualSense) {
    callbacks_.connection(++dualsense_count_);
  }
  return &device;
}

void RawInputGamepad::HandleInput(HRAWINPUT input) {
  if (!registered_) return;

  UINT size = 0;
  if (GetRawInputData(input, RID_INPUT, nullptr, &size, sizeof(RAWINPUTHEADER)) != 0 ||
      size < kReportOffset) {
    return;
  }

  input_buffer_.resize(size);
  if (GetRawInputData(input, RID_INPUT, input_buffer_.data(), &size,
                      sizeof(RAWINPUTHEADER)) != input_buffer_.size()) {
    return;
  }

  const auto& raw = *reinterpret_cast<const RAWINPUT*>(input_buffer_.data());
  if (raw.header.dwType != RIM_TYPEHID || raw.header.dwSize < kReportOffset ||
      raw.header.dwSize > size) {
    return;
  }
  const auto& hid = raw.data.hid;
  const DWORD report_size = hid.dwSizeHid;
  if (report_size == 0 || hid.dwCount == 0 ||
      hid.dwCount > (raw.header.dwSize - kReportOffset) / report_size) {
    return;
  }

  auto* device = FindDevice(raw.header.hDevice);
  if (!device || device->kind == DeviceKind::kOther) return;

  const BYTE* report = input_buffer_.data() + kReportOffset;
  // WM_INPUT may contain multiple reports. The format belongs to each report.
  for (DWORD index = 0; index < hid.dwCount; ++index, report += report_size) {
    if (device->kind == DeviceKind::kDualSense) {
      ProcessDualSense(raw.header.hDevice, *device, report, report_size, hid.dwCount);
    } else {
      ProcessXboxGuide(*device, report, report_size);
    }
  }
}

bool RawInputGamepad::IsGuideHeld(DeviceKind kind) const {
  return std::any_of(devices_.begin(), devices_.end(), [kind](const auto& entry) {
    const auto& device = entry.second;
    return device.kind == kind &&
           (kind == DeviceKind::kDualSense
                ? (device.state.buttons & dualsense::kGuide) != 0
                : device.xbox_guide);
  });
}

void RawInputGamepad::ProcessDualSense(HANDLE handle, Device& device,
                                       const BYTE* report, DWORD size, DWORD count) {
  const auto decoded = dualsense::DecodeReport(report, size);
  if (!decoded) {
    if (!device.logged_unknown_report) {
      LogDualSenseReport(device.vendor, device.product, report[0], size, count,
                         "unsupported");
      device.logged_unknown_report = true;
    }
    return;
  }

  if (device.format != decoded->format) {
    LogDualSenseReport(device.vendor, device.product, report[0], size, count,
                       dualsense::FormatName(decoded->format));
    device.format = decoded->format;
  }

  const auto previous_buttons = device.state.buttons;
  const auto buttons = decoded->state.buttons;
  const auto changed = previous_buttons ^ buttons;
  if ((changed & dualsense::kGuide) != 0) {
    const bool was_held = IsGuideHeld(DeviceKind::kDualSense);
    device.state.buttons = buttons;
    const bool held = IsGuideHeld(DeviceKind::kDualSense);
    if (held != was_held) callbacks_.button("GUIDE", held, false);
  }
  device.state.buttons = buttons;
  for (std::size_t index = 1; index < dualsense::kButtonNames.size(); ++index) {
    const auto mask = 1u << index;
    if ((changed & mask) != 0) {
      callbacks_.button(dualsense::kButtonNames[index], (buttons & mask) != 0, false);
    }
  }

  for (std::size_t index = 0; index < kStickNames.size(); ++index) {
    const auto current = decoded->state.sticks[index];
    auto& previous = device.state.sticks[index];
    if (std::abs(current.x - previous.x) > kAnalogChangeThreshold ||
        std::abs(current.y - previous.y) > kAnalogChangeThreshold) {
      previous = current;
      stick_owners_[index] = handle;
      callbacks_.analog(kStickNames[index], current.x, current.y, false);
    }
  }
}

void RawInputGamepad::ProcessXboxGuide(Device& device, const BYTE* report, UINT size) {
  if (size != 16) return;  // Existing legacy Xbox GUIDE report layout.
  const bool pressed = (report[12] & 0x04) != 0;
  if (pressed == device.xbox_guide) return;

  const bool was_held = IsGuideHeld(DeviceKind::kLegacyXboxGuide);
  device.xbox_guide = pressed;
  const bool held = IsGuideHeld(DeviceKind::kLegacyXboxGuide);
  if (held != was_held) callbacks_.xbox_guide(held, false);
}

void RawInputGamepad::HandleDeviceChange(WPARAM change, HANDLE handle) {
  if (change == GIDC_ARRIVAL) {
    FindDevice(handle);
    return;
  }
  if (change != GIDC_REMOVAL) return;

  const auto entry = devices_.find(handle);
  if (entry == devices_.end()) return;
  const auto removed = entry->second;
  devices_.erase(entry);
  if (removed.kind == DeviceKind::kLegacyXboxGuide && removed.xbox_guide &&
      !IsGuideHeld(DeviceKind::kLegacyXboxGuide)) {
    callbacks_.xbox_guide(false, true);
  }
  if (removed.kind != DeviceKind::kDualSense) return;

  if ((removed.state.buttons & dualsense::kGuide) != 0 &&
      !IsGuideHeld(DeviceKind::kDualSense)) {
    callbacks_.button("GUIDE", false, true);
  }
  for (std::size_t index = 1; index < dualsense::kButtonNames.size(); ++index) {
    if ((removed.state.buttons & (1u << index)) != 0) {
      callbacks_.button(dualsense::kButtonNames[index], false, true);
    }
  }
  for (std::size_t index = 0; index < stick_owners_.size(); ++index) {
    if (stick_owners_[index] != handle) continue;
    stick_owners_[index] = nullptr;
    callbacks_.analog(kStickNames[index], dualsense::kStickCenter,
                      dualsense::kStickCenter, true);
  }

  OutputDebugStringA("[GAMEPAD] DualSense disconnected\n");
  callbacks_.connection(--dualsense_count_);
}
