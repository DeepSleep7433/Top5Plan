#include "flutter_window.h"

#include <optional>
#include <stdexcept>
#include <string>

#include <mmsystem.h>

#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Graphics.Imaging.h>
#include <winrt/Windows.Media.Ocr.h>
#include <winrt/Windows.Storage.h>
#include <winrt/Windows.Storage.Streams.h>

#include "flutter/generated_plugin_registrant.h"

namespace {

std::string RecognizeTextWithWindowsOcr(const std::string& path) {
  using namespace winrt;
  using namespace Windows::Graphics::Imaging;
  using namespace Windows::Media::Ocr;
  using namespace Windows::Storage;
  using namespace Windows::Storage::Streams;

  auto file = StorageFile::GetFileFromPathAsync(to_hstring(path)).get();
  auto stream = file.OpenAsync(FileAccessMode::Read).get();
  auto decoder = BitmapDecoder::CreateAsync(stream).get();
  auto bitmap = decoder.GetSoftwareBitmapAsync().get();
  auto engine = OcrEngine::TryCreateFromUserProfileLanguages();
  if (!engine) {
    throw std::runtime_error("Windows OCR language engine unavailable");
  }
  auto result = engine.RecognizeAsync(bitmap).get();
  return to_string(result.Text());
}

void PlayAchievementSound() {
  wchar_t exe_path[MAX_PATH] = {};
  const DWORD length = GetModuleFileNameW(nullptr, exe_path, MAX_PATH);
  if (length == 0 || length >= MAX_PATH) {
    throw std::runtime_error("cannot resolve executable path");
  }
  std::wstring path(exe_path, length);
  const auto slash = path.find_last_of(L"\\");
  if (slash == std::wstring::npos) {
    throw std::runtime_error("cannot resolve asset directory");
  }
  path = path.substr(0, slash + 1) +
         L"data\\flutter_assets\\assets\\sounds\\mission_complete.wav";
  if (PlaySoundW(path.c_str(), nullptr,
                 SND_FILENAME | SND_ASYNC | SND_NODEFAULT) == FALSE) {
    throw std::runtime_error("cannot play achievement sound");
  }
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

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

  ocr_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "com.t5plan.app/ocr",
      &flutter::StandardMethodCodec::GetInstance());
  ocr_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() != "recognizeImage") {
          result->NotImplemented();
          return;
        }
        const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments());
        if (args == nullptr) {
          result->Error("invalid_args", "path is required");
          return;
        }
        auto path_it = args->find(flutter::EncodableValue("path"));
        if (path_it == args->end()) {
          result->Error("invalid_args", "path is required");
          return;
        }
        const auto* path = std::get_if<std::string>(&path_it->second);
        if (path == nullptr || path->empty()) {
          result->Error("invalid_args", "path must be a non-empty string");
          return;
        }
        try {
          flutter::EncodableMap response;
          response[flutter::EncodableValue("text")] =
              flutter::EncodableValue(RecognizeTextWithWindowsOcr(*path));
          result->Success(flutter::EncodableValue(response));
        } catch (const std::exception& e) {
          result->Error("ocr_failed", e.what());
        } catch (...) {
          result->Error("ocr_failed", "Windows OCR failed");
        }
      });

  sound_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "com.t5plan.app/sound",
      &flutter::StandardMethodCodec::GetInstance());
  sound_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() != "playAchievement") {
          result->NotImplemented();
          return;
        }
        try {
          PlayAchievementSound();
          result->Success(flutter::EncodableValue(true));
        } catch (const std::exception& e) {
          result->Error("sound_failed", e.what());
        } catch (...) {
          result->Error("sound_failed", "sound playback failed");
        }
      });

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
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
