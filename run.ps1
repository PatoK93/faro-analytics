<#
.SYNOPSIS
  EN: Runs the whole faro-analytics pipeline from scratch with one command: warehouse, Airflow DAG (bronze load, then dbt silver and gold with quality tests), Metabase dashboard.
  ES: Corre todo el pipeline de faro-analytics desde cero con un solo comando: almacén, DAG de Airflow (carga a bronce y luego dbt plata y oro con tests de calidad), tablero de Metabase.
.EXAMPLE
  ./run.ps1                 # sample events, no Faro needed / eventos de ejemplo, sin Faro
  ./run.ps1 -WithFaro       # starts Faro's stack, makes real bookings, reads Faro's analytics.events / levanta Faro, crea reservas reales, lee analytics.events de Faro
  ./run.ps1 -BreakData      # also proves the quality tests stop the pipeline when a value is broken (UC-196) / además prueba que los tests frenan el pipeline si se rompe un dato
  ./run.ps1 -Down           # stops everything and deletes the data (docker compose down -v) / baja todo y borra los datos
#>
param([switch]$WithFaro, [switch]$BreakData, [switch]$Down, [string]$FaroDir = $(if ($env:FARO_DIR) { $env:FARO_DIR } else { Join-Path $PSScriptRoot '..\Faro' }))
$ErrorActionPreference = 'Continue' # docker writes progress to stderr; failures are caught by exit code in Invoke-Native / docker escribe progreso en stderr; los fallos se detectan por código de salida
Set-Location $PSScriptRoot

function Invoke-Native([string]$What, [scriptblock]$Command) {
  & $Command
  if ($LASTEXITCODE -ne 0) { throw "$What failed (exit $LASTEXITCODE)" }
}
function New-Secret([int]$Bytes = 12) { -join ((1..$Bytes) | ForEach-Object { '{0:x2}' -f (Get-Random -Maximum 256) }) }

if ($Down) {
  docker compose -f compose.yaml -f compose.faro.yaml down -v
  if (Test-Path "$FaroDir\deploy\compose\.env.analytics") { Push-Location "$FaroDir\deploy\compose"; docker compose --env-file .env.analytics down -v; Remove-Item .env.analytics; Pop-Location }
  return
}

# 1. Secrets: random per machine, never in git. / Secretos: al azar por máquina, nunca en git.
if (-not (Test-Path .env)) {
  (Get-Content .env.example) -replace '^WAREHOUSE_PASSWORD=.*', "WAREHOUSE_PASSWORD=Aa1-$(New-Secret)" -replace '^METABASE_ADMIN_PASSWORD=.*', "METABASE_ADMIN_PASSWORD=Aa1-$(New-Secret)-mb" | Set-Content .env -Encoding utf8
}
$envFile = @{}
Get-Content .env | Where-Object { $_ -match '^[A-Z_]+=' } | ForEach-Object { $k, $v = $_ -split '=', 2; $envFile[$k] = $v }

$composeFiles = @('-f', 'compose.yaml')
if ($WithFaro) {
  # 2. Faro's whole system, fresh, and real bookings so Faro itself publishes the events. / El sistema Faro entero, nuevo, y reservas reales para que Faro mismo publique los eventos.
  Push-Location "$FaroDir\deploy\compose"
  if (-not (Test-Path .env.analytics)) { # reuse it: a new SQL password would not open the existing data volume / reusarlo: una clave nueva de SQL no abriría el volumen de datos existente
  @("SQL_PASSWORD=Aa1-$(New-Secret 16)", "KC_ADMIN_PASSWORD=$(New-Secret 16)", "SERVICE_KEY=$(New-Secret 32)", 'ACCEPT_EULA=Y', 'AI_PROVIDER=Fake', 'RATE_LIMIT_PERMIT=100000') | Set-Content .env.analytics -Encoding ascii
  }
  Invoke-Native 'Faro up' { docker compose --env-file .env.analytics up -d --build }
  Pop-Location
  for ($i = 0; $i -lt 90; $i++) {
    try { Invoke-RestMethod http://localhost:5080/health/ready | Out-Null; Invoke-RestMethod http://localhost:8180/realms/faro/.well-known/openid-configuration | Out-Null; $ready = $true; break } catch { Start-Sleep 5 }
  }
  if (-not $ready) { throw 'Faro did not become ready.' }
  Invoke-Native 'generate bookings' { node tools/generate-bookings.mjs 24 }
  Start-Sleep 10 # the outbox publisher sends on its next pass / el publicador del outbox envía en su próxima pasada
  $composeFiles += @('-f', 'compose.faro.yaml')
  $env:EVENTS_SOURCE = 'servicebus'
}

# 3. Warehouse, Airflow and Metabase. / Almacén, Airflow y Metabase.
Invoke-Native 'analytics up' { docker compose @composeFiles up -d --build --wait warehouse airflow metabase }

# 4. The DAG: load to bronze, dbt build (silver, gold, tests). `dags test` runs it once, in order, and fails if a task fails. / El DAG: carga a bronce y dbt build.
Invoke-Native 'DAG faro_analytics' { docker compose @composeFiles exec -T airflow airflow dags test faro_analytics }

# 5. Dashboard, and proof that its questions return rows. / Tablero y prueba de que sus preguntas devuelven filas.
$env:METABASE_ADMIN_EMAIL = $envFile['METABASE_ADMIN_EMAIL']; $env:METABASE_ADMIN_PASSWORD = $envFile['METABASE_ADMIN_PASSWORD']; $env:WAREHOUSE_PASSWORD = $envFile['WAREHOUSE_PASSWORD']
Invoke-Native 'Metabase setup' { node tools/metabase-setup.mjs }

# 6. Optional proof of UC-196: break a value on purpose, the build must fail, then repair it. / Prueba opcional de UC-196: romper un valor a propósito, el build debe fallar, y repararlo.
if ($BreakData) {
  $sql = "insert into raw.booking_events select gen_random_uuid(), queue, type, version, tenant_id, 'break-data', sent_at, jsonb_set(payload, '{total}', '1'), now() from raw.booking_events limit 1"
  Invoke-Native 'break data' { docker compose @composeFiles exec -T warehouse psql -U faro -d faro_dw -c $sql }
  docker compose @composeFiles exec -T airflow bash -c '$DBT_BIN build --project-dir /opt/faro/dbt --profiles-dir /opt/faro/dbt' | Out-Null
  $failed = $LASTEXITCODE -ne 0
  Invoke-Native 'repair data' { docker compose @composeFiles exec -T warehouse psql -U faro -d faro_dw -c "delete from raw.booking_events where correlation_id = 'break-data'" }
  Invoke-Native 'rebuild' { docker compose @composeFiles exec -T airflow bash -c '$DBT_BIN build --project-dir /opt/faro/dbt --profiles-dir /opt/faro/dbt' }
  if (-not $failed) { throw 'UC-196 NOT proven: dbt build passed with a broken value.' }
  Write-Host 'UC-196 proven: dbt build failed with a broken value and passed again once it was repaired.'
}

Write-Host "`nDone. Metabase http://localhost:3100 (user $($envFile['METABASE_ADMIN_EMAIL']), password in .env)  Airflow http://localhost:8088  Warehouse localhost:5433"
Write-Host 'Stop and delete the data / Bajar y borrar datos:  ./run.ps1 -Down'
