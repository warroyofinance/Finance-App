#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  // Ventana grande y centrada en el área de trabajo (sin la barra de tareas).
  // Win32Window trabaja en unidades lógicas, así que se descuenta la escala de DPI.
  RECT area;
  ::SystemParametersInfo(SPI_GETWORKAREA, 0, &area, 0);
  const double escala = ::GetDpiForSystem() / 96.0;
  const int ancho_disponible = static_cast<int>((area.right - area.left) / escala);
  const int alto_disponible = static_cast<int>((area.bottom - area.top) / escala);
  const int ancho = (std::min)(1440, ancho_disponible - 40);
  const int alto = (std::min)(900, alto_disponible - 40);

  FlutterWindow window(project);
  Win32Window::Point origin(
      static_cast<int>(area.left / escala) + (ancho_disponible - ancho) / 2,
      static_cast<int>(area.top / escala) + (alto_disponible - alto) / 2);
  Win32Window::Size size(ancho, alto);
  if (!window.Create(L"Finance", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
