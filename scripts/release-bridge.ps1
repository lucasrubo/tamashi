# TEMPORÁRIO: ponte para quem ainda usa até a 0.7.8.
#
# Esses Tamashis só procuram atualização na tabela releases do Supabase. Este
# script registra lá a versão já publicada no GitHub, apontando para o arquivo
# do Release: eles baixam, conferem o SHA-256 e, dali em diante, seguem pelo
# GitHub. Quando ninguém mais usar as versões antigas, apague este arquivo, o
# -Bridge do release.ps1, a pasta supabase\ e o projeto no Supabase.
#
# Precisa do repositório público: o app antigo baixa sem login.
# Chave: SUPABASE_SECRET_KEY=sb_secret_... em .env.release (fora do git) ou na
#        variável de ambiente de mesmo nome.
# Uso:   powershell -File scripts\release-bridge.ps1 -Notes "o que mudou"
#        -CheckOnly só confere a chave e se a versão já foi registrada.
param(
    [string]$Notes = "",
    [switch]$CheckOnly
)
$ErrorActionPreference = "Stop"

$SupabaseUrl = "https://jubhajgdwgkaogaoxoxf.supabase.co"
$Repo = "lucasrubo/tamashi"

$root = Split-Path $PSScriptRoot -Parent
$key = $env:SUPABASE_SECRET_KEY
$envFile = Join-Path $root ".env.release"
if (-not $key -and (Test-Path $envFile)) {
    foreach ($line in Get-Content $envFile) {
        if ($line -match '^\s*SUPABASE_SECRET_KEY\s*=\s*(.+?)\s*$') { $key = $Matches[1].Trim('"') }
    }
}
if (-not $key -or $key -like "*COLE_AQUI*") { throw "Falta SUPABASE_SECRET_KEY em .env.release." }
$headers = @{ apikey = $key }
# Chave antiga (JWT service_role) também vai no Authorization; as novas (sb_secret_) não.
if (-not $key.StartsWith("sb_")) { $headers.Authorization = "Bearer $key" }

$version = (Select-String -Path "$root\CMakeLists.txt" -Pattern 'project\(tamashi VERSION ([0-9.]+)').Matches[0].Groups[1].Value
$existing = @(Invoke-RestMethod -Headers $headers -Uri "$SupabaseUrl/rest/v1/releases?select=version&version=eq.$version" | Where-Object { $_ })
if ($existing.Count -gt 0) { throw "A versão $version já está registrada no Supabase." }
if ($CheckOnly) { return }

# Baixa como o app antigo vai baixar (sem login) e confere antes de registrar.
$url = "https://github.com/$Repo/releases/download/v$version/Tamashi-Setup.exe"
$local = (Get-FileHash "$root\dist\Tamashi-Setup.exe" -Algorithm SHA256).Hash.ToLower()
$check = Join-Path $env:TEMP "tamashi-bridge-$version.exe"
$ProgressPreference = "SilentlyContinue"
Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $check
$remote = (Get-FileHash $check -Algorithm SHA256).Hash.ToLower()
Remove-Item $check
if ($remote -ne $local) { throw "O arquivo do Release não é o de dist\ ($remote, esperado $local)." }

$row = @{ version = $version; url = $url; sha256 = $local; notes = $Notes } | ConvertTo-Json
Invoke-RestMethod -Method Post -Headers ($headers + @{ Prefer = "return=minimal" }) `
    -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($row)) `
    -Uri "$SupabaseUrl/rest/v1/releases" | Out-Null
Write-Host "OK: versão $version registrada para os Tamashis antigos"
