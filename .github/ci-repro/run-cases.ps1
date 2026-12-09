# Throwaway: run each npx / pnpm exec case and record the result.
# Never fails the job: results are reported as RESULT| lines and in the step summary.
param([string]$Label)

$ErrorActionPreference = 'Continue'
$root = (Get-Location).Path
$nodeV = (node -v).Trim()
$npmV = (npm -v).Trim()

# name, directory, shell, command
# shell 'pnpm-run' = the command is a package.json script run by pnpm (cmd.exe on Windows, like CI)
# shell 'pwsh'     = the command is typed directly in PowerShell
$cases = @(
  @('openapi-typescript', 'packages/backend', 'pnpm-run', 'npx', 'pnpm run generate'),
  @('openapi-typescript', 'packages/backend', 'pnpm-run', 'pnpm exec', 'pnpm run repro:generate-pnpm-exec'),
  @('openapi-typescript', 'packages/backend', 'pwsh', 'npx', 'npx openapi-typescript ../../api/openapi.yaml -o src-generated/openapi.ts'),
  @('vite', 'packages/backend', 'pnpm-run', 'npx', 'pnpm run repro:vite-npx'),
  @('vite', 'packages/backend', 'pnpm-run', 'pnpm exec', 'pnpm run repro:vite-pnpm-exec'),
  @('vite', 'packages/backend', 'pwsh', 'npx', 'npx vite --version'),
  @('playwright (via xvfb-maybe)', 'tests/playwright', 'pnpm-run', 'npx', 'pnpm run repro:playwright-npx'),
  @('playwright (via xvfb-maybe)', 'tests/playwright', 'pnpm-run', 'pnpm exec', 'pnpm run repro:playwright-pnpm-exec'),
  @('playwright', 'tests/playwright', 'pwsh', 'npx', 'npx playwright --version')
)

$rows = @()
foreach ($c in $cases) {
  $tool, $dir, $shell, $via, $cmd = $c
  Push-Location (Join-Path $root $dir)
  Write-Output "::group::[$tool | $via | $shell] $dir> $cmd"
  $out = & pwsh -NoProfile -Command "$cmd 2>&1" | Out-String
  $code = $LASTEXITCODE
  Write-Output $out
  Write-Output "exit code: $code"
  Write-Output '::endgroup::'
  Pop-Location

  $status = if ($code -eq 0) { 'PASS' } else { 'FAIL' }
  $err = ''
  if ($code -ne 0) {
    $line = ($out -split "`r?`n" | Where-Object { $_ -match 'Cannot find module|Error|ERR_|not recognized' } | Select-Object -First 1)
    if ($line) { $err = $line.Trim() -replace '\|', '/' }
  }
  Write-Output "RESULT|$Label|node=$nodeV|npm=$npmV|$tool|$via|$shell|$status|$code|$err"
  $rows += "| $tool | $via | $shell | $(if ($status -eq 'PASS') { '✅' } else { '❌' }) | $code | $err |"
}

$summary = @(
  "### $Label (node $nodeV, npm $npmV, image $env:ImageVersion)",
  '',
  '| tool | via | shell | result | exit | error |',
  '|---|---|---|---|---|---|'
) + $rows + ''
$summary -join "`n" | Out-File -FilePath $env:GITHUB_STEP_SUMMARY -Append -Encoding utf8
exit 0
