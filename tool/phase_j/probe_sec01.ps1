# Phase J - live SEC-01 probe (READ-ONLY).
#
# Signs in the two synthetic probe accounts from the git-ignored repository
# .env and asks, as account A, for account B's raw profile coordinates.
# Prints HTTP status and whether values were returned - never the token, the
# password or the coordinates themselves.
#
# Expected AFTER remediation: HTTP 401/403 (permission denied).
# Expected BEFORE remediation: HTTP 200 with non-null latitude/longitude.

param(
    [string]$EnvFile = (Join-Path (Split-Path (Split-Path $PSScriptRoot)) '.env')
)

$ErrorActionPreference = 'Stop'

# Keep the original console encoding so the probe output stays readable.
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

function Invoke-Probe([string]$label, [string]$token, [string]$path) {
    try {
        $response = Invoke-WebRequest -Uri "$url/rest/v1/$path" `
            -Headers @{ apikey = $anon; Authorization = "Bearer $token" } `
            -UseBasicParsing
        $rows = $response.Content | ConvertFrom-Json
        $hasCoords = $false
        foreach ($row in @($rows)) {
            if ($null -ne $row.latitude -or $null -ne $row.longitude) { $hasCoords = $true }
        }
        Write-Output ("{0}: HTTP {1}; row-count={2}; coordinates-returned={3}" -f `
            $label, $response.StatusCode, @($rows).Count, $hasCoords)
    } catch {
        $status = $_.Exception.Response.StatusCode.value__
        Write-Output ("{0}: HTTP {1} (blocked)" -f $label, $status)
    }
}

$sessionA = New-Session $envVars['PROBE_EMAIL'] $envVars['PROBE_PASSWORD']
$sessionB = New-Session $envVars['PROBE_B_EMAIL'] $envVars['PROBE_B_PASSWORD']

# /auth/v1/user is the only field source we need; no token is printed.
$userB = Invoke-RestMethod -Method Get -Uri "$url/auth/v1/user" `
    -Headers @{ apikey = $anon; Authorization = "Bearer $($sessionB.access_token)" }

$idB = $userB.id
Invoke-Probe 'A reads B coordinates (cross-account)' $sessionA.access_token "profiles?select=latitude,longitude&id=eq.$idB"
Invoke-Probe 'A reads B public columns (control)'      $sessionA.access_token "profiles?select=id,display_name,city&id=eq.$idB"
