# ============================================================
#  The Curse of the Depths — règle de pare-feu MINIMALE pour servir l'APK au téléphone
#
#  À lancer UNE fois dans un PowerShell « Exécuter en tant qu'administrateur » :
#     powershell -ExecutionPolicy Bypass -File packaging\android_firewall_rule.ps1
#  Pour la retirer :
#     powershell -ExecutionPolicy Bypass -File packaging\android_firewall_rule.ps1 -Remove
#
#  Portée volontairement étroite :
#   - entrant, TCP, UN seul port (8765 par défaut) ;
#   - profil réseau PRIVÉ uniquement (jamais Public / Domaine) ;
#   - adresses distantes = « sous-réseau local » seulement (ton téléphone sur la même box) ;
#   - le pare-feu reste ACTIF ; aucune redirection de port sur la box ; rien d'exposé à Internet.
# ============================================================
param(
    [int]$Port = 8765,
    [switch]$Remove
)
$name = "The Curse of the Depths - APK (LAN)"
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { throw "Lance ce script dans un PowerShell administrateur (clic droit > Exécuter en tant qu'administrateur)." }

Get-NetFirewallRule -DisplayName $name -ErrorAction SilentlyContinue | Remove-NetFirewallRule
if ($Remove) {
    Write-Host "Règle « $name » retirée."
    return
}
New-NetFirewallRule -DisplayName $name -Direction Inbound -Action Allow -Protocol TCP `
    -LocalPort $Port -Profile Private -RemoteAddress LocalSubnet | Out-Null
Write-Host "Règle créée : entrant TCP $Port, profil Privé, sous-réseau local uniquement."
