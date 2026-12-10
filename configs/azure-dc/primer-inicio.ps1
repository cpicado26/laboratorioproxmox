# VM 313 azure-dc: se ejecuta una vez en el primer inicio de sesión (FirstLogonCommands del autounattend).
# Deja la IP fija y OpenSSH con la llave de prox01, para terminar la configuración (AD) por SSH.
$ErrorActionPreference = 'Continue'
Start-Transcript -Path C:\primer-inicio.log

# 1) Red: IP fija 192.168.10.81. DNS público por ahora; al promover a controlador de dominio pasa a 127.0.0.1.
$nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1
New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress 192.168.10.81 -PrefixLength 24 -DefaultGateway 192.168.10.1
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses 1.1.1.1, 8.8.8.8
# Windows tarda en "identificar" la red; mientras tanto no deja cambiarla a Privada (falló así la primera vez).
for ($i = 0; $i -lt 30; $i++) {
    try { Set-NetConnectionProfile -InterfaceIndex $nic.ifIndex -NetworkCategory Private -ErrorAction Stop; break }
    catch { Start-Sleep -Seconds 10 }
}

# 2) OpenSSH Server (incluido en Windows Server 2025) con PowerShell como shell.
if ((Get-WindowsCapability -Online -Name 'OpenSSH.Server*').State -ne 'Installed') {
    Add-WindowsCapability -Online -Name 'OpenSSH.Server~~~~0.0.1.0'
}
Set-Service sshd -StartupType Automatic
Start-Service sshd
New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell -Value 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -PropertyType String -Force
if (-not (Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -DisplayName 'OpenSSH Server (sshd)' -Protocol TCP -LocalPort 22 -Action Allow -Direction Inbound
}
# La regla viene solo para el perfil Privado: abrirla en todos por si la red queda como Pública.
Set-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -Profile Any -Enabled True

# 3) Llave pública de prox01 para los administradores (archivo especial de OpenSSH en Windows).
$llave = Get-Content -Path (Join-Path $PSScriptRoot 'prox01.pub') -Raw
Set-Content -Path C:\ProgramData\ssh\administrators_authorized_keys -Value $llave.Trim() -Encoding ascii
icacls.exe C:\ProgramData\ssh\administrators_authorized_keys /inheritance:r /grant 'Administrators:F' /grant 'SYSTEM:F'

# 4) Permitir ping (útil para diagnosticar desde la LAN).
Enable-NetFirewallRule -Name 'FPS-ICMP4-ERQ-In' -ErrorAction SilentlyContinue

Stop-Transcript
