#ifndef RUNNER_RAW_INPUT_GAMEPAD_H_
#define RUNNER_RAW_INPUT_GAMEPAD_H_

#include <windows.h>

#include <functional>
#include <unordered_map>
#include <vector>

#include "dualsense_controller.h"

// Owns Raw Input device discovery, report dispatch and the last state per handle.
// All callbacks run on the window thread.
class RawInputGamepad {
 public:
  struct Callbacks {
    std::function<void(bool pressed, bool canceled)> xbox_guide;
    std::function<void(const char* button, bool pressed, bool canceled)> button;
    std::function<void(const char* stick, BYTE x, BYTE y, bool reset)> analog;
    std::function<void(int count)> connection;
  };

  explicit RawInputGamepad(Callbacks callbacks);

  bool Register(HWND window);
  void HandleInput(HRAWINPUT input);
  void HandleDeviceChange(WPARAM change, HANDLE handle);
  int dualsense_count() const { return dualsense_count_; }

 private:
  enum class DeviceKind { kOther, kDualSense, kLegacyXboxGuide };

  struct Device {
    DeviceKind kind;
    DWORD vendor;
    DWORD product;
    dualsense::State state{};
    std::optional<dualsense::ReportFormat> format;
    bool logged_unknown_report = false;
    bool xbox_guide = false;
  };

  Device* FindDevice(HANDLE handle);
  void DiscoverDevices();
  bool IsGuideHeld(DeviceKind kind) const;
  void ProcessDualSense(HANDLE handle, Device& device, const BYTE* report,
                        DWORD size, DWORD count);
  void ProcessXboxGuide(Device& device, const BYTE* report, UINT size);

  Callbacks callbacks_;
  bool registered_ = false;
  int dualsense_count_ = 0;
  std::unordered_map<HANDLE, Device> devices_;
  std::vector<BYTE> input_buffer_;
  std::array<HANDLE, 2> stick_owners_{};
};

#endif  // RUNNER_RAW_INPUT_GAMEPAD_H_
