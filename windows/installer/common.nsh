!include LogicLib.nsh
!include FileFunc.nsh
!include x64.nsh
!include WinVer.nsh
!include WordFunc.nsh
!define DATA "$APPDATA\SkyWubi"
!define STATE "${DATA}\sky-wubi-state.ini"
!define RIMEKEY "Software\Rime\Weasel"
Var WeaselRoot

Function InvalidateSchemas
  ; Windows timestamps may have one-second resolution. Rebuild only our
  ; compiled configs after a settings change; keep dictionary binaries/DBs.
  Delete "${DATA}\build\qingwubi.schema.yaml"
  Delete "${DATA}\build\qingwubi_learn.schema.yaml"
  Delete "${DATA}\build\qing_wubi_only.schema.yaml"
  Delete "${DATA}\build\qing_wubi_only_learn.schema.yaml"
  Delete "${DATA}\build\qing_pinyin_only.schema.yaml"
  Delete "${DATA}\build\qing_pinyin_only_learn.schema.yaml"
FunctionEnd

Function FindWeasel
  SetRegView 32
  ReadRegStr $WeaselRoot HKLM "${RIMEKEY}" "WeaselRoot"
  ${If} $WeaselRoot == ""
    ${If} ${RunningX64}
      SetRegView 64
      ReadRegStr $WeaselRoot HKLM "${RIMEKEY}" "WeaselRoot"
      SetRegView 32
    ${EndIf}
  ${EndIf}
  IfFileExists "$WeaselRoot\WeaselDeployer.exe" +2 0
    StrCpy $WeaselRoot ""
FunctionEnd

!macro RestoreRegistry PREFIX
  SetRegView 32
  ReadRegStr $0 HKCU "${RIMEKEY}" "RimeUserDir"
  ${If} $0 == "${DATA}"
    ReadINIStr $1 "${STATE}" "previous" "had_userdir"
    ReadINIStr $2 "${STATE}" "previous" "userdir"
    ${If} $1 == "1"
      WriteRegStr HKCU "${RIMEKEY}" "RimeUserDir" "$2"
    ${Else}
      DeleteRegValue HKCU "${RIMEKEY}" "RimeUserDir"
    ${EndIf}
    ReadINIStr $1 "${STATE}" "previous" "had_update"
    ReadINIStr $2 "${STATE}" "previous" "update"
    ${If} $1 == "1"
      WriteRegStr HKCU "${RIMEKEY}\Updates" "CheckForUpdates" "$2"
    ${Else}
      DeleteRegValue HKCU "${RIMEKEY}\Updates" "CheckForUpdates"
    ${EndIf}
  ${EndIf}
!macroend
