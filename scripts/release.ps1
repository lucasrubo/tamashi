# Publica uma versão nos GitHub Releases, de onde o atualizador do app baixa:
# gera o instalador, cria a tag v<versão> e o Release com o Tamashi-Setup.exe e
# o Tamashi-Setup.exe.sha256.
#
# Antes: subir a versão em project() no CMakeLists.txt, commitar e enviar.
# Precisa do GitHub CLI logado (gh auth login).
# Uso:   powershell -File scripts\release.ps1 -Notes "o que mudou"
#        (uma mudança por linha)
#
# -Bridge: também registra a versão no Supabase, para os Tamashis até a 0.7.8,
# que só procuram atualização lá. Ver scripts\release-bridge.ps1.
param(
    [Parameter(Mandatory = $true)][string]$Notes,
    [switch]$SkipBuild,
    [switch]$Bridge
)
# Continue, não Stop: no PowerShell 5 o stderr de git e gh viraria erro; cada
# passo confere $LASTEXITCODE.
$ErrorActionPreference = "Continue"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

$version = (Select-String -Path "$root\CMakeLists.txt" -Pattern 'project\(tamashi VERSION ([0-9.]+)').Matches[0].Groups[1].Value
$tag = "v$version"

if (git status --porcelain --untracked-files=no) { throw "Há mudanças sem commit; faça o commit antes de publicar." }
gh auth status *> $null
if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI sem login: rode "gh auth login".' }
git rev-parse -q --verify "refs/tags/$tag" *> $null
if ($LASTEXITCODE -eq 0) { throw "A tag $tag já existe. Suba a versão no CMakeLists.txt." }
if ($Bridge) {
    # Confere a chave antes de publicar, para não parar no meio.
    & "$PSScriptRoot\release-bridge.ps1" -CheckOnly
}

if (-not $SkipBuild) {
    cmd /c "`"$root\scripts\installer.cmd`""
    if ($LASTEXITCODE -ne 0) { throw "installer.cmd falhou" }
}
$setup = "$root\dist\Tamashi-Setup.exe"
if (-not (Test-Path $setup)) { throw "Não achei $setup" }
$built = (Get-Item "$root\dist\Tamashi\tamashi.exe").VersionInfo.ProductVersion
if ($built -notlike "$version*") { throw "O instalador é da versão $built, não $version. Gere de novo." }

$sha = (Get-FileHash $setup -Algorithm SHA256).Hash.ToLower()
[IO.File]::WriteAllText("$setup.sha256", "$sha  Tamashi-Setup.exe`n")
$notesFile = Join-Path $env:TEMP "tamashi-notes-$version.md"
[IO.File]::WriteAllText($notesFile, $Notes)

git tag -a $tag -m "Tamashi $version"
if ($LASTEXITCODE -ne 0) { throw "git tag $tag falhou" }
git -c credential.helper= -c 'credential.helper=!gh auth git-credential' push origin $tag
if ($LASTEXITCODE -ne 0) { throw "O envio da tag $tag falhou" }
gh release create $tag $setup "$setup.sha256" --verify-tag --title "Tamashi $version" --notes-file $notesFile
if ($LASTEXITCODE -ne 0) { throw "gh release create falhou" }
Write-Host "OK: versão $version publicada no GitHub ($sha)"

if ($Bridge) { & "$PSScriptRoot\release-bridge.ps1" -Notes $Notes }
