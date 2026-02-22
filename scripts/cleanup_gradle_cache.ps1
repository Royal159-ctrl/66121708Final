<#
cleanup_gradle_cache.ps1
PowerShell script to stop Gradle daemons and remove common Gradle/Flutter build caches that can cause corrupted metadata/zip errors.
Usage (run from repo root):
  .\scripts\cleanup_gradle_cache.ps1 -AutoConfirm
  .\scripts\cleanup_gradle_cache.ps1 -AutoConfirm -RunFlutter
Options:
  -AutoConfirm  : skip interactive prompt and proceed
  -RunFlutter   : run `flutter clean` and `flutter pub get` after cleanup
Notes:
  - This script deletes files under %USERPROFILE%\.gradle\caches and some project build folders. Only run if you understand it will force Gradle to re-download dependencies.
  - Run PowerShell as your user (Admin not required unless permission issues).
#>
param(
    [switch]$AutoConfirm,
    [switch]$RunFlutter
)
$ErrorActionPreference = 'Stop'
$log = Join-Path -Path $PSScriptRoot -ChildPath "cleanup_gradle_cache.log"
Add-Content -Path $log -Value "`n=== Cleanup started: $(Get-Date -Format o) ===`n"

Write-Output "This script will stop Gradle daemons and remove Gradle/Flutter build caches. See $log for details."
if (-not $AutoConfirm) {
    $resp = Read-Host "Proceed and delete caches? (Y/N)"
    if ($resp.ToUpper() -ne 'Y') {
        Write-Output "Aborted by user."
        Add-Content -Path $log -Value "Aborted by user at $(Get-Date -Format o)"
        exit 1
    }
}

function Try-Remove($path) {
    try {
        if (Test-Path $path) {
            Write-Output "Removing: $path"
            Add-Content -Path $log -Value "Removing: $path"
            Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction Stop
            Add-Content -Path $log -Value "Removed: $path"
        }
        else {
            Add-Content -Path $log -Value "Not found: $path"
        }
    }
    catch {
        Write-Warning "Failed to remove $path : $_"
        Add-Content -Path $log -Value "Failed to remove $path : $_"
    }
}

# Stop Gradle daemons (if gradlew exists in android folder)
try {
    $androidGradlew = Join-Path -Path $PSScriptRoot -ChildPath 'android\gradlew.bat'
    if (Test-Path $androidGradlew) {
        Write-Output "Stopping Gradle daemons via android\gradlew.bat --stop"
        Add-Content -Path $log -Value "Stopping gradle daemons via $androidGradlew"
        Push-Location (Join-Path $PSScriptRoot 'android')
        try { & .\gradlew.bat --stop } catch { Write-Warning "gradlew --stop failed: $_"; Add-Content -Path $log -Value "gradlew --stop failed: $_" }
        Pop-Location
    } else {
        Write-Output "No android\\gradlew.bat found; skipping gradlew --stop"
        Add-Content -Path $log -Value "No android\\gradlew.bat found; skipping"
    }
}
catch {
    Write-Warning "Error while trying to stop gradle: $_"
    Add-Content -Path $log -Value "Error stopping gradle: $_"
}

# Define targets to remove
$targets = @()
$targets += Join-Path $env:USERPROFILE ".gradle\caches"
$targets += Join-Path $env:USERPROFILE ".gradle\daemon"
$targets += Join-Path $PSScriptRoot ".gradle"
$targets += Join-Path $PSScriptRoot "android\.gradle"
$targets += Join-Path $PSScriptRoot ".dart_tool"
$targets += Join-Path $PSScriptRoot "build"
$targets += Join-Path $PSScriptRoot "android\app\build"
$targets += Join-Path $PSScriptRoot "android\build"

# Remove each target safely
foreach ($t in $targets) {
    Try-Remove -path $t
}

# Additional aggressive cleanup: transforms metadata under user gradle (if any remain)
$transformsPath = Join-Path $env:USERPROFILE ".gradle\caches\*\transforms"
try {
    Get-ChildItem -Path $transformsPath -ErrorAction SilentlyContinue | ForEach-Object {
        Try-Remove -path $_.FullName
    }
}
catch {
    Add-Content -Path $log -Value "Error enumerating transforms: $_"
}

Write-Output "Cleanup finished. See $log for details."
Add-Content -Path $log -Value "Cleanup finished at $(Get-Date -Format o)"

if ($RunFlutter) {
    Write-Output "Running flutter clean and flutter pub get..."
    Add-Content -Path $log -Value "Running flutter clean/pub get at $(Get-Date -Format o)"
    try {
        & flutter clean
        & flutter pub get
        Add-Content -Path $log -Value "flutter clean/pub get succeeded at $(Get-Date -Format o)"
    }
    catch {
        Write-Warning "flutter commands failed: $_"
        Add-Content -Path $log -Value "flutter commands failed: $_"
    }
}

Write-Output "Done. Recommended next step: open a new PowerShell, run `flutter run -v` from the project root.`"
Add-Content -Path $log -Value "Suggested next: flutter run -v"
