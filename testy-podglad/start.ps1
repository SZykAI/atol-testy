# Podglad na zywo pulpitu maszyny testowej: TightVNC (tylko 127.0.0.1) + noVNC + tunel Cloudflare (bez konta).
# Adres i haslo wychodza WYLACZNIE zaszyfrowane kluczem publicznym (log jest publiczny).
param([int]$Minuty = 30)
$ErrorActionPreference = 'Stop'
# token tylko do jednego zapisu pliku z adresem; usuwany ze srodowiska ZANIM ruszy VNC/tunel (procesy-dzieci go nie dziedzicza)
$tok = $env:GH_TOKEN
Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue
function Zapisz-Plik($sciezka, $tresc) {
  $b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($tresc))
  $env:GH_TOKEN = $tok
  try { $r = gh api -X PUT "repos/$env:GITHUB_REPOSITORY/contents/$sciezka" -f message="podglad" -f content=$b64 -f branch=main | ConvertFrom-Json }
  finally { Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue }
  return $r.content.sha
}
function Usun-Plik($sciezka, $sha) {
  $env:GH_TOKEN = $tok
  try { gh api -X DELETE "repos/$env:GITHUB_REPOSITORY/contents/$sciezka" -f message="podglad koniec" -f sha=$sha -f branch=main | Out-Null }
  finally { Remove-Item Env:GH_TOKEN -ErrorAction SilentlyContinue }
}
$rng =New-Object System.Security.Cryptography.RNGCryptoServiceProvider
$znaki = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789'
function Los($n) { $b = New-Object byte[] $n; $rng.GetBytes($b); -join ($b | ForEach-Object { $znaki[$_ % $znaki.Length] }) }
$haslo = Los 8
$kat = Join-Path $env:RUNNER_TEMP 'podglad'
New-Item -ItemType Directory -Force $kat | Out-Null

'1/4 TightVNC'
$arg = "SET_USEVNCAUTHENTICATION=1 VALUE_OF_USEVNCAUTHENTICATION=1 SET_PASSWORD=1 VALUE_OF_PASSWORD=$haslo SET_USECONTROLAUTHENTICATION=1 VALUE_OF_USECONTROLAUTHENTICATION=1 SET_CONTROLPASSWORD=1 VALUE_OF_CONTROLPASSWORD=$(Los 8) SET_LOOPBACKONLY=1 VALUE_OF_LOOPBACKONLY=1 SET_ALLOWLOOPBACK=1 VALUE_OF_ALLOWLOOPBACK=1 SET_ACCEPTHTTPCONNECTIONS=1 VALUE_OF_ACCEPTHTTPCONNECTIONS=0"
choco install tightvnc -y --no-progress "--installarguments='$arg'" | Out-Null
Start-Service tvnserver -ErrorAction SilentlyContinue
$ok = $false
for ($i = 0; $i -lt 30 -and -not $ok; $i++) {
  try { $c = New-Object Net.Sockets.TcpClient('127.0.0.1', 5900); $c.Close(); $ok = $true } catch { Start-Sleep -Seconds 2 }
}
if (-not $ok) { throw 'VNC nie nasluchuje na 5900' }
'VNC dziala na 127.0.0.1:5900'

'2/4 noVNC'
python -m pip install --quiet websockify
Invoke-WebRequest 'https://github.com/novnc/noVNC/archive/refs/tags/v1.5.0.zip' -OutFile "$kat\novnc.zip"
Expand-Archive "$kat\novnc.zip" -DestinationPath $kat -Force
$web = Join-Path $kat 'noVNC-1.5.0'
Start-Process python -ArgumentList "-m websockify --web `"$web`" 6080 127.0.0.1:5900" -WindowStyle Hidden
Start-Sleep -Seconds 4

'3/4 tunel'
$cf = Join-Path $kat 'cloudflared.exe'
Invoke-WebRequest 'https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe' -OutFile $cf
Start-Process $cf -ArgumentList 'tunnel --no-autoupdate --url http://127.0.0.1:6080' -RedirectStandardError "$kat\cf.log" -RedirectStandardOutput "$kat\cf.out" -WindowStyle Hidden
$adres = $null
for ($i = 0; $i -lt 40 -and -not $adres; $i++) {
  Start-Sleep -Seconds 2
  if (Test-Path "$kat\cf.log") { $m = [regex]::Match((Get-Content "$kat\cf.log" -Raw), 'https://[a-z0-9-]+\.trycloudflare\.com'); if ($m.Success) { $adres = $m.Value } }
}
if (-not $adres) { throw 'brak adresu tunelu' }

'4/4 gotowe - adres zaszyfrowany'
$tekst = "$adres/vnc.html?autoconnect=1&resize=scale|$haslo"
$szyfr = node testy-podglad\zaszyfruj-tekst.js $tekst
$plik = "podglad/$env:GITHUB_RUN_ID.txt"
$sha = Zapisz-Plik $plik $szyfr
"adres zapisany (zaszyfrowany): $plik"

$koniec = (Get-Date).AddMinutes($Minuty)
while ((Get-Date) -lt $koniec) {
  Start-Sleep -Seconds 60
  "trwa, zostalo minut: $([int]($koniec - (Get-Date)).TotalMinutes)"
}
try { Usun-Plik $plik $sha } catch { 'nie usunieto pliku adresu' }
'koniec czasu'
