# VM 313 azure-dc: después de promover, crea una "empresa de ejemplo" en lab.local para practicar
# la sincronización con Entra ID (Entra Connect / Cloud Sync) y RBAC en Azure.
# Idempotente: se puede ejecutar varias veces.
param([Parameter(Mandatory)] [string] $ClaveUsuarios)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$base = 'DC=lab,DC=local'

# DNS: reenviadores públicos para que el DC (y quien lo use) resuelva internet.
Set-DnsServerForwarder -IPAddress 1.1.1.1, 8.8.8.8

# Unidades organizativas: lo que se sincroniza con Entra ID va en OU=Empresa.
foreach ($ou in 'Empresa') {
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$ou'" -SearchBase $base -SearchScope OneLevel)) {
        New-ADOrganizationalUnit -Name $ou -Path $base
    }
}
foreach ($ou in 'Usuarios', 'Grupos', 'Servidores') {
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$ou'" -SearchBase "OU=Empresa,$base" -SearchScope OneLevel)) {
        New-ADOrganizationalUnit -Name $ou -Path "OU=Empresa,$base"
    }
}

$grupos = 'GG-Infraestructura', 'GG-Desarrollo', 'GG-Finanzas'
foreach ($g in $grupos) {
    if (-not (Get-ADGroup -Filter "Name -eq '$g'")) {
        New-ADGroup -Name $g -GroupScope Global -GroupCategory Security -Path "OU=Grupos,OU=Empresa,$base"
    }
}

$usuarios = @(
    @{ Sam = 'ana.mora';      Nombre = 'Ana';    Apellido = 'Mora';     Depto = 'Infraestructura'; Grupo = 'GG-Infraestructura' },
    @{ Sam = 'luis.vargas';   Nombre = 'Luis';   Apellido = 'Vargas';   Depto = 'Infraestructura'; Grupo = 'GG-Infraestructura' },
    @{ Sam = 'sofia.rojas';   Nombre = 'Sofia';  Apellido = 'Rojas';    Depto = 'Desarrollo';      Grupo = 'GG-Desarrollo' },
    @{ Sam = 'diego.solano';  Nombre = 'Diego';  Apellido = 'Solano';   Depto = 'Desarrollo';      Grupo = 'GG-Desarrollo' },
    @{ Sam = 'maria.jimenez'; Nombre = 'Maria';  Apellido = 'Jimenez';  Depto = 'Finanzas';        Grupo = 'GG-Finanzas' }
)
$clave = ConvertTo-SecureString $ClaveUsuarios -AsPlainText -Force
foreach ($u in $usuarios) {
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($u.Sam)'")) {
        New-ADUser -SamAccountName $u.Sam -UserPrincipalName "$($u.Sam)@lab.local" `
            -Name "$($u.Nombre) $($u.Apellido)" -GivenName $u.Nombre -Surname $u.Apellido `
            -Department $u.Depto -Path "OU=Usuarios,OU=Empresa,$base" `
            -AccountPassword $clave -Enabled $true -PasswordNeverExpires $true
    }
    Add-ADGroupMember -Identity $u.Grupo -Members $u.Sam
}

Get-ADUser -Filter * -SearchBase "OU=Empresa,$base" -Properties Department | Select-Object SamAccountName, Department
