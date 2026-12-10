# VM 313 azure-dc: instala Active Directory y crea el bosque lab.local. Se ejecuta UNA vez (por SSH, como Administrator).
# La clave DSRM (modo de restauración de AD) se pasa como argumento; está en secretos/azure-dc.txt.
#   powershell -File promover-dc.ps1 -ClaveDsrm '<clave>'
# Al terminar, el servidor se reinicia solo (5–10 min) y vuelve como controlador de dominio + DNS.
param([Parameter(Mandatory)] [string] $ClaveDsrm)

Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools

Import-Module ADDSDeployment
Install-ADDSForest `
    -DomainName 'lab.local' `
    -DomainNetbiosName 'LAB' `
    -ForestMode 'WinThreshold' -DomainMode 'WinThreshold' `
    -InstallDns `
    -SafeModeAdministratorPassword (ConvertTo-SecureString $ClaveDsrm -AsPlainText -Force) `
    -NoRebootOnCompletion:$false `
    -Force
