#include "flutter_window.h"

#include <optional>

#include <flutter/standard_method_codec.h>

#include <string>
#include <vector>

#include <shlobj.h>
#include <shobjidl.h>

#include "flutter/generated_plugin_registrant.h"

#pragma comment(lib, "ole32.lib")
#pragma comment(lib, "shell32.lib")

namespace {

// Carpeta conocida de Windows (escritorio, menú Inicio...) o vacío si no existe.
std::wstring Carpeta(REFKNOWNFOLDERID id) {
  PWSTR ruta = nullptr;
  std::wstring resultado;
  if (SUCCEEDED(SHGetKnownFolderPath(id, KF_FLAG_DEFAULT, nullptr, &ruta))) resultado = ruta;
  CoTaskMemFree(ruta);
  return resultado;
}

// Cambia el ícono de los accesos directos de Finance (escritorio, menú Inicio y los anclados
// a la barra de tareas o al Inicio) por el del tema. Solo toca los que abren este .exe.
void IconoDeAccesosDirectos(const std::wstring& ico) {
  wchar_t exe[MAX_PATH];
  if (GetModuleFileNameW(nullptr, exe, MAX_PATH) == 0) return;
  std::vector<std::wstring> carpetas;
  for (const auto* id : {&FOLDERID_Desktop, &FOLDERID_PublicDesktop, &FOLDERID_Programs,
                         &FOLDERID_CommonPrograms}) {
    const auto base = Carpeta(*id);
    if (base.empty()) continue;
    carpetas.push_back(base);
    carpetas.push_back(base + L"\\Finance");
  }
  const auto datos = Carpeta(FOLDERID_RoamingAppData);
  if (!datos.empty()) {
    const auto anclados = datos + L"\\Microsoft\\Internet Explorer\\Quick Launch\\User Pinned";
    carpetas.push_back(anclados + L"\\TaskBar");
    carpetas.push_back(anclados + L"\\StartMenu");
  }
  bool cambio = false;
  for (const auto& carpeta : carpetas) {
    WIN32_FIND_DATAW dato;
    HANDLE busqueda = FindFirstFileW((carpeta + L"\\*.lnk").c_str(), &dato);
    if (busqueda == INVALID_HANDLE_VALUE) continue;
    do {
      const std::wstring lnk = carpeta + L"\\" + dato.cFileName;
      IShellLinkW* enlace = nullptr;
      if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                                  IID_PPV_ARGS(&enlace)))) {
        continue;
      }
      IPersistFile* archivo = nullptr;
      if (SUCCEEDED(enlace->QueryInterface(IID_PPV_ARGS(&archivo))) &&
          SUCCEEDED(archivo->Load(lnk.c_str(), STGM_READWRITE))) {
        wchar_t destino[MAX_PATH] = L"";
        wchar_t icono[MAX_PATH] = L"";
        int indice = 0;
        enlace->GetPath(destino, MAX_PATH, nullptr, 0);
        enlace->GetIconLocation(icono, MAX_PATH, &indice);
        if (lstrcmpiW(destino, exe) == 0 && lstrcmpiW(icono, ico.c_str()) != 0 &&
            SUCCEEDED(enlace->SetIconLocation(ico.c_str(), 0)) &&
            SUCCEEDED(archivo->Save(lnk.c_str(), TRUE))) {
          SHChangeNotify(SHCNE_UPDATEITEM, SHCNF_PATHW, lnk.c_str(), nullptr);
          cambio = true;
        }
      }
      if (archivo != nullptr) archivo->Release();
      enlace->Release();
    } while (FindNextFileW(busqueda, &dato));
    FindClose(busqueda);
  }
  // La barra de tareas y el escritorio vuelven a leer los íconos.
  if (cambio) SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nullptr, nullptr);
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

  // La app pide cambiar el ícono de la ventana, la barra de tareas y los accesos directos al
  // elegir un tema (y al abrirse, por si el instalador los dejó con el verde).
  canal_ventana_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "finance/ventana",
      &flutter::StandardMethodCodec::GetInstance());
  canal_ventana_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& llamada,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> resultado) {
        const auto* ruta = std::get_if<std::string>(llamada.arguments());
        if (llamada.method_name() != "icono" || ruta == nullptr) {
          resultado->NotImplemented();
          return;
        }
        // La ruta llega en UTF-8 (puede tener tildes, ej. la carpeta del usuario).
        const int largo = MultiByteToWideChar(CP_UTF8, 0, ruta->c_str(), -1, nullptr, 0);
        std::wstring ancha(static_cast<size_t>(largo), wchar_t{0});
        MultiByteToWideChar(CP_UTF8, 0, ruta->c_str(), -1, ancha.data(), largo);
        HICON grande = static_cast<HICON>(
            LoadImageW(nullptr, ancha.c_str(), IMAGE_ICON, GetSystemMetrics(SM_CXICON),
                       GetSystemMetrics(SM_CYICON), LR_LOADFROMFILE));
        HICON chico = static_cast<HICON>(
            LoadImageW(nullptr, ancha.c_str(), IMAGE_ICON, GetSystemMetrics(SM_CXSMICON),
                       GetSystemMetrics(SM_CYSMICON), LR_LOADFROMFILE));
        HWND ventana = GetHandle();
        if (grande != nullptr) SendMessage(ventana, WM_SETICON, ICON_BIG, reinterpret_cast<LPARAM>(grande));
        if (chico != nullptr) SendMessage(ventana, WM_SETICON, ICON_SMALL, reinterpret_cast<LPARAM>(chico));
        // También afuera: accesos directos del escritorio, menú Inicio y barra de tareas.
        if (grande != nullptr) IconoDeAccesosDirectos(ancha.c_str());
        resultado->Success(flutter::EncodableValue(grande != nullptr));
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
