# Install rc_files configs for Windows PowerShell / PowerShell 7+ (and shared
# .emacs, Claude, Antigravity CLI, and Codex configs under $HOME).
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'
$RepoDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

function Test-RcTools {
    if (-not (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
        Write-Warning "oh-my-posh is not installed in PATH."
        Write-Host "  Install (Windows): winget install JanDeDobbeleer.OhMyPosh -s winget" -ForegroundColor Yellow
        Write-Host "  Install (macOS):   brew install jandedobbeleer/oh-my-posh/oh-my-posh" -ForegroundColor Yellow
    }
    if (-not (Get-Command emacs -ErrorAction SilentlyContinue)) {
        $pfEmacs = Get-ChildItem -Path 'C:\Program Files\Emacs\emacs-*\bin\emacs.exe' -ErrorAction SilentlyContinue |
            Sort-Object FullName -Descending | Select-Object -First 1
        if ($pfEmacs) {
            Write-Host "Info: Emacs found at $($pfEmacs.FullName) (not on PATH; add $($pfEmacs.DirectoryName) to PATH for CLI use)." -ForegroundColor Cyan
        } else {
            Write-Warning "emacs is not installed in PATH."
            Write-Host "  Install (Windows): winget install GNU.Emacs" -ForegroundColor Yellow
            Write-Host "  Install (macOS):   brew install --cask emacs" -ForegroundColor Yellow
        }
    }
}

if ($CheckOnly) {
    Test-RcTools
    return
}

$PsSrc = Join-Path $RepoDir 'powershell\Microsoft.PowerShell_profile.ps1'
# On Windows without $env:HOME set, GUI Emacs reads %APPDATA%\.emacs rather than %USERPROFILE%\.emacs.
$EmacsDst = if (-not $env:HOME -and $env:APPDATA) { Join-Path $env:APPDATA '.emacs' } else { Join-Path $HOME '.emacs' }
$Mappings = @(
    @{ Src = $PsSrc; Dst = $PROFILE }
    @{ Src = (Join-Path $RepoDir '.emacs'); Dst = $EmacsDst }
    @{ Src = (Join-Path $RepoDir '.claude.omp.json'); Dst = (Join-Path $HOME '.claude.omp.json') }
    @{ Src = (Join-Path $RepoDir '.antigravity.omp.json'); Dst = (Join-Path $HOME '.antigravity.omp.json') }
    @{ Src = (Join-Path $RepoDir 'claude\settings.json'); Dst = (Join-Path $HOME '.claude\settings.json') }
    @{ Src = (Join-Path $RepoDir 'claude\CLAUDE.md'); Dst = (Join-Path $HOME '.claude\CLAUDE.md') }
    @{ Src = (Join-Path $RepoDir 'antigravity-cli\settings.json'); Dst = (Join-Path $HOME '.gemini\antigravity-cli\settings.json') }
    @{ Src = (Join-Path $RepoDir 'codex\config.toml'); Dst = (Join-Path $HOME '.codex\config.toml') }
    @{ Src = (Join-Path $RepoDir 'codex\AGENTS.md'); Dst = (Join-Path $HOME '.codex\AGENTS.md') }
)

foreach ($m in $Mappings) {
    $src = $m.Src
    $dst = $m.Dst
    if (-not (Test-Path -LiteralPath $src)) {
        Write-Warning "Missing source: $src"
        continue
    }

    $dstDir = Split-Path -Parent $dst
    if (-not (Test-Path -LiteralPath $dstDir)) {
        if ($PSCmdlet.ShouldProcess($dstDir, 'Create directory')) {
            New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
        }
    }

    if (Test-Path -LiteralPath $dst) {
        $item = Get-Item -LiteralPath $dst -Force
        if ($item.LinkType -eq 'SymbolicLink' -and ($item.Target -contains $src)) {
            Write-Host "OK (already linked): $dst -> $src"
            continue
        }
        $bak = "$dst.bak.$Timestamp"
        if ($PSCmdlet.ShouldProcess($dst, "Back up to $bak")) {
            Move-Item -LiteralPath $dst -Destination $bak -Force
            Write-Host "Backed up $dst -> $bak"
        }
    }

    if ($PSCmdlet.ShouldProcess($dst, "Link or copy from $src")) {
        try {
            New-Item -ItemType SymbolicLink -Path $dst -Target $src -ErrorAction Stop | Out-Null
            Write-Host "Linked $dst -> $src"
        } catch {
            Copy-Item -LiteralPath $src -Destination $dst -Force
            Write-Host "Copied $src -> $dst (symlinks require Developer Mode or Admin)"
        }
    }
}

Test-RcTools
