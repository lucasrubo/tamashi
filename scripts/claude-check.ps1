# Confere o que o Claude (Desktop ou Code) deixa neste PC, para a ilha
# mostrar as sessões: hooks, transcripts e onde fica o login. Só lê; não
# mostra nenhum segredo (do login, só os nomes dos campos).
#
#   powershell -ExecutionPolicy Bypass -File scripts\claude-check.ps1
#
# Teste dos hooks: instala um hook que só grava o que o Claude manda num
# arquivo (com backup do settings.json), você usa uma sessão na aba Code do
# Claude Desktop e roda de novo para ver; depois remove.
#
#   ... -File scripts\claude-check.ps1 -InstallTestHook
#   ... -File scripts\claude-check.ps1 -RemoveTestHook

param([switch]$InstallTestHook, [switch]$RemoveTestHook)

$ErrorActionPreference = 'Stop'
$claude = Join-Path $env:USERPROFILE '.claude'
$settings = Join-Path $claude 'settings.json'
$log = Join-Path $env:TEMP 'tamashi-claude-hook.log'
$marker = 'tamashi-claude-hook'
$events = 'SessionStart', 'UserPromptSubmit', 'PreToolUse', 'PostToolUse', 'Notification', 'Stop', 'SessionEnd'

function Section($title) { Write-Host ''; Write-Host "== $title" -ForegroundColor Cyan }
# Roda uma seção; um erro nela aparece e as outras continuam.
function Run($block) {
    try { & $block } catch { Write-Host "  [erro] $($_.Exception.Message)" -ForegroundColor Red; Write-Host "         linha $($_.InvocationInfo.ScriptLineNumber): $($_.InvocationInfo.Line.Trim())" }
}
function Ok($text) { Write-Host "  [ok] $text" -ForegroundColor Green }
function No($text) { Write-Host "  [--] $text" -ForegroundColor Yellow }
function Info($text) { Write-Host "       $text" }

function Read-Settings {
    if (Test-Path $settings) { return Get-Content $settings -Raw -Encoding UTF8 | ConvertFrom-Json }
    return [pscustomobject]@{}
}
function Write-Settings($obj) {
    $json = $obj | ConvertTo-Json -Depth 32
    [IO.File]::WriteAllText($settings, $json, (New-Object Text.UTF8Encoding $false))
}
# Tira os hooks deste teste (pelo marcador no comando), deixando os outros.
function Without-TestHooks($obj) {
    if (-not $obj.PSObject.Properties['hooks']) { return $obj }
    foreach ($ev in @($obj.hooks.PSObject.Properties.Name)) {
        $kept = @($obj.hooks.$ev | Where-Object { -not (($_.hooks | ForEach-Object { $_.command }) -join ' ').Contains($marker) })
        if ($kept.Count -eq 0) { $obj.hooks.PSObject.Properties.Remove($ev) } else { $obj.hooks.$ev = $kept }
    }
    if (@($obj.hooks.PSObject.Properties).Count -eq 0) { $obj.PSObject.Properties.Remove('hooks') }
    return $obj
}

if ($InstallTestHook -or $RemoveTestHook) {
    New-Item -ItemType Directory -Force $claude | Out-Null
    if (Test-Path $settings) {
        $backup = "$settings.tamashi-$(Get-Date -Format yyyyMMdd-HHmmss).bak"
        Copy-Item $settings $backup
        Write-Host "Backup: $backup"
    }
    $obj = Without-TestHooks (Read-Settings)
    if ($InstallTestHook) {
        if (-not $obj.PSObject.Properties['hooks']) { $obj | Add-Member hooks ([pscustomobject]@{}) }
        # O comando roda no shell do Claude (Git Bash no Windows): sem $ e com
        # o caminho já resolvido. O "#" no fim marca o hook deste teste.
        $cmd = "powershell -NoProfile -Command `"[Console]::In.ReadToEnd() | Add-Content -Encoding utf8 -LiteralPath '$log'`" # $marker"
        foreach ($ev in $events) {
            $entry = [pscustomobject]@{ hooks = @([pscustomobject]@{ type = 'command'; command = $cmd; timeout = 5 }) }
            if ($ev -like '*ToolUse') { $entry | Add-Member matcher '*' }
            $list = @()
            if ($obj.hooks.PSObject.Properties[$ev]) { $list = @($obj.hooks.$ev) }
            $list += $entry
            if ($obj.hooks.PSObject.Properties[$ev]) { $obj.hooks.$ev = $list } else { $obj.hooks | Add-Member $ev $list }
        }
        Write-Settings $obj
        Write-Host "Hook de teste instalado. Feche e abra o Claude Desktop, use uma sessão na aba Code"
        Write-Host "(mande um prompt que leia ou edite um arquivo) e rode este script de novo, sem opções."
    } else {
        Write-Settings $obj
        if (Test-Path $log) { Remove-Item $log }
        Write-Host "Hook de teste removido."
    }
    exit 0
}

Section 'Claude Code (~\.claude)'
Run {
    if (Test-Path $claude) { Ok $claude } else { No "$claude não existe: o Claude Code nunca rodou neste usuário" }
    if (Test-Path $settings) {
        $s = Read-Settings
        Ok 'settings.json'
        $hookNames = if ($s.PSObject.Properties['hooks']) { @($s.hooks.PSObject.Properties.Name) -join ', ' } else { '' }
        if ($hookNames) { Info "hooks já configurados: $hookNames" } else { Info 'sem hooks' }
        if ($s.PSObject.Properties['statusLine']) { Info "statusLine: $($s.statusLine.command)" }
        foreach ($k in 'preferredNotifChannel', 'model') { if ($s.PSObject.Properties[$k]) { Info "${k}: $($s.$k)" } }
    } else { No 'sem settings.json' }
}

Section 'Transcripts (~\.claude\projects)'
Run {
    $projects = Join-Path $claude 'projects'
    if (Test-Path $projects) {
        $files = Get-ChildItem $projects -Recurse -Filter *.jsonl -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending
        if ($files) {
            Ok "$($files.Count) sessões; mais recente: $($files[0].LastWriteTime)"
            # Quem gerou cada sessão (cli, claude-desktop, vscode...) e a versão,
            # pelas últimas linhas dos 10 arquivos mais novos.
            $seen = @{}
            foreach ($f in $files | Select-Object -First 10) {
                foreach ($line in Get-Content $f.FullName -Tail 40 -Encoding UTF8) {
                    # Sem "continue" no catch: no Windows PowerShell ele pode
                    # encerrar o script inteiro, calado.
                    $o = $null
                    try { $o = $line | ConvertFrom-Json } catch { }
                    if ($null -eq $o) { $o = [pscustomobject]@{} }
                    $who = "$($o.entrypoint) $($o.version)".Trim()
                    if ($who -and -not $seen.ContainsKey($who)) { $seen[$who] = $f.Directory.Name }
                    if ($o.message.usage -and -not $seen.ContainsKey('usage')) { $seen['usage'] = ($o.message.usage.PSObject.Properties.Name -join ', ') }
                }
            }
            foreach ($k in $seen.Keys) { if ($k -ne 'usage') { Info "origem: $k  (ex.: $($seen[$k]))" } }
            if ($seen.ContainsKey('usage')) { Ok "uso de tokens nas mensagens: $($seen['usage'])" } else { No 'sem campo usage nas últimas linhas' }
        } else { No 'nenhum .jsonl' }
    } else { No 'pasta projects não existe' }
}

Section 'Login (só nomes dos campos)'
Run {
    $cred = Join-Path $claude '.credentials.json'
    if (Test-Path $cred) {
        try {
            $c = Get-Content $cred -Raw -Encoding UTF8 | ConvertFrom-Json
            Ok ".credentials.json com: $(@($c.PSObject.Properties.Name) -join ', ')"
            foreach ($p in $c.PSObject.Properties) {
                if ($p.Value -is [pscustomobject]) { Info "$($p.Name): $(@($p.Value.PSObject.Properties.Name) -join ', ')" }
            }
        } catch { No '.credentials.json existe mas não é JSON' }
    } else { No 'sem ~\.claude\.credentials.json (o login pode estar no cofre do Windows)' }
    $vault = try { cmdkey /list 2>$null | Select-String -Pattern 'claude|anthropic' } catch { $null }
    if ($vault) { Ok 'credenciais no Gerenciador de Credenciais:'; $vault | ForEach-Object { Info $_.Line.Trim() } } else { Info 'nada com "claude" no Gerenciador de Credenciais' }
}

Section 'Claude Desktop'
Run {
    foreach ($dir in (Join-Path $env:APPDATA 'Claude'), (Join-Path $env:LOCALAPPDATA 'AnthropicClaude')) {
        if (Test-Path $dir) {
            Ok $dir
            Get-ChildItem $dir -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in '.json', '.log' } |
                Select-Object -First 8 | ForEach-Object { Info $_.Name }
        }
    }
    $pkg = try { Get-AppxPackage -Name '*Claude*' -ErrorAction SilentlyContinue } catch { $null }
    if ($pkg) { foreach ($p in $pkg) { Ok "pacote: $($p.Name) $($p.Version)" } }
    $proc = Get-Process -Name 'claude*' -ErrorAction SilentlyContinue
    if ($proc) { Ok "rodando: $(@($proc | Select-Object -ExpandProperty ProcessName -Unique) -join ', ')" } else { Info 'Claude não está aberto agora' }
}

Section 'Hook de teste'
Run {
    if (Test-Path $log) {
        $lines = Get-Content $log -Encoding UTF8 | Where-Object { $_.Trim() }
        Ok "$($lines.Count) eventos recebidos em $log"
        foreach ($line in $lines | Select-Object -Last 15) {
            try {
                $o = $line | ConvertFrom-Json
                $what = @($o.hook_event_name, $o.tool_name, $o.notification_type, $o.message) | Where-Object { $_ }
                Info "$($what -join ' · ')   [$(Split-Path -Leaf $o.cwd)]"
            } catch { Info ($line.Substring(0, [Math]::Min(120, $line.Length))) }
        }
    } elseif ((Test-Path $settings) -and (Get-Content $settings -Raw -Encoding UTF8).Contains($marker)) {
        No 'hook instalado, mas nada recebido ainda (o Claude foi reaberto? usou a aba Code?)'
    } else {
        Info 'não instalado (rode com -InstallTestHook para testar)'
    }
}
Write-Host ''
