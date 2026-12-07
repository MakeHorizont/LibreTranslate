Set fso = CreateObject("Scripting.FileSystemObject")
Set shell = CreateObject("WScript.Shell")

repoDir = fso.GetParentFolderName(WScript.ScriptFullName)
trayScript = repoDir & "\tray\libretranslate_tray.ps1"

' Prefer pwsh.exe if installed, otherwise fall back to Windows PowerShell
On Error Resume Next
pwshCheck = shell.Run("where.exe pwsh.exe", 0, True)
On Error GoTo 0

If pwshCheck = 0 Then
    psExe = "pwsh.exe"
Else
    psExe = "powershell.exe"
End If

cmd = psExe & " -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File """ & trayScript & """"
shell.Run cmd, 0, False
