# Naciska Ctrl+Shift+Spacja (skrot SZkrO)
Add-Type -Namespace Test -Name Klawiatura -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, System.UIntPtr extra);'
foreach ($k in 0x11, 0x10, 0x20) { [Test.Klawiatura]::keybd_event($k, 0, 0, [UIntPtr]::Zero) }
Start-Sleep -Milliseconds 80
foreach ($k in 0x20, 0x10, 0x11) { [Test.Klawiatura]::keybd_event($k, 0, 2, [UIntPtr]::Zero) }
