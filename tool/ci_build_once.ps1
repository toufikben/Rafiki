# Publishes the repository for one CI run, then makes it private again.
#
# Why this exists: GitHub Actions will not start any job while the account's
# billing is blocked ("recent account payments have failed"). A private repo
# spends metered minutes; a public repo does not. Flipping visibility for the
# length of a build gets a release built without paying for minutes or running a
# build on a machine that cannot finish one.
#
# Order matters: the private state is restored even when the wait fails, so the
# repo is never accidentally left public.
#
# Usage:
#   pwsh -File tool/ci_build_once.ps1
#   pwsh -File tool/ci_build_once.ps1 -Watch 5400

param(
  [string]$Repo = 'toufikben/Rafiki',
  # How long to wait for the run to finish. This machine's release build takes
  # roughly 40 minutes; the default leaves room for a slow queue.
  [int]$Watch = 5400,
  [string]$Branch = 'main'
)

$ErrorActionPreference = 'Stop'

function Set-Visibility([string]$value) {
  gh api -X PATCH "repos/$Repo" -f 'visibility'="$value" *> $null
  if ($LASTEXITCODE -ne 0) { throw "could not set visibility to $value" }
  $state = gh repo view $Repo --json visibility --jq '.visibility'
  Write-Host "repository is now $state"
}

try {
  Write-Host "making $Repo public so Actions does not spend metered minutes..."
  Set-Visibility 'public'

  Write-Host "triggering the workflow on $Branch..."
  gh workflow run flutter-build.yml --ref $Branch
  if ($LASTEXITCODE -ne 0) { throw 'could not dispatch the workflow' }

  # The dispatch returns before the run exists, so poll for it rather than
  # grabbing "the latest run" - a concurrently queued run would be picked up
  # instead and the script would watch the wrong one.
  $deadline = (Get-Date).AddSeconds($Watch)
  $run = $null
  while ((Get-Date) -lt $deadline -and -not $run) {
    Start-Sleep -Seconds 5
    $run = gh run list --workflow flutter-build.yml --branch $Branch --limit 1 `
      --json databaseId,status,conclusion,headSha,createdAt |
      ConvertFrom-Json | Where-Object {
        ([datetime]$_.createdAt).ToUniversalTime() -gt (Get-Date).ToUniversalTime().AddMinutes(-3)
      }
  }
  if (-not $run) { throw 'the workflow run never appeared' }
  Write-Host "watching run $($run.databaseId) (sha $($run.headSha))..."

  while ((Get-Date) -lt $deadline) {
    $state = gh run view $run.databaseId --json status,conclusion | ConvertFrom-Json
    if ($state.status -eq 'completed') { break }
    Start-Sleep -Seconds 30
  }

  $final = gh run view $run.databaseId --json status,conclusion,headSha | ConvertFrom-Json
  if ($final.status -ne 'completed') {
    Write-Warning "run $($run.databaseId) did not finish within $Watch s; leaving it running"
  } else {
    Write-Host "run $($run.databaseId): $($final.conclusion) at $($final.headSha)"
    if ($final.conclusion -ne 'success') {
      gh run view $run.databaseId --log-failed 2>&1 | Select-Object -Last 60
    }
  }
}
finally {
  Write-Host 'restoring private visibility...'
  try {
    Set-Visibility 'private'
  } catch {
    Write-Warning "could not restore private visibility: $_"
    Write-Warning "RUN THIS NOW: gh api -X PATCH repos/$Repo -f visibility=private"
  }
}
