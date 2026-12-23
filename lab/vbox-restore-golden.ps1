# Reset VM cks-full-tool về snapshot "golden" (xoá mọi thay đổi). Tự tắt VM trước khi restore.
$VB = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
if (& $VB list runningvms | Select-String '"cks-full-tool"') { & $VB controlvm cks-full-tool poweroff; Start-Sleep 3 }
& $VB snapshot cks-full-tool restore golden
Write-Host "Da restore golden. Chay .\vbox-run-vm.ps1"
