# Zrzut calego ekranu do pliku podanego w pierwszym argumencie
param([string]$Plik)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$r = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$obraz = New-Object System.Drawing.Bitmap $r.Width, $r.Height
$g = [System.Drawing.Graphics]::FromImage($obraz)
$g.CopyFromScreen($r.Location, [System.Drawing.Point]::Empty, $r.Size)
$obraz.Save($Plik)
