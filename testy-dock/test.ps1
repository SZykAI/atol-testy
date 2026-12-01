# Test SZ Dock na czystym Windowsie: dwuklik na SzDock-Setup.exe -> pytanie -> klik "Zainstaluj" -> sprawdzenie instalacji.
# Wynik: kod wyjscia 0 = udany. Log i zrzuty trafiaja do zaszyfrowanej paczki.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms
Add-Type @"
using System.Runtime.InteropServices;
public class Mysz {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(int f, int dx, int dy, int d, int e);
}
"@
$exe = Join-Path $env:RUNNER_TEMP 'dl\SzDock-Setup.exe'
$dest = Join-Path $env:LOCALAPPDATA 'Programs\SZ Dock\SzDock.exe'
function Zrzut($nazwa) { powershell -NoProfile -ExecutionPolicy Bypass -File testy-vm\zrzut.ps1 "zrzuty\$nazwa.png" }
function Znajdz($pid_, $tekst) {
  $c = New-Object System.Windows.Automation.AndCondition(
    (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ProcessIdProperty, $pid_)),
    (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $tekst)))
  return [System.Windows.Automation.AutomationElement]::RootElement.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $c)
}

if (-not (Test-Path $exe)) { throw "brak $exe" }
"plik: $((Get-Item $exe).Length) B"
$p = Start-Process $exe -PassThru
"start procesu $($p.Id)"

$el = $null
for ($i = 0; $i -lt 60 -and -not $el; $i++) { Start-Sleep -Seconds 2; $el = Znajdz $p.Id 'Zainstaluj' }
Zrzut '1-pytanie'
if (-not $el) {
  'NIE znaleziono przycisku Zainstaluj; elementy procesu:'
  $wszystkie = [System.Windows.Automation.AutomationElement]::RootElement.FindAll([System.Windows.Automation.TreeScope]::Descendants,
    (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ProcessIdProperty, $p.Id)))
  foreach ($e in $wszystkie) { "  [$($e.Current.ControlType.ProgrammaticName)] '$($e.Current.Name)'" }
  exit 1
}
$r = $el.Current.BoundingRectangle
$x = [int]($r.X + $r.Width / 2); $y = [int]($r.Y + $r.Height / 2)
"klikam Zainstaluj w ($x,$y)"
[Mysz]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 300
[Mysz]::mouse_event(2, 0, 0, 0, 0); Start-Sleep -Milliseconds 80; [Mysz]::mouse_event(4, 0, 0, 0, 0)

for ($i = 0; $i -lt 60 -and -not (Test-Path $dest); $i++) { Start-Sleep -Seconds 2 }
Start-Sleep -Seconds 8
Zrzut '2-po-instalacji'

$wyniki = [ordered]@{}
$wyniki['exe w Programs\SZ Dock'] = Test-Path $dest
$wyniki['skrot na pulpicie'] = Test-Path (Join-Path ([Environment]::GetFolderPath('DesktopDirectory')) 'SZ Dock.lnk')
$wyniki['skrot w menu Start'] = Test-Path (Join-Path ([Environment]::GetFolderPath('Programs')) 'SZ Dock.lnk')
$wyniki['wpis odinstalowania'] = Test-Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\SZ Dock'
$dock = Get-Process SzDock -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $dest }
$wyniki['Dock uruchomiony po instalacji'] = [bool]$dock
$ok = $true
foreach ($k in $wyniki.Keys) { "$k : $($wyniki[$k])"; if (-not $wyniki[$k]) { $ok = $false } }
Start-Sleep -Seconds 5
Zrzut '3-koniec'
if ($ok) { 'WYNIK: udany'; exit 0 } else { 'WYNIK: nieudany'; exit 1 }
