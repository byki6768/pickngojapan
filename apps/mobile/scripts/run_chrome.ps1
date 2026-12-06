# Run Pick-N-Go Tokyo web with local supabase/.env anon key.
$ErrorActionPreference = "Stop"
$env:Path = "C:\dev\flutter\bin;" + $env:Path

$root = Resolve-Path (Join-Path $PSScriptRoot "..\..\..")
$envFile = Join-Path $root "supabase\.env"
if (-not (Test-Path $envFile)) {
  throw "Missing $envFile"
}

$anon = $null
$url = "https://tkbgiirndrzozjyhszmg.supabase.co"
Get-Content $envFile | ForEach-Object {
  if ($_ -match '^\s*SUPABASE_ANON_KEY=(.+)\s*$') { $anon = $Matches[1].Trim() }
  if ($_ -match '^\s*SUPABASE_PUBLISHABLE_KEY=(.+)\s*$' -and -not $anon) { $anon = $Matches[1].Trim() }
  if ($_ -match '^\s*SUPABASE_URL=(.+)\s*$') { $url = $Matches[1].Trim() }
}
if (-not $anon) {
  throw "SUPABASE_ANON_KEY (or SUPABASE_PUBLISHABLE_KEY) not found in supabase/.env"
}

Set-Location (Join-Path $root "apps\mobile")
flutter pub get
flutter run -d chrome `
  --dart-define=SUPABASE_URL=$url `
  --dart-define=SUPABASE_ANON_KEY=$anon
