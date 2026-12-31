# ============================================================
# Weekend local real-schema verification runner
# ============================================================
# Rebuilds a disposable PostgreSQL database, replays the real
# migration chain, reproduces the pre-fix defects, applies the
# fixes and runs the SQL + PostgREST assertions.
#
# Requirements (all local, no Supabase project):
#   * PostgreSQL 17 binaries with psql.exe
#   * a running disposable cluster (default port 55432)
#   * PostgREST.exe and a config pointing at the cluster
#   * Python 3 (for local JWT generation)
#
# The script never reads .env and never contacts production.
# ============================================================

param(
    [string]$Psql = $(if ($env:WEEKEND_PSQL) { $env:WEEKEND_PSQL } else { 'C:\Users\Admin\AppData\Local\Temp\opencode\pgsql17\bin\psql.exe' }),
    [int]$Port = 55432,
    [string]$Db = 'weekend_local',
    [string]$PostgrestExe = 'C:\Users\Admin\AppData\Local\Temp\opencode\postgrest\postgrest.exe',
    [string]$PostgrestConf = 'C:\Users\Admin\AppData\Local\Temp\opencode\postgrest\weekend.conf',
    [string]$Python = 'python',
    [string]$Evidence = 'reports/phase_k/evidence/local_real_schema_suite.txt'
)

$ErrorActionPreference = 'Stop'
$script:failures = 0

# Windows sets TEMP/TMP; Linux/macOS set TMPDIR. Fall back to the .NET temp path
# so the harness runs unchanged on a GitHub Actions Ubuntu runner.
$script:tempDir = if ($env:TEMP) {
    $env:TEMP
} elseif ($env:TMPDIR) {
    $env:TMPDIR
} else {
    [System.IO.Path]::GetTempPath()
}

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$sqlDir = $PSScriptRoot
$migrationDir = Join-Path $repo 'supabase\migrations'
if (-not [System.IO.Path]::IsPathRooted($Evidence)) {
    $Evidence = Join-Path $repo $Evidence
}
$evidenceDir = Split-Path -Parent $Evidence
if (-not (Test-Path $evidenceDir)) {
    New-Item -ItemType Directory -Path $evidenceDir -Force | Out-Null
}
Set-Content -Path $Evidence -Value '' -Encoding UTF8

function Write-Log {
    param([string]$Message)
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $Message
    Add-Content -Path $Evidence -Value $line -Encoding UTF8
    Write-Host $line
}

function Invoke-PsqlFile {
    param([string]$File, [string]$Label, [string]$Database = $Db)
    Write-Log "SQL: $Label"
    & $Psql -X -h 127.0.0.1 -p $Port -U postgres -d $Database -v ON_ERROR_STOP=1 -f $File 2>&1 |
        ForEach-Object { $_.ToString() } |
        Tee-Object -FilePath $Evidence -Append |
        Out-Host
    if ($LASTEXITCODE -ne 0) {
        throw "psql failed for $Label (exit $LASTEXITCODE)"
    }
}

function Invoke-PsqlText {
    param([string]$Sql, [string]$Label, [string]$Database = $Db)
    $tmp = Join-Path $script:tempDir ("weekend_harness_{0}.sql" -f ([guid]::NewGuid().ToString('N')))
    Set-Content -Path $tmp -Value $Sql -Encoding UTF8
    try {
        Invoke-PsqlFile -File $tmp -Label $Label -Database $Database
    } finally {
        Remove-Item -Path $tmp -Force -ErrorAction SilentlyContinue
    }
}

function Stop-Postgrest {
    Get-Process postgrest -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 500
}

function Start-Postgrest {
    param([string]$LogSuffix)
    $stdout = Join-Path $script:tempDir ("weekend_postgrest_{0}.out.log" -f $LogSuffix)
    $stderr = Join-Path $script:tempDir ("weekend_postgrest_{0}.err.log" -f $LogSuffix)
    $proc = Start-Process -FilePath $PostgrestExe `
        -ArgumentList $PostgrestConf `
        -WorkingDirectory (Split-Path -Parent $PostgrestExe) `
        -RedirectStandardOutput $stdout `
        -RedirectStandardError $stderr `
        -PassThru
    for ($i = 0; $i -lt 60; $i++) {
        Start-Sleep -Milliseconds 500
        try {
            $r = Invoke-WebRequest -Uri 'http://127.0.0.1:3001/' -UseBasicParsing -TimeoutSec 2
            if ($r.StatusCode -eq 200) {
                Write-Log "PostgREST ready (pid $($proc.Id))"
                return
            }
        } catch {
            if ($proc.HasExited) {
                $err = Get-Content $stderr -Raw -ErrorAction SilentlyContinue
                throw "PostgREST exited early: $err"
            }
        }
    }
    throw 'PostgREST did not become ready within 30 seconds'
}

function Reload-PostgrestSchema {
    Invoke-PsqlText -Sql "notify pgrst, 'reload schema';" -Label 'PostgREST schema reload'
    Start-Sleep -Milliseconds 800
}

function Get-ResponseBody {
    param($Response)
    if ($null -eq $Response) { return '' }
    if ($Response.PSObject.Methods.Name -contains 'GetResponseStream') {
        $reader = New-Object System.IO.StreamReader($Response.GetResponseStream())
        try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
    }
    if ($Response.Content -and $Response.Content.PSObject.Methods.Name -contains 'ReadAsStringAsync') {
        return $Response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
    }
    return [string]$Response
}

function Invoke-RestProbe {
    param(
        [string]$Name,
        [string]$Method,
        [string]$Path,
        [string]$Token,
        [string]$Body
    )
    $headers = @{ 'Accept' = 'application/json' }
    if ($Token) { $headers['Authorization'] = "Bearer $Token" }
    $uri = "http://127.0.0.1:3001$Path"
    $status = 0
    $content = ''
    try {
        $params = @{
            Uri = $uri
            Method = $Method
            Headers = $headers
            UseBasicParsing = $true
            TimeoutSec = 20
        }
        if ((Get-Command Invoke-WebRequest).Parameters.ContainsKey('SkipHttpErrorCheck')) {
            $params['SkipHttpErrorCheck'] = $true
        }
        if ($Body) {
            $params['Body'] = $Body
            $params['ContentType'] = 'application/json'
        }
        $response = Invoke-WebRequest @params
        $status = [int]$response.StatusCode
        $content = [string]$response.Content
    } catch {
        $details = $_.ErrorDetails.Message
        if ($details) {
            $content = $details
        }
        $response = $_.Exception.Response
        if ($null -ne $response) {
            if ($status -eq 0) { $status = [int]$response.StatusCode }
            if (-not $content) {
                try { $content = Get-ResponseBody -Response $response } catch { }
            }
        }
        if (-not $content) {
            $content = $_.Exception.Message
        }
    }
    $singleLine = ($content -replace '\s+', ' ').Trim()
    Write-Log "REST $Name -> HTTP $status | $singleLine"
    return [pscustomobject]@{ Name = $Name; Status = $status; Content = $content }
}

function Assert-RestProbe {
    param(
        [string]$Name,
        $Result,
        [int]$ExpectedStatus,
        [string]$Pattern
    )
    $ok = ($Result.Status -eq $ExpectedStatus)
    if ($ok -and $Pattern) {
        $ok = $Result.Content -match $Pattern
    }
    if ($ok) {
        Write-Log "PASS $Name (HTTP $($Result.Status))"
    } else {
        Write-Log "FAIL $Name (expected HTTP $ExpectedStatus, got $($Result.Status))"
        $script:failures++
    }
}

function Get-Token {
    param([string]$Secret, [string]$Role, [string]$Subject, [string]$Email)
    $jwt = & $Python (Join-Path $sqlDir 'make_jwt.py') $Secret $Role $Subject $Email
    if ($LASTEXITCODE -ne 0 -or -not $jwt) {
        throw "could not generate a local JWT for $Role/$Subject"
    }
    return ($jwt | Select-Object -Last 1).Trim()
}

$uidA = '11111111-1111-1111-1111-111111111111'
$uidB = '22222222-2222-2222-2222-222222222222'
$uidC = '33333333-3333-3333-3333-333333333333'

Write-Log 'Weekend local real-schema verification'
Write-Log "Repository: $repo"
Write-Log ("psql: " + ((& $Psql --version) -join ' '))
Write-Log "Database: $Db on 127.0.0.1:$Port"
Write-Log 'Mode: disposable local PostgreSQL + PostGIS, no Supabase or production access'

try {
    Stop-Postgrest

    Write-Log '--- rebuild database ---'
    Invoke-PsqlText -Sql @"
select pg_terminate_backend(pid) from pg_stat_activity
 where datname = '$Db' and pid <> pg_backend_pid();
drop database if exists $Db with (force);
create database $Db;
"@ -Label "drop/create $Db" -Database 'postgres'

    Invoke-PsqlFile -File (Join-Path $sqlDir '00_bootstrap.sql') -Label 'Supabase-compatible bootstrap'

    Write-Log '--- replay migrations 001-038 ---'
    $baseMigrations = Get-ChildItem (Join-Path $migrationDir '*.sql') |
        Sort-Object Name |
        Where-Object { $_.Name -lt '039' }
    foreach ($migration in $baseMigrations) {
        if ($migration.Name -eq '006_security_fixes.sql') {
            Invoke-PsqlFile -File (Join-Path $sqlDir '01_replay_compat.sql') -Label 'replay compatibility before 006'
        }
        Invoke-PsqlFile -File $migration.FullName -Label $migration.Name
    }

    Invoke-PsqlFile -File (Join-Path $sqlDir '10_fixture.sql') -Label 'fixture'
    Invoke-PsqlFile -File (Join-Path $sqlDir '15_pre_fix_probes.sql') -Label 'pre-fix probes'

    Write-Log '--- REST pre-fix reproduction (039/040 not applied yet) ---'
    Start-Postgrest -LogSuffix 'pre'
    Reload-PostgrestSchema

    $jwtSecret = (Select-String -Path $PostgrestConf -Pattern '^jwt-secret\s*=\s*"(.*)"').Matches[0].Groups[1].Value
    $tokenA = Get-Token -Secret $jwtSecret -Role 'authenticated' -Subject $uidA -Email 'a@weekend.test'
    $tokenB = Get-Token -Secret $jwtSecret -Role 'authenticated' -Subject $uidB -Email 'b@weekend.test'
    $tokenC = Get-Token -Secret $jwtSecret -Role 'authenticated' -Subject $uidC -Email 'c@weekend.test'

    $preCoord = Invoke-RestProbe -Name 'pre-fix A reads B coordinates' -Method GET `
        -Path "/profiles?id=eq.$uidB&select=latitude,longitude" -Token $tokenA
    Assert-RestProbe -Name 'PRE-FIX REST SEC-01 reproduced (A reads B coordinates)' `
        -Result $preCoord -ExpectedStatus 200 -Pattern '"latitude"'

    $preAnon = Invoke-RestProbe -Name 'pre-fix anon reads coordinates' -Method GET `
        -Path "/profiles?id=eq.$uidB&select=latitude,longitude" -Token ''
    Assert-RestProbe -Name 'PRE-FIX REST anon already denied coordinates' `
        -Result $preAnon -ExpectedStatus 401 -Pattern ''

    $preReport = Invoke-RestProbe -Name 'pre-fix B reports C' -Method POST `
        -Path '/rpc/submit_report' -Token $tokenB `
        -Body (@{ p_reported_id = $uidC; p_report_type = 'spam'; p_description = 'pre-fix rest probe' } | ConvertTo-Json -Compress)
    Assert-RestProbe -Name 'PRE-FIX REST F-022 reproduced (active report rejected)' `
        -Result $preReport -ExpectedStatus 400 -Pattern 'Profile unavailable'

    $preProtected = Invoke-RestProbe -Name 'pre-fix A writes own is_active' -Method PATCH `
        -Path "/profiles?id=eq.$uidA" -Token $tokenA -Body '{"is_active":true}'
    Assert-RestProbe -Name 'PRE-FIX REST 043 reproduced (owner writes backend-owned is_active)' `
        -Result $preProtected -ExpectedStatus 204 -Pattern ''

    Write-Log '--- apply 039 and 040 ---'
    Invoke-PsqlFile -File (Join-Path $migrationDir '039_profile_coordinate_column_grants.sql') -Label '039_profile_coordinate_column_grants.sql'
    Invoke-PsqlFile -File (Join-Path $migrationDir '040_submit_report_target_eligibility.sql') -Label '040_submit_report_target_eligibility.sql'
    Invoke-PsqlFile -File (Join-Path $sqlDir '16_after_040_pre_041.sql') -Label 'after 040 / before 041 probes'

    Write-Log '--- apply 041, 042, 043, 044, 045 and 046 ---'
    Invoke-PsqlFile -File (Join-Path $migrationDir '041_auth_user_state_active_bans_only.sql') -Label '041_auth_user_state_active_bans_only.sql'
    Invoke-PsqlFile -File (Join-Path $migrationDir '042_discovery_ban_exclusion.sql') -Label '042_discovery_ban_exclusion.sql'
    Invoke-PsqlFile -File (Join-Path $migrationDir '043_profiles_update_column_grants.sql') -Label '043_profiles_update_column_grants.sql'
    Invoke-PsqlFile -File (Join-Path $migrationDir '044_residual_advisor_findings.sql') -Label '044_residual_advisor_findings.sql'
    Invoke-PsqlFile -File (Join-Path $migrationDir '045_profiles_insert_grants_and_photo_read_scope.sql') -Label '045_profiles_insert_grants_and_photo_read_scope.sql'
    Invoke-PsqlFile -File (Join-Path $migrationDir '046_master_security_remediation.sql') -Label '046_master_security_remediation.sql'
    Invoke-PsqlFile -File (Join-Path $migrationDir '047_deletion_lifecycle.sql') -Label '047_deletion_lifecycle.sql'
    Invoke-PsqlFile -File (Join-Path $migrationDir '048_remediation_F6R_race_notifications.sql') -Label '048_remediation_F6R_race_notifications.sql'

    Write-Log '--- idempotency: re-apply 039-048 ---'
    foreach ($name in @(
        '039_profile_coordinate_column_grants.sql',
        '040_submit_report_target_eligibility.sql',
        '041_auth_user_state_active_bans_only.sql',
        '042_discovery_ban_exclusion.sql',
        '043_profiles_update_column_grants.sql',
        '044_residual_advisor_findings.sql',
        '045_profiles_insert_grants_and_photo_read_scope.sql',
        '046_master_security_remediation.sql',
        '047_deletion_lifecycle.sql',
        '048_remediation_F6R_race_notifications.sql'
    )) {
        Invoke-PsqlFile -File (Join-Path $migrationDir $name) -Label "idempotency re-apply $name"
    }

    Reload-PostgrestSchema

    Write-Log '--- REST post-fix verification ---'
    $postCoord = Invoke-RestProbe -Name 'post-fix A reads B coordinates' -Method GET `
        -Path "/profiles?id=eq.$uidB&select=latitude,longitude" -Token $tokenA
    Assert-RestProbe -Name 'POST-FIX REST SEC-01 (A denied coordinates)' `
        -Result $postCoord -ExpectedStatus 403 -Pattern 'permission denied'

    $postPublic = Invoke-RestProbe -Name 'post-fix A reads B public columns' -Method GET `
        -Path "/profiles?id=eq.$uidB&select=display_name,city" -Token $tokenA
    Assert-RestProbe -Name 'POST-FIX REST public columns still readable' `
        -Result $postPublic -ExpectedStatus 200 -Pattern 'Account B'

    $postAnon = Invoke-RestProbe -Name 'post-fix anon reads coordinates' -Method GET `
        -Path "/profiles?id=eq.$uidB&select=latitude,longitude" -Token ''
    Assert-RestProbe -Name 'POST-FIX REST anon denied coordinates' `
        -Result $postAnon -ExpectedStatus 401 -Pattern ''

    $postReport = Invoke-RestProbe -Name 'post-fix B reports C' -Method POST `
        -Path '/rpc/submit_report' -Token $tokenB `
        -Body (@{ p_reported_id = $uidC; p_report_type = 'spam'; p_description = 'post-fix rest probe' } | ConvertTo-Json -Compress)
    Assert-RestProbe -Name 'POST-FIX REST F-022 (active report accepted)' `
        -Result $postReport -ExpectedStatus 200 -Pattern '"submitted"\s*:\s*true'

    $postProtected = Invoke-RestProbe -Name 'post-fix A writes own is_active' -Method PATCH `
        -Path "/profiles?id=eq.$uidA" -Token $tokenA -Body '{"is_active":true}'
    Assert-RestProbe -Name 'POST-FIX REST 043 (protected column denied)' `
        -Result $postProtected -ExpectedStatus 403 -Pattern 'permission denied'

    $postAllowed = Invoke-RestProbe -Name 'post-fix A writes own city' -Method PATCH `
        -Path "/profiles?id=eq.$uidA" -Token $tokenA -Body '{"city":"Bengaluru"}'
    Assert-RestProbe -Name 'POST-FIX REST editable column still writable' `
        -Result $postAllowed -ExpectedStatus 204 -Pattern ''

    $postInsertProtected = Invoke-RestProbe -Name 'post-fix A inserts own is_active' -Method POST `
        -Path '/profiles' -Token $tokenA -Body ("{`"id`":`"$uidA`",`"is_active`":true}")
    Assert-RestProbe -Name 'POST-FIX REST 045 (protected INSERT column denied)' `
        -Result $postInsertProtected -ExpectedStatus 403 -Pattern 'permission denied'

    $postInsertAllowed = Invoke-RestProbe -Name 'post-fix A inserts editable columns' -Method POST `
        -Path '/profiles' -Token $tokenA -Body ("{`"id`":`"$uidA`",`"display_name`":`"Account A`"}")
    Assert-RestProbe -Name 'POST-FIX REST 045 (editable INSERT reaches the row constraint)' `
        -Result $postInsertAllowed -ExpectedStatus 409 -Pattern ''

    Write-Log '--- SQL suites on the fixed real schema ---'
    Invoke-PsqlFile -File (Join-Path $sqlDir '20_security.sql') -Label 'SEC-01 + F-022 + 041 assertions'
    Invoke-PsqlFile -File (Join-Path $sqlDir '25_v05_v06.sql') -Label 'V-05/V-06 INSERT and media scope'
    Invoke-PsqlFile -File (Join-Path $sqlDir '30_rls.sql') -Label 'RLS / authorization matrix'
    Invoke-PsqlFile -File (Join-Path $sqlDir '40_discovery_safety.sql') -Label 'discovery safety / 042'
    Invoke-PsqlFile -File (Join-Path $sqlDir '50_safety_blocks.sql') -Label 'blocks / unmatch'
    Invoke-PsqlFile -File (Join-Path $sqlDir '60_account_deletion.sql') -Label 'account deletion'
    Invoke-PsqlFile -File (Join-Path $sqlDir '65_remediation_048.sql') -Label '048 remediation assertions'

    Write-Log '--- replay password-recovery/deletion migrations 049-052 and 052 regression ---'
    foreach ($name in @(
        '049_password_recovery.sql',
        '050_password_recovery_hardening.sql',
        '051_password_recovery_security_fixes.sql',
        '052_delete_user_account_service_role_only.sql'
    )) {
        Invoke-PsqlFile -File (Join-Path $migrationDir $name) -Label $name
    }
    Reload-PostgrestSchema
    Invoke-PsqlFile -File (Join-Path $sqlDir '70_migration_052.sql') -Label '052 service_role-only regression'

    Invoke-PsqlFile -File (Join-Path $sqlDir '90_summary.sql') -Label 'aggregate summary'
}
catch {
    Write-Log "FATAL: $($_.Exception.Message)"
    Stop-Postgrest
    throw
}

Stop-Postgrest

if ($script:failures -gt 0) {
    Write-Log "LOCAL REAL-SCHEMA SUITE: FAIL ($script:failures REST check(s))"
    throw "local real-schema REST checks failed: $script:failures"
}

Write-Log 'LOCAL REAL-SCHEMA SUITE: PASS'
Write-Log "Evidence: $Evidence"
