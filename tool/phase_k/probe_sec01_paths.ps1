# Phase K - live SEC-01 alternate-path probe (READ-ONLY).
#
# Asks PostgREST's OpenAPI description (as anon) which exposed relations have
# latitude/longitude columns, then calls the discovery RPCs as a signed-in
# probe account and checks whether any response field exposes coordinates.
# Prints schema metadata only - never the URL, key, token, password or any
# user's coordinates.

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

# --- 1. OpenAPI surface as anon (no user data returned) ---
try {
    $spec = Invoke-RestMethod -Method Get -Uri "$url/rest/v1/" -Headers @{ apikey = $anon }
    $exposed = @()
    foreach ($name in $spec.definitions.PSObject.Properties.Name) {
        $props = $spec.definitions.$name.properties
        if ($null -eq $props) { continue }
        $coordCols = @($props.PSObject.Properties.Name | Where-Object { $_ -in @('latitude', 'longitude') })
        if ($coordCols.Count -gt 0) { $exposed += ("{0} -> {1}" -f $name, ($coordCols -join ',')) }
    }
    Write-Output ("OpenAPI relations exposing coordinate columns: {0}" -f $exposed.Count)
    $exposed | ForEach-Object { Write-Output ("  {0}") -f $_ }
} catch {
    $status = $_.Exception.Response.StatusCode.value__
    Write-Output ("OpenAPI root: HTTP {0} - schema description not exposed with the anon key (skipped)" -f $status)
}

# --- 2. Discovery RPCs as a signed-in probe account ---
$body = @{ email = $envVars['PROBE_EMAIL']; password = $envVars['PROBE_PASSWORD'] } | ConvertTo-Json
$session = Invoke-RestMethod -Method Post -Uri "$url/auth/v1/token?grant_type=password" `
    -Headers @{ apikey = $anon } -ContentType 'application/json' -Body $body
$auth = @{ apikey = $anon; Authorization = "Bearer $($session.access_token)" }

function Invoke-Rpc([string]$fn, $payload) {
    try {
        $response = Invoke-WebRequest -Method Post -Uri "$url/rest/v1/rpc/$fn" `
            -Headers $auth -ContentType 'application/json' -Body ($payload | ConvertTo-Json) -UseBasicParsing
        $rows = $response.Content | ConvertFrom-Json
        $keys = @()
        foreach ($row in @($rows)) {
            if ($row -is [pscustomobject]) {
                $keys += $row.PSObject.Properties.Name | Where-Object { $_ -match '^(latitude|longitude|lat|lon|coords?)$' }
            }
        }
        $keys = @($keys | Sort-Object -Unique)
        Write-Output ("{0}: HTTP {1}; rows={2}; coordinate-like fields={3}" -f `
            $fn, $response.StatusCode, @($rows).Count, ($(if ($keys.Count) { $keys -join ',' } else { 'none' })))
    } catch {
        $status = $_.Exception.Response.StatusCode.value__
        Write-Output ("{0}: HTTP {1} (blocked/error)" -f $fn, $status)
    }
}

$uid = $session.user.id
Invoke-Rpc 'search_profiles' @{
    p_user_id = $uid
    p_genders = $null
    p_age_min = 18
    p_age_max = 100
    p_max_distance_km = 10000
    p_city = $null
    p_relationship_intents = $null
    p_interests = $null
    p_languages = $null
    p_lifestyle = $null
    p_location_mode = 'nearby'
    p_page = 1
    p_page_size = 5
}
Invoke-Rpc 'get_nearby_profiles' @{
    p_user_id = $uid
    p_limit = 5
    p_offset = 0
    p_max_distance_km = 10000
    p_preferred_genders = @()
    p_age_min = 18
    p_age_max = 100
    p_discovery_mode = 'nearby'
    p_last_active_hours = $null
}
