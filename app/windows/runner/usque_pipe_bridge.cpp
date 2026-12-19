#include "usque_pipe_bridge.h"

#include <commdlg.h>
#include <flutter/event_stream_handler_functions.h>
#include <flutter/standard_method_codec.h>

#include <chrono>
#include <cstdint>
#include <utility>
#include <vector>

namespace {

constexpr uint32_t kMaxFrameBytes = 4 * 1024 * 1024;

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  int len = MultiByteToWideChar(CP_UTF8, 0, utf8.data(),
                                static_cast<int>(utf8.size()), nullptr, 0);
  if (len <= 0) return std::wstring();
  std::wstring wide(static_cast<size_t>(len), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                      wide.data(), len);
  return wide;
}

std::string WideToUtf8(const std::wstring& wide) {
  if (wide.empty()) return std::string();
  int len = WideCharToMultiByte(CP_UTF8, 0, wide.data(),
                                static_cast<int>(wide.size()), nullptr, 0,
                                nullptr, nullptr);
  if (len <= 0) return std::string();
  std::string utf8(static_cast<size_t>(len), '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.data(), static_cast<int>(wide.size()),
                      utf8.data(), len, nullptr, nullptr);
  return utf8;
}

bool WriteAll(HANDLE pipe, const uint8_t* data, size_t size) {
  size_t offset = 0;
  while (offset < size) {
    DWORD chunk = static_cast<DWORD>(
        (std::min)(size - offset, static_cast<size_t>(64 * 1024)));
    DWORD written = 0;
    if (!WriteFile(pipe, data + offset, chunk, &written, nullptr) ||
        written == 0) {
      return false;
    }
    offset += written;
  }
  return true;
}

bool ReadExact(HANDLE pipe, uint8_t* dst, size_t size) {
  size_t offset = 0;
  while (offset < size) {
    DWORD chunk = static_cast<DWORD>(size - offset);
    DWORD read = 0;
    if (!ReadFile(pipe, dst + offset, chunk, &read, nullptr) || read == 0) {
      return false;
    }
    offset += read;
  }
  return true;
}

// The exchange's pipe is opened for overlapped I/O, so a request can never
// block the UI thread (or the request that follows it) for good: a sidecar
// that stops answering the pipe is reported as a timeout instead.
bool ReadExactWithin(HANDLE pipe, uint8_t* dst, size_t size,
                     ULONGLONG deadline) {
  size_t offset = 0;
  while (offset < size) {
    const ULONGLONG now = GetTickCount64();
    if (now >= deadline) return false;
    OVERLAPPED overlapped = {};
    overlapped.hEvent = CreateEventW(nullptr, TRUE, FALSE, nullptr);
    if (overlapped.hEvent == nullptr) return false;
    DWORD read = 0;
    BOOL ok = ReadFile(pipe, dst + offset,
                       static_cast<DWORD>(size - offset), &read, &overlapped);
    if (!ok && GetLastError() == ERROR_IO_PENDING) {
      const auto remaining = static_cast<DWORD>(deadline - now);
      const DWORD waited = WaitForSingleObject(overlapped.hEvent, remaining);
      if (waited != WAIT_OBJECT_0) {
        CancelIoEx(pipe, &overlapped);
        CloseHandle(overlapped.hEvent);
        return false;
      }
      ok = GetOverlappedResult(pipe, &overlapped, &read, FALSE);
    }
    CloseHandle(overlapped.hEvent);
    if (!ok || read == 0) return false;
    offset += read;
  }
  return true;
}

bool WriteAllWithin(HANDLE pipe, const uint8_t* data, size_t size,
                    ULONGLONG deadline) {
  size_t offset = 0;
  while (offset < size) {
    const ULONGLONG now = GetTickCount64();
    if (now >= deadline) return false;
    DWORD chunk = static_cast<DWORD>(
        (std::min)(size - offset, static_cast<size_t>(64 * 1024)));
    OVERLAPPED overlapped = {};
    overlapped.hEvent = CreateEventW(nullptr, TRUE, FALSE, nullptr);
    if (overlapped.hEvent == nullptr) return false;
    DWORD written = 0;
    BOOL ok = WriteFile(pipe, data + offset, chunk, &written, &overlapped);
    if (!ok && GetLastError() == ERROR_IO_PENDING) {
      const auto remaining = static_cast<DWORD>(deadline - now);
      const DWORD waited = WaitForSingleObject(overlapped.hEvent, remaining);
      if (waited != WAIT_OBJECT_0) {
        CancelIoEx(pipe, &overlapped);
        CloseHandle(overlapped.hEvent);
        return false;
      }
      ok = GetOverlappedResult(pipe, &overlapped, &written, FALSE);
    }
    CloseHandle(overlapped.hEvent);
    if (!ok || written == 0) return false;
    offset += written;
  }
  return true;
}

HANDLE ConnectNamedPipeWithRetry(const std::wstring& pipe_name,
                                 int timeout_ms,
                                 DWORD flags = 0) {
  auto deadline = std::chrono::steady_clock::now() +
                  std::chrono::milliseconds(timeout_ms);
  while (true) {
    HANDLE handle = CreateFileW(pipe_name.c_str(), GENERIC_READ | GENERIC_WRITE,
                                0, nullptr, OPEN_EXISTING, flags, nullptr);
    if (handle != INVALID_HANDLE_VALUE) {
      return handle;
    }
    DWORD err = GetLastError();
    auto now = std::chrono::steady_clock::now();
    if (now >= deadline) {
      return INVALID_HANDLE_VALUE;
    }
    if (err == ERROR_PIPE_BUSY) {
      DWORD remaining = static_cast<DWORD>(
          std::chrono::duration_cast<std::chrono::milliseconds>(deadline - now)
              .count());
      WaitNamedPipeW(pipe_name.c_str(), (std::min)(remaining, DWORD{250}));
    } else {
      Sleep(25);
    }
  }
}

std::optional<std::string> PickSavePath(HWND owner, const wchar_t* filter,
                                        const wchar_t* default_name) {
  wchar_t buffer[MAX_PATH] = {};
  wcsncpy_s(buffer, default_name, _TRUNCATE);
  OPENFILENAMEW ofn = {};
  ofn.lStructSize = sizeof(ofn);
  ofn.hwndOwner = owner;
  ofn.lpstrFilter = filter;
  ofn.lpstrFile = buffer;
  ofn.nMaxFile = MAX_PATH;
  ofn.Flags = OFN_OVERWRITEPROMPT | OFN_PATHMUSTEXIST;
  if (!GetSaveFileNameW(&ofn)) {
    return std::nullopt;
  }
  return WideToUtf8(std::wstring(buffer));
}

}  // namespace

UsquePipeBridge::UsquePipeBridge(flutter::BinaryMessenger* messenger,
                                 HWND window)
    : window_(window), alive_(std::make_shared<std::atomic<bool>>(true)) {
  const auto& codec = flutter::StandardMethodCodec::GetInstance();
  method_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger, "io.github.georgexie2333.usque/engine", &codec);
  method_channel_->SetMethodCallHandler(
      [this](
          const flutter::MethodCall<flutter::EncodableValue>& call,
          std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
              result) { HandleMethodCall(call, std::move(result)); });

  event_channel_ =
      std::make_unique<flutter::EventChannel<flutter::EncodableValue>>(
          messenger, "io.github.georgexie2333.usque/engine_events", &codec);
  auto handler = std::make_unique<
      flutter::StreamHandlerFunctions<flutter::EncodableValue>>(
      [this](const flutter::EncodableValue* arguments,
             std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&&
                 events)
          -> std::unique_ptr<
              flutter::StreamHandlerError<flutter::EncodableValue>> {
        StopEventStream();
        std::wstring pipe_name;
        if (arguments) {
          if (const auto* map =
                  std::get_if<flutter::EncodableMap>(arguments)) {
            auto it = map->find(flutter::EncodableValue("pipe_name"));
            if (it != map->end()) {
              if (const auto* s = std::get_if<std::string>(&it->second)) {
                pipe_name = Utf8ToWide(*s);
              }
            }
          }
        }
        if (pipe_name.empty()) {
          return std::make_unique<
              flutter::StreamHandlerError<flutter::EncodableValue>>(
              "INVALID_ARGUMENT", "pipe_name is required", nullptr);
        }

        {
          std::lock_guard<std::mutex> lock(event_mutex_);
          event_sink_ = std::move(events);
          event_stop_.store(false);
        }
        auto alive = alive_;
        event_thread_ = std::thread([this, alive, pipe_name]() {
          HANDLE handle = ConnectNamedPipeWithRetry(pipe_name, 5000);
          if (handle == INVALID_HANDLE_VALUE) {
            PostToUi([this, alive]() {
              if (!alive->load()) return;
              std::lock_guard<std::mutex> lock(event_mutex_);
              if (event_sink_) {
                event_sink_->Error("ENGINE_EVENT_UNAVAILABLE",
                                   "Could not open Usque event pipe.");
              }
            });
            return;
          }
          {
            std::lock_guard<std::mutex> lock(event_mutex_);
            if (event_stop_.load()) {
              CloseHandle(handle);
              return;
            }
            event_pipe_handle_ = handle;
          }

          while (!event_stop_.load() && alive->load()) {
            uint8_t header[4];
            if (!ReadExact(handle, header, 4)) {
              break;
            }
            uint32_t length = (static_cast<uint32_t>(header[0]) << 24) |
                              (static_cast<uint32_t>(header[1]) << 16) |
                              (static_cast<uint32_t>(header[2]) << 8) |
                              static_cast<uint32_t>(header[3]);
            if (length == 0 || length > kMaxFrameBytes) {
              break;
            }
            std::vector<uint8_t> frame(4 + length);
            memcpy(frame.data(), header, 4);
            if (!ReadExact(handle, frame.data() + 4, length)) {
              break;
            }
            PostToUi([this, alive, frame = std::move(frame)]() {
              if (!alive->load()) return;
              std::lock_guard<std::mutex> lock(event_mutex_);
              if (event_sink_ && !event_stop_.load()) {
                event_sink_->Success(flutter::EncodableValue(frame));
              }
            });
          }

          {
            std::lock_guard<std::mutex> lock(event_mutex_);
            if (event_pipe_handle_ == handle) {
              event_pipe_handle_ = INVALID_HANDLE_VALUE;
            }
          }
          CloseHandle(handle);
        });
        return nullptr;
      },
      [this](const flutter::EncodableValue*)
          -> std::unique_ptr<
              flutter::StreamHandlerError<flutter::EncodableValue>> {
        StopEventStream();
        return nullptr;
      });
  event_channel_->SetStreamHandler(std::move(handler));
}

UsquePipeBridge::~UsquePipeBridge() {
  alive_->store(false);
  StopEventStream();
  method_channel_->SetMethodCallHandler(nullptr);
}

void UsquePipeBridge::PostToUi(std::function<void()> fn) {
  {
    std::lock_guard<std::mutex> lock(ui_mutex_);
    ui_queue_.push_back(std::move(fn));
  }
  if (window_) {
    PostMessage(window_, kCallbackMessage, 0, 0);
  }
}

void UsquePipeBridge::DrainUiCallbacks() {
  std::deque<std::function<void()>> local;
  {
    std::lock_guard<std::mutex> lock(ui_mutex_);
    local.swap(ui_queue_);
  }
  while (!local.empty()) {
    auto fn = std::move(local.front());
    local.pop_front();
    if (fn) fn();
  }
}

std::optional<LRESULT> UsquePipeBridge::HandleMessage(UINT message,
                                                      WPARAM wparam,
                                                      LPARAM lparam) {
  if (message == kCallbackMessage) {
    DrainUiCallbacks();
    return 0;
  }
  return std::nullopt;
}

void UsquePipeBridge::StopEventStream() {
  HANDLE handle = INVALID_HANDLE_VALUE;
  {
    std::lock_guard<std::mutex> lock(event_mutex_);
    event_stop_.store(true);
    event_sink_.reset();
    handle = event_pipe_handle_;
  }
  if (handle != INVALID_HANDLE_VALUE) {
    CancelIoEx(handle, nullptr);
  }
  if (event_thread_.joinable()) {
    event_thread_.join();
  }
}

void UsquePipeBridge::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
  if (call.method_name() == "waitForEnginePipe") {
    std::wstring pipe_name;
    int timeout_ms = 30000;
    if (args) {
      auto it = args->find(flutter::EncodableValue("pipe_name"));
      if (it != args->end()) {
        if (const auto* s = std::get_if<std::string>(&it->second)) {
          pipe_name = Utf8ToWide(*s);
        }
      }
      auto tit = args->find(flutter::EncodableValue("timeout_ms"));
      if (tit != args->end()) {
        if (const auto* v = std::get_if<int32_t>(&tit->second)) {
          timeout_ms = *v;
        }
      }
    }
    if (pipe_name.empty()) {
      result->Error("INVALID_ARGUMENT", "pipe_name is required.");
      return;
    }
    WaitForPipe(pipe_name, timeout_ms, std::move(result));
    return;
  }

  if (call.method_name() == "exchangeFrame") {
    std::wstring pipe_name;
    std::vector<uint8_t> request;
    int timeout_ms = 5000;
    if (args) {
      auto it = args->find(flutter::EncodableValue("pipe_name"));
      if (it != args->end()) {
        if (const auto* s = std::get_if<std::string>(&it->second)) {
          pipe_name = Utf8ToWide(*s);
        }
      }
      auto rit = args->find(flutter::EncodableValue("request"));
      if (rit != args->end()) {
        if (const auto* bytes = std::get_if<std::vector<uint8_t>>(&rit->second)) {
          request = *bytes;
        }
      }
      auto tit = args->find(flutter::EncodableValue("timeout_ms"));
      if (tit != args->end()) {
        if (const auto* v = std::get_if<int32_t>(&tit->second)) {
          timeout_ms = *v;
        }
      }
    }
    if (pipe_name.empty() || request.empty()) {
      result->Error("INVALID_ARGUMENT",
                    "pipe_name and request bytes are required.");
      return;
    }
    ExchangeFrame(pipe_name, std::move(request), timeout_ms,
                  std::move(result));
    return;
  }

  if (call.method_name() == "selectDiagnosticsDestination") {
    auto chosen = PickSavePath(window_, L"ZIP Archive (*.zip)\0*.zip\0",
                               L"usque-diagnostics.zip");
    if (chosen) {
      result->Success(flutter::EncodableValue(*chosen));
    } else {
      result->Success();
    }
    return;
  }

  if (call.method_name() == "selectWarpSecretDestination") {
    auto chosen = PickSavePath(window_, L"JSON File (*.json)\0*.json\0",
                               L"usque-warp-secret.json");
    if (chosen) {
      result->Success(flutter::EncodableValue(*chosen));
    } else {
      result->Success();
    }
    return;
  }

  result->NotImplemented();
}

void UsquePipeBridge::WaitForPipe(
    const std::wstring& pipe_name, int timeout_ms,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  auto alive = alive_;
  auto shared_result = std::shared_ptr<
      flutter::MethodResult<flutter::EncodableValue>>(std::move(result));
  std::thread([this, alive, pipe_name, timeout_ms, shared_result]() {
    auto deadline = std::chrono::steady_clock::now() +
                    std::chrono::milliseconds(timeout_ms);
    bool ready = false;
    while (alive->load()) {
      if (WaitNamedPipeW(pipe_name.c_str(), 100) != 0) {
        ready = true;
        break;
      }
      DWORD err = GetLastError();
      if (err == ERROR_SEM_TIMEOUT || err == ERROR_PIPE_BUSY) {
        ready = true;
        break;
      }
      if (std::chrono::steady_clock::now() >= deadline) {
        break;
      }
      Sleep(50);
    }
    PostToUi([alive, ready, shared_result]() {
      if (!alive->load()) return;
      if (ready) {
        shared_result->Success();
      } else {
        shared_result->Error(
            "ENGINE_START_TIMEOUT",
            "The local Usque Engine did not create its Named Pipe in time.");
      }
    });
  }).detach();
}

void UsquePipeBridge::ExchangeFrame(
    const std::wstring& pipe_name, std::vector<uint8_t> request,
    int timeout_ms,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  auto alive = alive_;
  auto shared_result = std::shared_ptr<
      flutter::MethodResult<flutter::EncodableValue>>(std::move(result));
  std::thread([this, alive, pipe_name, timeout_ms,
               request = std::move(request), shared_result]() {
    // Every step is bounded: a sidecar that stops reading or answering its
    // pipe becomes a reported timeout, not a request that never returns.
    const int budget_ms = timeout_ms > 0 ? timeout_ms : 5000;
    const ULONGLONG deadline = GetTickCount64() +
                               static_cast<ULONGLONG>(budget_ms);
    HANDLE pipe = ConnectNamedPipeWithRetry(
        pipe_name,
        (std::min)(budget_ms, 5000),
        FILE_FLAG_OVERLAPPED);
    if (pipe == INVALID_HANDLE_VALUE) {
      PostToUi([alive, shared_result]() {
        if (!alive->load()) return;
        shared_result->Error("ENGINE_IPC_UNAVAILABLE",
                             "Could not connect to the Usque Engine pipe.");
      });
      return;
    }

    if (!WriteAllWithin(pipe, request.data(), request.size(), deadline)) {
      CloseHandle(pipe);
      PostToUi([alive, shared_result]() {
        if (!alive->load()) return;
        shared_result->Error("ENGINE_IPC_TIMEOUT",
                             "The Usque Engine did not take the request in "
                             "time.");
      });
      return;
    }

    uint8_t header[4];
    if (!ReadExactWithin(pipe, header, 4, deadline)) {
      CloseHandle(pipe);
      PostToUi([alive, shared_result]() {
        if (!alive->load()) return;
        shared_result->Error("ENGINE_IPC_TIMEOUT",
                             "The Usque Engine did not answer in time.");
      });
      return;
    }

    uint32_t length = (static_cast<uint32_t>(header[0]) << 24) |
                      (static_cast<uint32_t>(header[1]) << 16) |
                      (static_cast<uint32_t>(header[2]) << 8) |
                      static_cast<uint32_t>(header[3]);
    if (length == 0 || length > kMaxFrameBytes) {
      CloseHandle(pipe);
      PostToUi([alive, shared_result]() {
        if (!alive->load()) return;
        shared_result->Error("ENGINE_IPC_INVALID_RESPONSE",
                             "Usque Engine returned an invalid frame length.");
      });
      return;
    }

    std::vector<uint8_t> response(4 + length);
    memcpy(response.data(), header, 4);
    if (!ReadExactWithin(pipe, response.data() + 4, length, deadline)) {
      CloseHandle(pipe);
      PostToUi([alive, shared_result]() {
        if (!alive->load()) return;
        shared_result->Error("ENGINE_IPC_TIMEOUT",
                             "The Usque Engine did not finish its answer "
                             "in time.");
      });
      return;
    }

    CloseHandle(pipe);
    PostToUi([alive, shared_result, response = std::move(response)]() {
      if (!alive->load()) return;
      shared_result->Success(flutter::EncodableValue(response));
    });
  }).detach();
}
