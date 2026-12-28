# Phase J - live F-022 probe (NO WRITE EITHER WAY).
#
# Calls submit_report with an INVALID category against an active target.
# The target-eligibility check runs before category validation, so:
#   * F-022 present  -> "Profile unavailable"   (active target rejected)
#   * F-022 fixed    -> "Invalid report category" (target accepted, no row written)
# Never prints the token or the password.

param(
    [string]$EnvFile = (Join-Path (Split-Path (Split-Path $PSScriptRoot)) '.env')
)

$ErrorActionPreference = 'Stop'

$envVars = @{}
Get-Content $EnvFile | Where-Object { $_ -match '^\s*[A-Za-z0-9_]+\s*=' } | ForEach-Object {
    $k, $v = $_ -split '=', 2
    $envVars[$k.Trim()] = $v.Trim()
}

$url = $envVars['SUPABASE_URL']
$anon = $envVars['SUPABASE_ANON_KEY']
if (-not $url -or -not $anon) {
    Write-Output 'SKIP: SUPABASE_URL / SUPABASE_ANON_KEY not present in .env'
    exit 2
}

function New-Session([string]$email, [string]$password) {
    $body = @{ email = $email; password = $password } | ConvertTo-Json
    Invoke-RestMethod -Method Post -Uri "$url/auth/v1/token?grant_type=password" `
        -Headers @{ apikey = $anon } -ContentType 'application/json' -Body $body
}

$sessionA = New-Session $envVars['PROBE_EMAIL'] $envVars['PROBE_PASSWORD']
$userB = Invoke-RestMethod -Method Get -Uri "$url/auth/v1/user" `
    -Headers @{ apikey = $anon; Authorization = "Bearer $((New-Session $envVars['PROBE_B_EMAIL'] $envVars['PROBE_B_PASSWORD']).access_token)" }

$body = @{
    p_reported_id = $userB.id
    p_report_type = 'phase_j_probe_invalid_category'
    p_description = $null
} | ConvertTo-Json

try {
    $response = Invoke-WebRequest -Method Post -Uri "$url/rest/v1/rpc/submit_report" `
        -Headers @{ apikey = $anon; Authorization = "Bearer $($sessionA.access_token)" } `
        -ContentType 'application/json' -Body $body -UseBasicParsing
    Write-Output ("UNEXPECTED SUCCESS: HTTP {0} - a report may have been written; inspect manually" -f $response.StatusCode)
} catch {
    $status = $_.Exception.Response.StatusCode.value__
    $message = ($_.ErrorDetails.Message | ConvertFrom-Json -ErrorAction SilentlyContinue).message
    Write-Output ("submit_report(active target, invalid category): HTTP {0}; server message: {1}" -f $status, $message)
}
