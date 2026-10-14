# Publica uma versão: gera o instalador, sobe para o Storage do Supabase
# (bucket updates) e registra na tabela releases. Os Tamashis instalados
# veem a versão nova na próxima consulta e avisam na ilha.
#
# Antes: subir a versão em project() no CMakeLists.txt.
# Chave: SUPABASE_SECRET_KEY=sb_secret_... no arquivo .env.release na raiz
#        (fora do git), ou na variável de ambiente de mesmo nome.
# Uso:   powershell -File scripts\release.ps1 -Notes "o que mudou"
param(
    [string]$Notes = ""
)
$ErrorActionPreference = "Stop"

$SupabaseUrl = "https://jubhajgdwgkaogaoxoxf.supabase.co"
$Bucket = "updates"
$MaxBytes = 50MB  # limite por arquivo do plano gratuito

$root = Split-Path $PSScriptRoot -Parent
$key = $env:SUPABASE_SECRET_KEY
$envFile = Join-Path $root ".env.release"
if (-not $key -and (Test-Path $envFile)) {
    foreach ($line in Get-Content $envFile) {
        if ($line -match '^\s*SUPABASE_SECRET_KEY\s*=\s*(.+?)\s*$') { $key = $Matches[1].Trim('"') }
    }
}
if (-not $key -or $key -like "*COLE_AQUI*") {
    throw "Coloque a chave secreta (Settings > API Keys) em .env.release: SUPABASE_SECRET_KEY=sb_secret_..."
}
$headers = @{ apikey = $key }
# Chave antiga (JWT service_role) também vai no Authorization; as novas (sb_secret_) não.
if (-not $key.StartsWith("sb_")) { $headers.Authorization = "Bearer $key" }

$version = (Select-String -Path "$root\CMakeLists.txt" -Pattern 'project\(tamashi VERSION ([0-9.]+)').Matches[0].Groups[1].Value

# Não publica a mesma versão duas vezes: o app compara pela versão.
$existing = Invoke-RestMethod -Headers $headers -Uri "$SupabaseUrl/rest/v1/releases?select=version&version=eq.$version"
if ($existing.Count -gt 0) { throw "A versão $version já foi publicada. Suba a versão no CMakeLists.txt." }

cmd /c "`"$root\scripts\installer.cmd`""
if ($LASTEXITCODE -ne 0) { throw "installer.cmd falhou" }

$setup = "$root\dist\Tamashi-Setup.exe"
$size = (Get-Item $setup).Length
if ($size -gt $MaxBytes) { throw ("Instalador com {0:N1} MB passa do limite de 50 MB do Storage." -f ($size / 1MB)) }
$sha = (Get-FileHash $setup -Algorithm SHA256).Hash.ToLower()

$name = "Tamashi-Setup-$version.exe"
Write-Host ("Enviando $name ({0:N1} MB)..." -f ($size / 1MB))
Invoke-RestMethod -Method Post -Headers ($headers + @{ "x-upsert" = "false" }) `
    -ContentType "application/octet-stream" -InFile $setup `
    -Uri "$SupabaseUrl/storage/v1/object/$Bucket/$name" | Out-Null

$row = @{
    version = $version
    url     = "$SupabaseUrl/storage/v1/object/public/$Bucket/$name"
    sha256  = $sha
    notes   = $Notes
} | ConvertTo-Json
Invoke-RestMethod -Method Post -Headers ($headers + @{ Prefer = "return=minimal" }) `
    -ContentType "application/json; charset=utf-8" -Body ([Text.Encoding]::UTF8.GetBytes($row)) `
    -Uri "$SupabaseUrl/rest/v1/releases" | Out-Null

Write-Host "OK: versão $version publicada ($sha)"
