# PowerShell $PROFILE (PowerShell 7+ on Windows/macOS/Linux and Windows PowerShell 5.1).

# --- Tool checks & install hints --------------------------------------------
function Get-RcInstallHint {
    param([Parameter(Mandatory)][string]$Tool)
    $onWin = ($PSVersionTable.PSVersion.Major -le 5) -or $IsWindows
    $onMac = ($PSVersionTable.PSVersion.Major -ge 6) -and $IsMacOS

    switch ("$Tool`:$(if ($onWin) { 'win' } elseif ($onMac) { 'mac' } else { 'linux' })") {
        'oh-my-posh:win'   { 'winget install JanDeDobbeleer.OhMyPosh -s winget' }
        'oh-my-posh:mac'   { 'brew install jandedobbeleer/oh-my-posh/oh-my-posh' }
        'oh-my-posh:linux' { 'curl -s https://ohmyposh.dev/install.sh | bash -s -- -d ~/.local/bin' }
        'emacs:win'        { 'winget install GNU.Emacs' }
        'emacs:mac'        { 'brew install --cask emacs' }
        'emacs:linux'      { 'sudo apt-get update && sudo apt-get install -y emacs' }
    }
}

function Test-RcTools {
    if (-not (Get-Command oh-my-posh -ErrorAction SilentlyContinue)) {
        Write-Warning "oh-my-posh is not installed (needed for prompt and claude/agy statusLine)."
        Write-Host ("  Install: " + (Get-RcInstallHint 'oh-my-posh')) -ForegroundColor Yellow
    }
    if (-not (Get-Command emacs -ErrorAction SilentlyContinue)) {
        Write-Warning "emacs is not installed."
        Write-Host ("  Install: " + (Get-RcInstallHint 'emacs')) -ForegroundColor Yellow
    }
}

# --- Prompt (oh-my-posh) --------------------------------------------------
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    $localOmp = Join-Path $HOME '.config/oh-my-posh/catppuccin.omp.json'
    $themeOmp = if ($env:POSH_THEMES_PATH) { Join-Path $env:POSH_THEMES_PATH 'catppuccin.omp.json' } else { '' }
    $ompConfig = if (Test-Path -LiteralPath $localOmp) {
        $localOmp
    } elseif ($themeOmp -and (Test-Path -LiteralPath $themeOmp)) {
        $themeOmp
    } else {
        'https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/catppuccin.omp.json'
    }
    oh-my-posh init pwsh --config $ompConfig | Invoke-Expression
    oh-my-posh notice
    Remove-Variable localOmp, themeOmp, ompConfig -ErrorAction SilentlyContinue
}

Test-RcTools

# --- Claude Code PowerShell tool (Windows) --------------------------------
$env:CLAUDE_CODE_USE_POWERSHELL_TOOL = '1'
if (($PSVersionTable.PSVersion.Major -le 5) -or $IsWindows) {
    if ([Environment]::GetEnvironmentVariable('CLAUDE_CODE_USE_POWERSHELL_TOOL', 'User') -ne '1') {
        [Environment]::SetEnvironmentVariable('CLAUDE_CODE_USE_POWERSHELL_TOOL', '1', 'User')
    }
}

# --- Chocolatey completion (Windows) --------------------------------------
if ($env:ChocolateyInstall) {
    $ChocolateyProfile = Join-Path $env:ChocolateyInstall 'helpers\chocolateyProfile.psm1'
    if (Test-Path -LiteralPath $ChocolateyProfile) {
        Import-Module $ChocolateyProfile
    }
}

# --- Covalent DB SSM tunnels ----------------------------------------------
function dbstage {
    aws ssm start-session `
        --target i-09fd9c7669176b9c4 `
        --document-name AWS-StartPortForwardingSessionToRemoteHost `
        --parameters "host=portal-db-stage-std.cyzwznq8vobl.us-west-1.rds.amazonaws.com,portNumber=1433,localPortNumber=14330"
}

function dbprod {
    aws ssm start-session `
        --target i-09fd9c7669176b9c4 `
        --document-name AWS-StartPortForwardingSessionToRemoteHost `
        --parameters "host=portal-db-std.cyzwznq8vobl.us-west-1.rds.amazonaws.com,portNumber=1433,localPortNumber=14331"
}

# ---- Covalent portal helpers (read-only) --------------------------------
if (-not $env:CM_REGION) { $env:CM_REGION = 'us-west-1' }
if (-not $env:CM_ENV)    { $env:CM_ENV    = 'stage' }

function Get-CmCluster  { "cm-portal-$($env:CM_ENV)" }
function Get-CmLogGroup { "/cm-portal/$($env:CM_ENV)" }
function Get-CmContainer {
    param([string]$Service)
    switch ($Service) {
        'dp-backend'    { 'dp-api' }
        'dl-backend'    { 'dl-api' }
        'quote-backend' { 'quote-api' }
        default         { $Service }
    }
}

function Set-CmEnv {
    param([ValidateSet('dev','stage','prod')][string]$Name)
    if ($Name) { $env:CM_ENV = $Name }
    "CM_ENV=$($env:CM_ENV)  CM_REGION=$($env:CM_REGION)"
}

# --- what's running (§1) -------------------------------------------------
function Get-CmStatus {
    aws ecs describe-services --region $env:CM_REGION --cluster (Get-CmCluster) `
        --services dp-backend dl-backend quote-backend covalent-web dp-services `
        --query 'services[].{svc:serviceName,desired:desiredCount,running:runningCount,rollout:deployments[0].rolloutState}' `
        --output table
}

function Get-CmTask {
    param([Parameter(Mandatory)][string]$Service)
    aws ecs list-tasks --region $env:CM_REGION --cluster (Get-CmCluster) `
        --service-name $Service --desired-status RUNNING `
        --query 'taskArns[0]' --output text
}

function Get-CmImage {
    param([Parameter(Mandatory)][string]$Service)
    $td = aws ecs describe-services --region $env:CM_REGION --cluster (Get-CmCluster) `
            --services $Service --query 'services[0].taskDefinition' --output text
    aws ecs describe-task-definition --region $env:CM_REGION --task-definition $td `
        --query 'taskDefinition.containerDefinitions[].image' --output text
}

# --- shell inside a container (§2) ---------------------------------------
function Enter-CmShell {
    param([Parameter(Mandatory)][string]$Service, [string]$Container)
    if (-not $Container) { $Container = Get-CmContainer $Service }
    $task = Get-CmTask $Service
    if (-not $task -or $task -eq 'None') {
        Write-Error "no running task for $Service in $($env:CM_ENV)"; return
    }
    aws ecs execute-command --region $env:CM_REGION --cluster (Get-CmCluster) `
        --task $task --container $Container --interactive --command "/bin/sh"
}

# --- health (§4) ---------------------------------------------------------
function Get-CmHealth {
    @(
        @{ Name = 'portalapi'; Path = '/health' }
        @{ Name = 'dlapi';     Path = '/health' }
        @{ Name = 'customer';  Path = '/api/health' }
    ) | ForEach-Object {
        $url = "https://$($_.Name).$($env:CM_ENV).covalent.com$($_.Path)"
        $status = try {
            if ($PSVersionTable.PSVersion.Major -ge 7) {
                (Invoke-WebRequest -Uri $url -SkipHttpErrorCheck -TimeoutSec 10).StatusCode
            } else {
                (Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 10).StatusCode
            }
        } catch {
            if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { $_.Exception.Message }
        }
        [pscustomobject]@{ Service = $_.Name; Status = $status }
    }
}

# --- logs (§5) -----------------------------------------------------------
function Get-CmLog {
    param([string]$Since = '15m')
    aws logs tail (Get-CmLogGroup) --region $env:CM_REGION --format short --since $Since
}
function Get-CmServiceLog {
    param([Parameter(Mandatory)][string]$Container, [string]$Since = '15m')
    aws logs tail (Get-CmLogGroup) --region $env:CM_REGION --format short `
        --since $Since --log-stream-name-prefix "$Container"
}
function Watch-CmLog {
    param([string]$Container)
    if ($Container) {
        aws logs tail (Get-CmLogGroup) --region $env:CM_REGION --format short --follow `
            --log-stream-name-prefix "$Container"
    } else {
        aws logs tail (Get-CmLogGroup) --region $env:CM_REGION --format short --follow
    }
}
function Get-CmErrors {
    param([string]$Since = '1h')
    aws logs tail (Get-CmLogGroup) --region $env:CM_REGION --format short `
        --since $Since --filter-pattern '?Fatal ?Error ?Exception'
}
function Search-CmLog {
    param([Parameter(Mandatory)][string]$Pattern, [string]$Since = '1h')
    aws logs tail (Get-CmLogGroup) --region $env:CM_REGION --format short `
        --since $Since --filter-pattern $Pattern
}

# --- backups (§8) --------------------------------------------------------
function Get-CmDbBackups {
    param([int]$Last = 10)
    $prefix = if ($env:CM_ENV -eq 'prod') { 'dp_db' } else { "dp_db_$($env:CM_ENV)" }
    aws s3 ls "s3://portaldb-backups/$prefix/" --human-readable | Select-Object -Last $Last
}
function Get-CmGraphBackups {
    param([int]$Last = 10)
    aws s3 ls s3://cm-portal-iac-deploy-staging/neo4j/backups/ --human-readable |
        Select-String "$($env:CM_ENV)_neo4j_" | Select-Object -Last $Last
}
function Get-CmGraphSeeds {
    aws s3 ls s3://cm-portal-iac-deploy-staging/neo4j/seed/ --human-readable
}

# --- neo4j host (§8) -----------------------------------------------------
function Get-CmNeo4jId {
    aws ec2 describe-instances --region $env:CM_REGION `
        --filters "Name=tag:Name,Values=cm-portal-$($env:CM_ENV)-neo4j" `
                  "Name=instance-state-name,Values=running" `
        --query 'Reservations[].Instances[].InstanceId' --output text
}
function Enter-CmNeo4j {
    aws ssm start-session --region $env:CM_REGION --target (Get-CmNeo4jId)
}

Set-Alias cmenv    Set-CmEnv
Set-Alias cmstatus Get-CmStatus
Set-Alias cmhealth Get-CmHealth
Set-Alias cmlog    Get-CmLog
Set-Alias cmtail   Watch-CmLog
Set-Alias cmerr    Get-CmErrors
Set-Alias cmsh     Enter-CmShell
Set-Alias cmbak    Get-CmDbBackups

# --- Console encoding & Intelligent Terminal integration ------------------
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

# >>> intelligent-terminal shell-integration >>>
# Auto-generated by Intelligent Terminal. Do not edit between markers.
# Documents is resolved at runtime so this survives OneDrive Known
# Folder Move and is a silent no-op on machines without IT installed.
$__it_subdir = if ($PSVersionTable.PSVersion.Major -le 5) { 'WindowsPowerShell' } else { 'PowerShell' }
$__it_si = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "$__it_subdir\shell-integration_v15.ps1"
if (Test-Path -LiteralPath $__it_si) { . $__it_si }
Remove-Variable __it_subdir, __it_si -ErrorAction SilentlyContinue
# <<< intelligent-terminal shell-integration <<<
