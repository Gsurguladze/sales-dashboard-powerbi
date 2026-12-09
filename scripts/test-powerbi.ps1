<#
.SYNOPSIS
  Checks that the numbers in the Power BI model match the numbers in SQL Server.

.DESCRIPTION
  Open powerbi/SalesDashboard.pbip in Power BI Desktop and refresh it first.
  The script finds the model's local engine, runs DAX queries against it, runs the same
  calculations in SQL, and compares them to the cent. Run it in Windows PowerShell 5.1
  (powershell.exe), because the Power BI client library targets .NET Framework.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts/test-powerbi.ps1
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$pbiBin = 'C:\Program Files\Microsoft Power BI Desktop\bin'
Add-Type -Path (Join-Path $pbiBin 'Microsoft.PowerBI.AdomdClient.dll')

# --- connect to the model open in Power BI Desktop
$portFile = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Power BI Desktop\AnalysisServicesWorkspaces" -Recurse `
    -Filter 'msmdsrv.port.txt' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if (-not $portFile) { throw 'Open powerbi/SalesDashboard.pbip in Power BI Desktop first.' }
$port = (Get-Content $portFile.FullName -Raw -Encoding Unicode).Trim()
$cn = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection "Data Source=localhost:$port"
$cn.Open()

function Invoke-Dax([string]$query) {
    $cmd = $cn.CreateCommand(); $cmd.CommandText = $query
    $rd = $cmd.ExecuteReader()
    $rows = @(while ($rd.Read()) { , @(0..($rd.FieldCount - 1) | ForEach-Object { $rd.GetValue($_) }) })
    $rd.Close(); return , $rows
}

# --- run SQL in the container (password from .env, passed by environment variable)
$cfg = @{}
foreach ($line in Get-Content (Join-Path $root '.env')) { if ($line -match '^\s*([A-Z_]+)\s*=\s*(.*)$') { $cfg[$Matches[1]] = $Matches[2].Trim() } }
function Invoke-Sql([string]$query) {
    $env:SQLCMDPASSWORD = $cfg.MSSQL_SA_PASSWORD
    try {
        $out = docker exec -e SQLCMDPASSWORD salesdemo-sql /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -C -b `
            -d SalesDemo -h -1 -W -s '|' -Q "SET NOCOUNT ON; $query"
        if ($LASTEXITCODE -ne 0) { throw "sqlcmd failed: $out" }
    } finally { Remove-Item Env:SQLCMDPASSWORD -ErrorAction SilentlyContinue }
    return , @($out | Where-Object { $_ -match '\S' } | ForEach-Object { , ($_ -split '\|') })
}

$results = New-Object System.Collections.Generic.List[object]
function Compare-Value($name, $dax, $sql, [decimal]$tolerance = 0.005) {
    $d = [decimal]$dax; $s = [decimal]$sql
    $ok = [math]::Abs($d - $s) -le $tolerance
    $results.Add([pscustomobject]@{ Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Check = $name; PowerBI = $d; SQL = $s })
}

try {
    $rows = (Invoke-Dax 'EVALUATE ROW("n", COUNTROWS(Sales))')
    if ([int64]$rows[0][0] -eq 0) { throw 'The model has no data yet: click Refresh in Power BI Desktop first.' }

    # 1. Total revenue, cost and orders, all years
    $d = (Invoke-Dax 'EVALUATE ROW("rev", [Revenue], "cost", [Cost], "orders", [Orders])')[0]
    $s = (Invoke-Sql 'SELECT SUM([Net Amount]), SUM([Cost Amount]), COUNT(DISTINCT [Order No]) FROM rpt.fact_sales')[0]
    Compare-Value 'Revenue, all years' $d[0] $s[0]
    Compare-Value 'Cost, all years' $d[1] $s[1]
    Compare-Value 'Orders, all years' $d[2] $s[2] 0

    # 2. Revenue per year
    $dy = Invoke-Dax 'EVALUATE SUMMARIZECOLUMNS(''Date''[Year], "rev", [Revenue]) ORDER BY ''Date''[Year]'
    $sy = Invoke-Sql 'SELECT YEAR([Invoice Date]), SUM([Net Amount]) FROM rpt.fact_sales GROUP BY YEAR([Invoice Date]) ORDER BY 1'
    for ($i = 0; $i -lt $sy.Count; $i++) {
        $match = $dy | Where-Object { [string]$_[0] -eq $sy[$i][0] } | Select-Object -First 1
        Compare-Value "Revenue $($sy[$i][0])" $(if ($match) { $match[1] } else { -1 }) $sy[$i][1]
    }

    # 3. Revenue PY for the latest year stops at the same day one year earlier
    $last = (Invoke-Sql 'SELECT CONVERT(char(10), MAX([Invoice Date]), 23), YEAR(MAX([Invoice Date])) FROM rpt.fact_sales')[0]
    $year = [int]$last[1]
    $d = (Invoke-Dax "EVALUATE CALCULATETABLE(ROW(""py"", [Revenue PY]), 'Date'[Year] = $year)")[0]
    $s = (Invoke-Sql "SELECT SUM([Net Amount]) FROM rpt.fact_sales WHERE [Invoice Date] BETWEEN '$($year - 1)-01-01' AND DATEADD(year, -1, '$($last[0])')")[0]
    Compare-Value "Revenue PY for $year (to $($last[0]) minus one year)" $d[0] $s[0]

    # 4. Revenue vs target per region for the latest year
    $dr = Invoke-Dax "EVALUATE CALCULATETABLE(SUMMARIZECOLUMNS(Region[Region], ""pct"", [Revenue vs Target %]), 'Date'[Year] = $year)"
    $sr = Invoke-Sql @"
SELECT r.Region, CAST(s.rev / t.tgt AS decimal(18, 6))
FROM rpt.dim_region r
CROSS APPLY (SELECT SUM([Net Amount]) AS rev FROM rpt.fact_sales f WHERE f.[Region Key] = r.[Region Key] AND YEAR(f.[Invoice Date]) = $year) s
CROSS APPLY (SELECT SUM([Target Amount]) AS tgt FROM rpt.fact_target t WHERE t.[Region Key] = r.[Region Key]
             AND YEAR(t.[Month Start]) = $year AND t.[Month Start] <= '$($last[0])') t
ORDER BY r.Region
"@
    foreach ($row in $sr) {
        $match = $dr | Where-Object { [string]$_[0] -eq $row[0] } | Select-Object -First 1
        Compare-Value "Revenue vs target $year, $($row[0])" $(if ($match) { $match[1] } else { -1 }) $row[1] 0.000001
    }
}
finally {
    $cn.Close()
}

$results | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
$failed = @($results | Where-Object Result -eq 'FAIL').Count
if ($failed -gt 0) { Write-Host "$failed of $($results.Count) checks failed"; exit 1 }
Write-Host "$($results.Count) checks passed: Power BI matches SQL Server"
