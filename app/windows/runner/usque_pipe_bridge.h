#ifndef RUNNER_USQUE_PIPE_BRIDGE_H_
#define RUNNER_USQUE_PIPE_BRIDGE_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/event_channel.h>
#include <flutter/event_sink.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <atomic>
#include <deque>
#include <functional>
#include <memory>
#include <mutex>
#include <optional>
#include <string>
#include <thread>

// Bridges Dart's DesktopEngineTransport ("io.github.georgexie2333.usque/engine"
// and "io.github.georgexie2333.usque/engine_events") to usque-engine.exe over
// Windows Named Pipes.
class UsquePipeBridge {
 public:
  static constexpr UINT kCallbackMessage = WM_APP + 0x41;

  UsquePipeBridge(flutter::BinaryMessenger* messenger, HWND window);
  ~UsquePipeBridge();

  UsquePipeBridge(const UsquePipeBridge&) = delete;
  UsquePipeBridge& operator=(const UsquePipeBridge&) = delete;

  std::optional<LRESULT> HandleMessage(UINT message, WPARAM wparam,
                                       LPARAM lparam);

 private:
  void PostToUi(std::function<void()> fn);
  void DrainUiCallbacks();

  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void WaitForPipe(
      const std::wstring& pipe_name, int timeout_ms,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void ExchangeFrame(
      const std::wstring& pipe_name, std::vector<uint8_t> request,
      int timeout_ms,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  void StopEventStream();

  HWND window_;
  std::shared_ptr<std::atomic<bool>> alive_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      method_channel_;
  std::unique_ptr<flutter::EventChannel<flutter::EncodableValue>>
      event_channel_;

  std::mutex ui_mutex_;
  std::deque<std::function<void()>> ui_queue_;

  std::mutex event_mutex_;
  std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> event_sink_;
  std::atomic<bool> event_stop_{false};
  HANDLE event_pipe_handle_ = INVALID_HANDLE_VALUE;
  std::thread event_thread_;
};

#endif  // RUNNER_USQUE_PIPE_BRIDGE_H_
