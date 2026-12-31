; Instalador de Finance (Windows).
;
;   powershell -File tool\crear_instalador.ps1
;
; Se instala solo para el usuario actual (no pide permisos de administrador) en
; %LOCALAPPDATA%\Programs\Finance, con accesos directos en el escritorio y en el menú Inicio.
; Los datos NO se guardan aquí (van en %APPDATA%\com.wayner\Finance), así que actualizar o
; desinstalar no los borra.

Unicode true
!include "MUI2.nsh"
!include "FileFunc.nsh"

!ifndef VERSION
  !define VERSION "0.0.0"
!endif
!ifndef ORIGEN
  !define ORIGEN "..\build\windows\x64\runner\Release"
!endif

!define NOMBRE "Finance"
!define EXE "Finance.exe"
!define CLAVE_DESINSTALAR "Software\Microsoft\Windows\CurrentVersion\Uninstall\FinanceFlutter"
; Instalación anterior, cuando la app se llamaba "Finance 2.0".
!define CLAVE_ANTERIOR "Software\Microsoft\Windows\CurrentVersion\Uninstall\Finance2"

Name "${NOMBRE}"
OutFile "Finance-Setup-${VERSION}.exe"
InstallDir "$LOCALAPPDATA\Programs\${NOMBRE}"
InstallDirRegKey HKCU "${CLAVE_DESINSTALAR}" "InstallLocation"
RequestExecutionLevel user
SetCompressor /SOLID lzma

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${NOMBRE}"
VIAddVersionKey "FileDescription" "Instalador de ${NOMBRE}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "CompanyName" "Wayner"
VIAddVersionKey "LegalCopyright" "Wayner"

!define MUI_ICON "..\windows\runner\resources\app_icon.ico"
!define MUI_UNICON "..\windows\runner\resources\app_icon.ico"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\${EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "Abrir ${NOMBRE}"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Spanish"

Section "Instalar"
  ; Si está abierta, cerrarla para poder reemplazar los archivos.
  nsExec::Exec 'taskkill /F /IM "${EXE}"'
  nsExec::Exec 'taskkill /F /IM "Finance2.exe"'
  Sleep 500

  ; Quitar la versión "Finance 2.0" (programa y accesos directos; los datos se conservan y la
  ; app los copia sola a su carpeta nueva la primera vez que abre).
  ReadRegStr $0 HKCU "${CLAVE_ANTERIOR}" "InstallLocation"
  StrCmp $0 "" +3
    ExecWait '"$0\Desinstalar.exe" /S _?=$0'
    RMDir /r "$0"
  Delete "$DESKTOP\Finance 2.0.lnk"
  RMDir /r "$SMPROGRAMS\Finance 2.0"
  DeleteRegKey HKCU "${CLAVE_ANTERIOR}"

  SetOutPath "$INSTDIR"
  File /r "${ORIGEN}\*.*"

  ; Bibliotecas de Visual C++ que necesita la app (por si la otra computadora no las tiene).
  ; (crear_instalador.ps1 las copia de System32 de 64 bits a installer\vc).
  File "vc\*.dll"

  WriteUninstaller "$INSTDIR\Desinstalar.exe"

  CreateShortCut "$DESKTOP\${NOMBRE}.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\${EXE}" 0
  CreateDirectory "$SMPROGRAMS\${NOMBRE}"
  CreateShortCut "$SMPROGRAMS\${NOMBRE}\${NOMBRE}.lnk" "$INSTDIR\${EXE}" "" "$INSTDIR\${EXE}" 0
  CreateShortCut "$SMPROGRAMS\${NOMBRE}\Desinstalar ${NOMBRE}.lnk" "$INSTDIR\Desinstalar.exe"

  WriteRegStr HKCU "${CLAVE_DESINSTALAR}" "DisplayName" "${NOMBRE}"
  WriteRegStr HKCU "${CLAVE_DESINSTALAR}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${CLAVE_DESINSTALAR}" "Publisher" "Wayner"
  WriteRegStr HKCU "${CLAVE_DESINSTALAR}" "DisplayIcon" "$INSTDIR\${EXE}"
  WriteRegStr HKCU "${CLAVE_DESINSTALAR}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${CLAVE_DESINSTALAR}" "UninstallString" '"$INSTDIR\Desinstalar.exe"'
  WriteRegDWORD HKCU "${CLAVE_DESINSTALAR}" "NoModify" 1
  WriteRegDWORD HKCU "${CLAVE_DESINSTALAR}" "NoRepair" 1

  ; Actualización automática desde la app ("Actualizar ahora"): /S /ABRIR la vuelve a abrir.
  ${GetParameters} $1
  ClearErrors
  ${GetOptions} $1 "/ABRIR" $2
  IfErrors +2
    Exec '"$INSTDIR\${EXE}"'
SectionEnd

Section "Uninstall"
  nsExec::Exec 'taskkill /F /IM "${EXE}"'
  Sleep 500
  Delete "$DESKTOP\${NOMBRE}.lnk"
  RMDir /r "$SMPROGRAMS\${NOMBRE}"
  ; Solo la carpeta del programa: los datos (en AppData\Roaming) se conservan.
  RMDir /r "$INSTDIR"
  DeleteRegKey HKCU "${CLAVE_DESINSTALAR}"
SectionEnd
