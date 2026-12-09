<#
.SYNOPSIS
  Starts the demo SQL Server in Docker, builds the SalesDemo database and runs the data tests.

.DESCRIPTION
  1. Creates .env with random passwords if it does not exist (passwords are never printed).
  2. Starts SQL Server 2022 (Developer edition) with docker compose and waits until it is healthy.
  3. Runs sql/01..05 inside the container, then sql/tests/checks.sql.
  Re-runnable: each run rebuilds the data from scratch and gives identical totals.

.PARAMETER AcceptEula
  Sets ACCEPT_EULA=Y in .env. Use it only if you have read and accept the SQL Server
  licence terms: https://go.microsoft.com/fwlink/?linkid=857698

.EXAMPLE
  ./scripts/setup.ps1 -AcceptEula
#>
[CmdletBinding()]
param([switch]$AcceptEula)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $root '.env'

function New-Password {
    # 24 characters from four classes, so SQL Server's password policy always passes.
    $sets = 'ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnpqrstuvwxyz', '23456789', '-_.+'
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    $pick = { param($s) $b = [byte[]]::new(4); $rng.GetBytes($b); $s[[BitConverter]::ToUInt32($b, 0) % $s.Length] }
    $chars = foreach ($i in 0..23) { & $pick $sets[$i % 4] }
    -join ($chars | Sort-Object { $b = [byte[]]::new(4); $rng.GetBytes($b); [BitConverter]::ToUInt32($b, 0) })
}

function Read-EnvFile {
    $map = [ordered]@{}
    foreach ($line in Get-Content $envFile) {
        if ($line -match '^\s*([A-Z_]+)\s*=\s*(.*)$') { $map[$Matches[1]] = $Matches[2].Trim() }
    }
    $map
}

function Write-EnvFile($map) {
    $lines = @('# Local settings for the demo. Not committed (see .gitignore).',
               '# SQL Server licence terms: https://go.microsoft.com/fwlink/?linkid=857698')
    $lines += foreach ($k in $map.Keys) { "$k=$($map[$k])" }
    Set-Content -Path $envFile -Value $lines -Encoding utf8
}

if (-not (Test-Path $envFile)) {
    Write-EnvFile ([ordered]@{ ACCEPT_EULA = ''; MSSQL_SA_PASSWORD = (New-Password); READER_PASSWORD = (New-Password); SQL_PORT = '14333' })
    Write-Host 'Created .env with random passwords.'
}
$cfg = Read-EnvFile
if ($AcceptEula -and $cfg.ACCEPT_EULA -ne 'Y') { $cfg.ACCEPT_EULA = 'Y'; Write-EnvFile $cfg }
if ($cfg.ACCEPT_EULA -ne 'Y') {
    throw 'SQL Server needs its licence accepted. Read https://go.microsoft.com/fwlink/?linkid=857698, then run: ./scripts/setup.ps1 -AcceptEula'
}

Push-Location $root
try {
    Write-Host 'Starting SQL Server 2022 in Docker...'
    docker compose up -d --wait
    if ($LASTEXITCODE -ne 0) { throw 'docker compose failed. Is Docker Desktop running?' }

    # Passwords go to sqlcmd through environment variables (docker exec -e NAME copies the
    # value from this process), so they never appear on a command line.
    $env:SQLCMDPASSWORD = $cfg.MSSQL_SA_PASSWORD
    $env:READER_PASSWORD = $cfg.READER_PASSWORD
    try {
        $scripts = '01_database.sql', '02_erp_tables.sql', '03_seed_data.sql', '04_reporting_views.sql',
                   '05_report_reader.sql', 'tests/checks.sql'
        foreach ($s in $scripts) {
            Write-Host "-- $s"
            $sw = [Diagnostics.Stopwatch]::StartNew()
            # Right after a fresh start SQL Server can report healthy while it is still
            # finishing start-up, so the first script gets a few tries.
            $tries = if ($s -eq $scripts[0]) { 6 } else { 1 }
            for ($t = 1; $t -le $tries; $t++) {
                docker exec -e SQLCMDPASSWORD -e READER_PASSWORD salesdemo-sql `
                    /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b -I -W -i "/sql/$s"
                if ($LASTEXITCODE -eq 0) { break }
                if ($t -lt $tries) { Write-Host '   SQL Server not ready yet, retrying in 5 s...'; Start-Sleep -Seconds 5 }
            }
            if ($LASTEXITCODE -ne 0) { throw "$s failed (exit code $LASTEXITCODE)" }
            Write-Host ("   done in {0:n1} s" -f $sw.Elapsed.TotalSeconds)
        }
    }
    finally {
        Remove-Item Env:SQLCMDPASSWORD, Env:READER_PASSWORD -ErrorAction SilentlyContinue
    }
    Write-Host ''
    Write-Host "Ready. Power BI connects to 127.0.0.1,$($cfg.SQL_PORT), database SalesDemo, user report_reader."
    Write-Host 'The report_reader password is READER_PASSWORD in .env.'
}
finally {
    Pop-Location
}
