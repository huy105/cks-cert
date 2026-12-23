# Bật VM cks-full-tool (VirtualBox, x86_64) headless: 4 CPU, 4GB RAM. SSH: ssh -p 2222 -i D:\vm\cks-lab\id_cks cks@127.0.0.1
$VB = "C:\Program Files\Oracle\VirtualBox\VBoxManage.exe"
& $VB modifyvm cks-full-tool --cpus 4 --memory 4096   # restore snapshot sẽ trả cấu hình cũ, nên áp lại mỗi lần bật
& $VB startvm cks-full-tool --type headless
