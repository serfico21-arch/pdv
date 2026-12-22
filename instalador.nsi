; Instalador do FCosta Gestor (NSIS). Construído automaticamente pelo GitHub Actions
; (veja .github/workflows/construir-instalador.yml) ou localmente com construir.sh
Unicode true
SetCompressor /SOLID lzma
!include "MUI2.nsh"
!include "x64.nsh"

Var CHROME   ; 2.7.0: caminho do Google Chrome (vazio se não tiver)

!ifndef APP_VERSAO
  !define APP_VERSAO "0.0.0"
!endif
!define APP_NOME "FCosta Gestor"

Name "${APP_NOME}"
OutFile "FCostaGestor-Instalador.exe"
InstallDir "$PROGRAMFILES\FCosta Gestor"
InstallDirRegKey HKLM "Software\FCosta Gestor" "Install_Dir"
RequestExecutionLevel admin
BrandingText "${APP_NOME} ${APP_VERSAO}"

VIProductVersion "${APP_VERSAO}.0"
VIAddVersionKey /LANG=1046 "ProductName" "${APP_NOME}"
VIAddVersionKey /LANG=1046 "CompanyName" "FCosta Gestor"
VIAddVersionKey /LANG=1046 "FileDescription" "Instalador do ${APP_NOME}"
VIAddVersionKey /LANG=1046 "FileVersion" "${APP_VERSAO}"
VIAddVersionKey /LANG=1046 "ProductVersion" "${APP_VERSAO}"
VIAddVersionKey /LANG=1046 "LegalCopyright" "FCosta Gestor"
VIAddVersionKey /LANG=1046 "OriginalFilename" "FCostaGestor-Instalador.exe"
VIAddVersionKey /LANG=1046 "InternalName" "FCostaGestor-Instalador"
VIAddVersionKey /LANG=1046 "Comments" "Instala o FCosta Gestor (sistema de caixa e estoque que abre no navegador)"

!define MUI_ICON "icon.ico"
!define MUI_UNICON "icon.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "modern-wizard.bmp"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_FUNCTION AbrirGestor
!define MUI_FINISHPAGE_RUN_TEXT "Abrir o FCosta Gestor agora"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "PortugueseBR"

; 2.7.0: acha o Google Chrome, para o gestor abrir SEMPRE nele (os dados ficam no navegador;
; navegadores diferentes = dados diferentes).
Function AcharChrome
  StrCpy $CHROME ""
  ${If} ${RunningX64}
    SetRegView 64
    ReadRegStr $CHROME HKLM "SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe" ""
    SetRegView 32
  ${EndIf}
  ${If} $CHROME == ""
    ReadRegStr $CHROME HKLM "SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe" ""
  ${EndIf}
  ${If} $CHROME == ""
    ReadRegStr $CHROME HKCU "SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\chrome.exe" ""
  ${EndIf}
  ${If} $CHROME != ""
  ${AndIfNot} ${FileExists} "$CHROME"
    StrCpy $CHROME ""
  ${EndIf}
  ${If} $CHROME == ""
  ${AndIf} ${FileExists} "$PROGRAMFILES64\Google\Chrome\Application\chrome.exe"
    StrCpy $CHROME "$PROGRAMFILES64\Google\Chrome\Application\chrome.exe"
  ${EndIf}
  ${If} $CHROME == ""
  ${AndIf} ${FileExists} "$PROGRAMFILES32\Google\Chrome\Application\chrome.exe"
    StrCpy $CHROME "$PROGRAMFILES32\Google\Chrome\Application\chrome.exe"
  ${EndIf}
  ${If} $CHROME == ""
  ${AndIf} ${FileExists} "$LOCALAPPDATA\Google\Chrome\Application\chrome.exe"
    StrCpy $CHROME "$LOCALAPPDATA\Google\Chrome\Application\chrome.exe"
  ${EndIf}
FunctionEnd

Function CriarAtalho
  ; $0 = arquivo do atalho
  ${If} $CHROME != ""
    CreateShortcut "$0" "$CHROME" '"$INSTDIR\fcosta-gestor.html"' "$INSTDIR\icon.ico"
  ${Else}
    CreateShortcut "$0" "$INSTDIR\fcosta-gestor.html" "" "$INSTDIR\icon.ico"
  ${EndIf}
FunctionEnd

Function AbrirGestor
  ${If} $CHROME != ""
    Exec '"$CHROME" "$INSTDIR\fcosta-gestor.html"'
  ${Else}
    ExecShell "open" "$INSTDIR\fcosta-gestor.html"
  ${EndIf}
FunctionEnd

Section "Instalar"
  Call AcharChrome
  SetOutPath "$INSTDIR"
  File "fcosta-gestor.html"
  File "icon.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  ; 2.7.0: pasta do backup automático (não é apagada ao desinstalar)
  CreateDirectory "C:\Backup FCosta"

  ; atalhos com o mesmo nome dos antigos: são trocados e passam a abrir no Chrome
  Delete "$DESKTOP\FCosta Gestor.lnk"
  StrCpy $0 "$DESKTOP\FCosta Gestor.lnk"
  Call CriarAtalho
  CreateDirectory "$SMPROGRAMS\FCosta Gestor"
  Delete "$SMPROGRAMS\FCosta Gestor\FCosta Gestor.lnk"
  StrCpy $0 "$SMPROGRAMS\FCosta Gestor\FCosta Gestor.lnk"
  Call CriarAtalho
  CreateShortcut "$SMPROGRAMS\FCosta Gestor\Desinstalar.lnk" "$INSTDIR\Uninstall.exe"

  ${If} $CHROME == ""
    MessageBox MB_OK|MB_ICONINFORMATION "O FCosta Gestor funciona melhor no Google Chrome, e este computador não tem o Chrome.$\r$\n$\r$\nPor enquanto ele vai abrir no navegador padrão. Instale o Google Chrome (google.com/chrome) e rode este instalador de novo, para o gestor abrir sempre no Chrome." /SD IDOK
  ${EndIf}
  WriteRegStr HKLM "Software\FCosta Gestor" "Install_Dir" "$INSTDIR"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "DisplayName" "${APP_NOME}"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "DisplayIcon" "$INSTDIR\icon.ico"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "DisplayVersion" "${APP_VERSAO}"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "Publisher" "FCosta Gestor"
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "NoModify" 1
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "NoRepair" 1
SectionEnd

Section "Uninstall"
  Delete "$DESKTOP\FCosta Gestor.lnk"
  Delete "$SMPROGRAMS\FCosta Gestor\FCosta Gestor.lnk"
  Delete "$SMPROGRAMS\FCosta Gestor\Desinstalar.lnk"
  RMDir "$SMPROGRAMS\FCosta Gestor"
  Delete "$INSTDIR\fcosta-gestor.html"
  Delete "$INSTDIR\icon.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor"
  DeleteRegKey HKLM "Software\FCosta Gestor"
SectionEnd
