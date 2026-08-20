param(
    [Parameter(Mandatory=$true)][string]$JwtSigningKey,
    [Parameter(Mandatory=$true)][string]$DbAdminPassword,
    [Parameter(Mandatory=$true)][string]$VmssAdminPassword,
    [Parameter(Mandatory=$true)][string]$TlsCertSecretId
)

$env:JWT_SIGNING_KEY     = $JwtSigningKey
$env:DB_ADMIN_PASSWORD   = $DbAdminPassword
$env:VMSS_ADMIN_PASSWORD = $VmssAdminPassword

$deployName = "deploy-phase2-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
Write-Host "Deploying: $deployName"
Write-Host "JWT key: $($JwtSigningKey.Length) chars"
Write-Host "TLS cert: $TlsCertSecretId"

az deployment sub create `
    --location japaneast `
    --template-file "$PSScriptRoot\main.bicep" `
    --parameters "$PSScriptRoot\main.bicepparam" `
    --parameters "tlsCertSecretId=$TlsCertSecretId" `
    --name $deployName

Write-Host "Exit code: $LASTEXITCODE"
