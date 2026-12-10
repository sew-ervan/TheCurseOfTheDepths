# ============================================================
#  The Curse of the Depths — distribution de l'APK Android sur le Wi-Fi LOCAL
#
#  Usage (PowerShell, depuis la racine du dépôt) :
#     powershell -ExecutionPolicy Bypass -File packaging\serve_apk_lan.ps1
#     (options : -Port 8765   -Ip 192.168.1.10)
#
#  Sécurité (volontairement minimal) :
#   - écoute UNIQUEMENT sur l'adresse IPv4 privée du PC (jamais 0.0.0.0, jamais Internet) ;
#   - ne sert QUE les fichiers .apk du dossier dist\android (liste blanche, aucun autre fichier
#     du projet n'est accessible, aucune navigation de dossiers, « .. » refusé) ;
#   - GET/HEAD uniquement ; s'arrête avec Ctrl+C (rien ne reste ouvert ensuite).
#  Le pare-feu Windows doit autoriser CE port depuis le réseau local : voir
#  packaging\android_firewall_rule.ps1 (règle « réseau privé + sous-réseau local » seulement).
# ============================================================
param(
    [int]$Port = 8765,
    [string]$Ip = ""
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$dir = Join-Path $root "dist\android"

function Test-PrivateIPv4([string]$a) {
    return ($a -match '^192\.168\.') -or ($a -match '^10\.') -or ($a -match '^172\.(1[6-9]|2[0-9]|3[01])\.')
}

# Adresse LAN : carte active AVEC passerelle par défaut (la box) et adresse privée.
# (écarte les cartes virtuelles : VirtualBox, Hyper-V/WSL, VPN type Hamachi.)
if ($Ip -eq "") {
    $cfg = Get-NetIPConfiguration | Where-Object {
        $_.IPv4DefaultGateway -ne $null -and $_.NetAdapter.Status -eq "Up" -and $_.IPv4Address
    } | Where-Object { Test-PrivateIPv4 $_.IPv4Address[0].IPAddress } | Select-Object -First 1
    if ($null -eq $cfg) { throw "Aucune carte réseau locale (Wi-Fi/Ethernet avec box) trouvée. Passe -Ip a.b.c.d" }
    $Ip = $cfg.IPv4Address[0].IPAddress
}
if (-not (Test-PrivateIPv4 $Ip)) { throw "$Ip n'est pas une adresse de réseau local privé : refus." }
if (-not (Test-Path $dir)) { throw "Dossier introuvable : $dir (exporte d'abord l'APK)." }
$apks = @(Get-ChildItem $dir -Filter *.apk -File)
if ($apks.Count -eq 0) { throw "Aucun .apk dans $dir (exporte d'abord l'APK)." }

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Parse($Ip), $Port)
$listener.Start()
$url = "http://${Ip}:$Port/"
Write-Host ""
Write-Host "  APK servi sur le réseau local :" -ForegroundColor Yellow
Write-Host "     $url" -ForegroundColor Green
foreach ($a in $apks) { Write-Host ("     {0}{1}  ({2:N1} Mo)" -f $url, $a.Name, ($a.Length / 1MB)) }
Write-Host "  Ouvre ce lien dans le navigateur du téléphone (même Wi-Fi). Ctrl+C pour arrêter."
Write-Host ""

function Send-Text($stream, [int]$code, [string]$status, [string]$ctype, [string]$body, [bool]$head) {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($body)
    $hdr = "HTTP/1.1 $code $status`r`nContent-Type: $ctype`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`nX-Content-Type-Options: nosniff`r`n`r`n"
    $h = [System.Text.Encoding]::ASCII.GetBytes($hdr)
    $stream.Write($h, 0, $h.Length)
    if (-not $head) { $stream.Write($bytes, 0, $bytes.Length) }
}

function Get-IndexHtml {
    $items = ""
    foreach ($a in @(Get-ChildItem $dir -Filter *.apk -File)) {
        $n = [System.Net.WebUtility]::HtmlEncode($a.Name)
        $items += "<li><a href='/$([uri]::EscapeDataString($a.Name))'>$n</a> <small>({0:N1} Mo)</small></li>" -f ($a.Length / 1MB)
    }
    return @"
<!doctype html><html lang='fr'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>
<title>The Curse of the Depths — APK</title>
<style>body{font-family:sans-serif;background:#141018;color:#eee;padding:20px;max-width:640px;margin:auto}
a{color:#f5c76a;font-size:1.3em}li{margin:14px 0}ol li{margin:6px 0}small{color:#aaa}</style></head><body>
<h1>The Curse of the Depths</h1><p>Version Android (test, réseau local)</p><ul>$items</ul>
<h3>Installation</h3><ol><li>Touche le fichier .apk pour le télécharger.</li>
<li>Ouvre-le une fois téléchargé (notification ou application Fichiers).</li>
<li>Si Android le demande : autorise « Installer des applications inconnues » pour ton navigateur.</li>
<li>Installe, puis lance le jeu depuis l'écran d'accueil.</li></ol></body></html>
"@
}

try {
    while ($true) {
        $client = $listener.AcceptTcpClient()
        try {
            $client.ReceiveTimeout = 5000
            $stream = $client.GetStream()
            $reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::ASCII, $false, 4096, $true)
            $line = $reader.ReadLine()
            while ($true) { $h = $reader.ReadLine(); if ($null -eq $h -or $h -eq "") { break } }
            if ($null -eq $line) { continue }
            $parts = $line.Split(" ")
            $method = $parts[0]; $path = if ($parts.Count -gt 1) { $parts[1] } else { "/" }
            $peer = $client.Client.RemoteEndPoint
            Write-Host ("{0:HH:mm:ss}  {1}  {2} {3}" -f (Get-Date), $peer, $method, $path)
            $head = $method -eq "HEAD"
            if ($method -ne "GET" -and -not $head) { Send-Text $stream 405 "Method Not Allowed" "text/plain" "405" $head; continue }
            if ($path -eq "/" -or $path -eq "/index.html") {
                Send-Text $stream 200 "OK" "text/html; charset=utf-8" (Get-IndexHtml) $head; continue
            }
            $name = [uri]::UnescapeDataString($path.TrimStart("/").Split("?")[0])
            # Liste blanche : nom de fichier SIMPLE (pas de dossier, pas de ..) se terminant par .apk.
            if ($name -notmatch '^[A-Za-z0-9._-]+\.apk$' -or $name.Contains("..")) {
                Send-Text $stream 404 "Not Found" "text/plain" "404" $head; continue
            }
            $file = Join-Path $dir $name
            if (-not (Test-Path $file -PathType Leaf)) { Send-Text $stream 404 "Not Found" "text/plain" "404" $head; continue }
            $len = (Get-Item $file).Length
            $hdr = "HTTP/1.1 200 OK`r`nContent-Type: application/vnd.android.package-archive`r`nContent-Length: $len`r`nContent-Disposition: attachment; filename=`"$name`"`r`nConnection: close`r`n`r`n"
            $hb = [System.Text.Encoding]::ASCII.GetBytes($hdr)
            $stream.Write($hb, 0, $hb.Length)
            if (-not $head) {
                $fs = [System.IO.File]::OpenRead($file)
                try { $fs.CopyTo($stream, 262144) } finally { $fs.Dispose() }
            }
        } catch {
            Write-Host ("  (connexion interrompue : {0})" -f $_.Exception.Message) -ForegroundColor DarkGray
        } finally {
            $client.Close()
        }
    }
} finally {
    $listener.Stop()
    Write-Host "Serveur arrêté."
}
