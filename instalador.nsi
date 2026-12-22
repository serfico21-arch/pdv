; Instalador do gestor (NSIS). Construído automaticamente pelo GitHub Actions
; (veja .github/workflows/construir-instalador.yml) ou localmente com construir.sh
Unicode true
SetCompressor /SOLID lzma
!include "MUI2.nsh"
!include "x64.nsh"

Var CHROME   ; 2.7.0: caminho do Google Chrome (vazio se não tiver)

!ifndef APP_VERSAO
  !define APP_VERSAO "0.0.0"
!endif
; 2.7.2: o cliente vê "Gestor do Mercado"; FCosta só como fabricante.
; NÃO mudar a pasta de instalação, o nome do fcosta-gestor.html, as chaves do registro nem o nome do .exe:
; os dados do cliente e a atualização dependem deles.
!define APP_NOME "Gestor do Mercado"
!define NOME_ANTIGO "FCosta Gestor"

Name "${APP_NOME}"
OutFile "FCostaGestor-Instalador.exe"
InstallDir "$PROGRAMFILES\FCosta Gestor"
InstallDirRegKey HKLM "Software\FCosta Gestor" "Install_Dir"
RequestExecutionLevel admin
BrandingText "${APP_NOME} ${APP_VERSAO}"

VIProductVersion "${APP_VERSAO}.0"
VIAddVersionKey /LANG=1046 "ProductName" "${APP_NOME}"
VIAddVersionKey /LANG=1046 "CompanyName" "FCosta"
VIAddVersionKey /LANG=1046 "FileDescription" "Instalador do ${APP_NOME}"
VIAddVersionKey /LANG=1046 "FileVersion" "${APP_VERSAO}"
VIAddVersionKey /LANG=1046 "ProductVersion" "${APP_VERSAO}"
VIAddVersionKey /LANG=1046 "LegalCopyright" "FCosta"
VIAddVersionKey /LANG=1046 "OriginalFilename" "FCostaGestor-Instalador.exe"
VIAddVersionKey /LANG=1046 "InternalName" "FCostaGestor-Instalador"
VIAddVersionKey /LANG=1046 "Comments" "Instala o ${APP_NOME} (sistema de caixa e estoque que abre no navegador)"

!define MUI_ICON "icon.ico"
!define MUI_UNICON "icon.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "modern-wizard.bmp"
!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN
!define MUI_FINISHPAGE_RUN_FUNCTION AbrirGestor
!define MUI_FINISHPAGE_RUN_TEXT "Abrir o ${APP_NOME} agora"

!insertmacro MUI_PAGE_WELCOME
; sem a página de escolher pasta: a pasta é sempre a mesma (trocar de pasta confunde e pode separar os dados)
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

; 2.7.2: tira o atalho com o nome antigo, para não ficarem dois ícones iguais
!macro TirarAtalhosAntigos
  Delete "$DESKTOP\${NOME_ANTIGO}.lnk"
  Delete "$SMPROGRAMS\${NOME_ANTIGO}\${NOME_ANTIGO}.lnk"
  Delete "$SMPROGRAMS\${NOME_ANTIGO}\Desinstalar.lnk"
  RMDir "$SMPROGRAMS\${NOME_ANTIGO}"
!macroend

ShowInstDetails nevershow
ShowUninstDetails nevershow

Section "Instalar"
  SetDetailsPrint textonly
  DetailPrint "Instalando o ${APP_NOME}..."
  SetDetailsPrint none
  Call AcharChrome
  SetOutPath "$INSTDIR"
  File "fcosta-gestor.html"
  File "icon.ico"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  ; 2.7.0: pasta do backup automático (não é apagada ao desinstalar)
  ; quem já usa outra pasta (ex.: a antiga C:\Backup FCosta) continua com ela: nada é renomeado nem apagado
  CreateDirectory "C:\Backup do Gestor"

  StrCpy $0 "$DESKTOP\${APP_NOME}.lnk"
  Call CriarAtalho
  CreateDirectory "$SMPROGRAMS\${APP_NOME}"
  StrCpy $0 "$SMPROGRAMS\${APP_NOME}\${APP_NOME}.lnk"
  Call CriarAtalho
  CreateShortcut "$SMPROGRAMS\${APP_NOME}\Desinstalar.lnk" "$INSTDIR\Uninstall.exe"
  ; só tira os antigos se o novo foi criado (nunca deixar o cliente sem ícone)
  ${If} ${FileExists} "$DESKTOP\${APP_NOME}.lnk"
    !insertmacro TirarAtalhosAntigos
    SetShellVarContext all
    !insertmacro TirarAtalhosAntigos
    SetShellVarContext current
  ${EndIf}

  ${If} $CHROME == ""
    MessageBox MB_OK|MB_ICONINFORMATION "O ${APP_NOME} funciona melhor no Google Chrome, e este computador não tem o Chrome.$\r$\n$\r$\nPor enquanto ele vai abrir no navegador padrão. Instale o Google Chrome (google.com/chrome) e rode este instalador de novo, para o gestor abrir sempre no Chrome." /SD IDOK
  ${EndIf}
  WriteRegStr HKLM "Software\FCosta Gestor" "Install_Dir" "$INSTDIR"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "DisplayName" "${APP_NOME}"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "DisplayIcon" "$INSTDIR\icon.ico"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "DisplayVersion" "${APP_VERSAO}"
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "Publisher" "FCosta"
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "NoModify" 1
  WriteRegDWORD HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor" "NoRepair" 1
SectionEnd

Section "Uninstall"
  Delete "$DESKTOP\${APP_NOME}.lnk"
  Delete "$SMPROGRAMS\${APP_NOME}\${APP_NOME}.lnk"
  Delete "$SMPROGRAMS\${APP_NOME}\Desinstalar.lnk"
  RMDir "$SMPROGRAMS\${APP_NOME}"
  !insertmacro TirarAtalhosAntigos
  Delete "$INSTDIR\fcosta-gestor.html"
  Delete "$INSTDIR\icon.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKLM "Software\Microsoft\Windows\CurrentVersion\Uninstall\FCostaGestor"
  DeleteRegKey HKLM "Software\FCosta Gestor"
SectionEnd
