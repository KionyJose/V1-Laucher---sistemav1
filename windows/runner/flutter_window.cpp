#include "flutter_window.h"
#include "keyboard_event_guard.h"

#include <optional>
#include <utility>

#include "flutter/generated_plugin_registrant.h"
#include <flutter/standard_method_codec.h>
#include "raw_input_gamepad.h"

// ============================================================================
// CONSTRUTORES E DESTRUTORES
// ============================================================================

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

// ============================================================================
// MÉTODOS DE CICLO DE VIDA
// ============================================================================

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  
  // Configura comunicação com Flutter
  ConfigurarCanalComunicacaoFlutter();
  
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  raw_input_gamepad_.reset();
  canal_botao_guide_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

// ============================================================================
// CONFIGURAÇÃO DO CANAL DE COMUNICAÇÃO COM FLUTTER
// ============================================================================

void FlutterWindow::ConfigurarCanalComunicacaoFlutter() {
  canal_botao_guide_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(),
      "gamepad_guide_button",
      &flutter::StandardMethodCodec::GetInstance());

  canal_botao_guide_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& chamada,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> resultado) {
        if (chamada.method_name() == "registerRawInput") {
          resultado->Success(flutter::EncodableValue(RegistrarEntradaBrutaGamepad()));
        } else {
          resultado->NotImplemented();
        }
      });
}

bool FlutterWindow::RegistrarEntradaBrutaGamepad() {
  if (!raw_input_gamepad_) {
    raw_input_gamepad_ = std::make_unique<RawInputGamepad>(RawInputGamepad::Callbacks{
        [this](bool pressed, bool canceled) {
          EnviarBotaoGuideParaFlutter(pressed, canceled);
        },
        [this](const char* button, bool pressed, bool canceled) {
          EnviarBotaoDualSenseParaFlutter(button, pressed, canceled);
        },
        [this](const char* stick, BYTE x, BYTE y, bool reset) {
          EnviarAnalogicoParaFlutter(stick, x, y, reset);
        },
        [this](int count) { EnviarConexaoDualSenseParaFlutter(count); },
    });
  }

  if (!raw_input_gamepad_->Register(GetHandle())) return false;
  EnviarConexaoDualSenseParaFlutter(raw_input_gamepad_->dualsense_count());
  return true;
}

LRESULT FlutterWindow::MessageHandler(HWND hwnd, UINT const mensagem,
                                       WPARAM const wparam,
                                       LPARAM const lparam) noexcept {
  if (IsStaleAltRepeat(mensagem, wparam, lparam,
                       GetKeyState(VK_LMENU), GetKeyState(VK_RMENU))) {
    return 0;
  }
  if (raw_input_gamepad_) {
    if (mensagem == WM_INPUT) {
      raw_input_gamepad_->HandleInput(reinterpret_cast<HRAWINPUT>(lparam));
      // DefWindowProc must still clean up foreground WM_INPUT messages.
      return Win32Window::MessageHandler(hwnd, mensagem, wparam, lparam);
    }
    if (mensagem == WM_INPUT_DEVICE_CHANGE) {
      raw_input_gamepad_->HandleDeviceChange(wparam, reinterpret_cast<HANDLE>(lparam));
    }
  }
  if (flutter_controller_) {
    std::optional<LRESULT> resultado =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, mensagem, wparam, lparam);
    if (resultado) {
      return *resultado;
    }
  }

  switch (mensagem) {
    case WM_FONTCHANGE:
      if (flutter_controller_) flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, mensagem, wparam, lparam);
}

void FlutterWindow::EnviarBotaoGuideParaFlutter(bool pressed, bool canceled) {
  if (!canal_botao_guide_) return;

  auto args = std::make_unique<flutter::EncodableValue>(flutter::EncodableMap{
      {flutter::EncodableValue("controller"), flutter::EncodableValue("Xbox")},
      {flutter::EncodableValue("byte"), flutter::EncodableValue(12)},
      {flutter::EncodableValue("canceled"), flutter::EncodableValue(canceled)},
  });
  canal_botao_guide_->InvokeMethod(
      pressed ? "onGuideButtonPressed" : "onGuideButtonReleased", std::move(args));
}

void FlutterWindow::EnviarBotaoDualSenseParaFlutter(const char* button, bool pressed,
                                                   bool canceled) {
  if (!canal_botao_guide_) return;

  auto args = std::make_unique<flutter::EncodableValue>(flutter::EncodableMap{
      {flutter::EncodableValue("button"), flutter::EncodableValue(button)},
      {flutter::EncodableValue("pressed"), flutter::EncodableValue(pressed)},
      {flutter::EncodableValue("canceled"), flutter::EncodableValue(canceled)},
  });
  canal_botao_guide_->InvokeMethod("onDualSenseButton", std::move(args));
}

void FlutterWindow::EnviarConexaoDualSenseParaFlutter(int count) {
  if (!canal_botao_guide_) return;

  canal_botao_guide_->InvokeMethod(
      "onDualSenseConnectionChanged", std::make_unique<flutter::EncodableValue>(count));
}

void FlutterWindow::EnviarAnalogicoParaFlutter(const char* nomeStick, BYTE x, BYTE y, bool reset) {
  if (!canal_botao_guide_) return;
  
  // Converter valores BYTE (0-255) do DualSense para SHORT (-32768 a 32767) como no Xbox
  // Centro do DualSense é 128, centro do Xbox é 0
  int valorX = (x - 128) * 256;  // Range: -32768 a 32512
  int valorY = (y - 128) * 256;  // Range: -32768 a 32512
  
  // Normalizar para -1.0 a 1.0 (para compatibilidade, caso necessário)
  double normalizedX = valorX / 32768.0;
  double normalizedY = valorY / 32768.0;
  
  auto argumentos = std::make_unique<flutter::EncodableValue>(
    flutter::EncodableMap{
      {flutter::EncodableValue("stick"), flutter::EncodableValue(nomeStick)},
      {flutter::EncodableValue("x"), flutter::EncodableValue(normalizedX)},
      {flutter::EncodableValue("y"), flutter::EncodableValue(normalizedY)},
      {flutter::EncodableValue("rawX"), flutter::EncodableValue(valorX)},
      {flutter::EncodableValue("rawY"), flutter::EncodableValue(valorY)},
      {flutter::EncodableValue("reset"), flutter::EncodableValue(reset)}
    }
  );
  
  canal_botao_guide_->InvokeMethod("onDualSenseAnalog", std::move(argumentos));
}
