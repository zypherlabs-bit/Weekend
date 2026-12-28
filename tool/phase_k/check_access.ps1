# Phase K - one-shot credential check (never prints a secret).
# Tests the stored Management API tokens and the database password once each.
# Prints only HTTP status / connection outcome.

$ErrorActionPreference = 'Continue'

function Read-EnvFile([string]$path) {
    $vars = @{}
    if (-not (Test-Path $path)) { return $vars }
    Get-Content $path | Where-Object { $_ -match '^\s*[A-Za-z0-9_]+\s*=' } | ForEach-Object {
        $k, $v = $_ -split '=', 2
        $vars[$k.Trim()] = $v.Trim()
    }
    return $vars
}

$envVars = Read-EnvFile (Join-Path (Get-Location) '.env')

# supabase_setup.ps1 uses PowerShell assignments; read values without echoing.
$setup = @{}
if (Test-Path 'supabase_setup.ps1') {
    Get-Content 'supabase_setup.ps1' | ForEach-Object {
        if ($_ -match '^\s*\$([A-Za-z_][A-Za-z0-9_]*)\s*=\s*["'']([^"'']+)["'']') {
            $setup[$matches[1]] = $matches[2]
        }
    }
}

function Test-ManagementToken([string]$label, [string]$token) {
    if (-not $token) { Write-Output ("{0}: not present" -f $label); return }
    try {
        $resp = Invoke-WebRequest -Method Get -Uri 'https://api.supabase.com/v1/projects' `
            -Headers @{ Authorization = "Bearer $token" } -UseBasicParsing -TimeoutSec 30
        $projects = $resp.Content | ConvertFrom-Json
        Write-Output ("{0}: HTTP {1}; projects visible={2}" -f $label, $resp.StatusCode, @($projects).Count)
        @($projects) | ForEach-Object { Write-Output ("  project id={0} name={1} region={2} status={3}" -f $_.id, $_.name, $_.region, $_.status) }
    } catch {
        $status = $_.Exception.Response.StatusCode.value__
        Write-Output ("{0}: HTTP {1} (rejected)" -f $label, $(if ($status) { $status } else { 'no-response' }))
    }
}

Test-ManagementToken 'Management token (.env)' $envVars['SUPABASE_ACCESS_TOKEN']
Test-ManagementToken 'Management token (supabase_setup.ps1)' $setup['AccessToken']

# One database connection attempt against the project's direct host.
if ($setup['ProjectRef'] -and $setup['DbPassword']) {
    $env:PGPASSWORD = $setup['DbPassword']
    $out = & 'C:\Program Files\PostgreSQL\17\bin\psql.exe' -h ("db.{0}.supabase.co" -f $setup['ProjectRef']) `
        -p 5432 -U postgres -d postgres -tAc "select 'db-ok', current_database()" 2>&1
    $code = $LASTEXITCODE
    Remove-Item Env:PGPASSWORD
    if ($code -eq 0) {
        Write-Output ("Database connection (direct host): OK - {0}" -f ($out -join ' '))
    } else {
        $firstLine = ($out | Select-Object -First 1)
        Write-Output ("Database connection (direct host): FAILED - {0}" -f $firstLine)
    }
} else {
    Write-Output 'Database connection: project ref or password not present'
}
