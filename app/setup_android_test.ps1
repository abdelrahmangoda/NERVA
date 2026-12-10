$ErrorActionPreference = 'Stop'
# Run from the root of the existing Flutter project. This is a sideload test only.
$kts = 'android/app/build.gradle.kts'
$groovy = 'android/app/build.gradle'
if (Test-Path $kts) { $file = $kts } elseif (Test-Path $groovy) { $file = $groovy } else { throw 'Android app Gradle file missing; run flutter create first.' }
$source = Get-Content $file -Raw
$pattern = '(?m)^(\s*targetSdk(?:Version)?\s*(?:=\s*)?)(?:flutter\.targetSdkVersion|\d+)\s*$'
if ($source -notmatch $pattern) { throw "Could not locate targetSdk in $file. Set targetSdk = 36 (or targetSdkVersion 36) in defaultConfig manually for the debug test." }
$updated = [regex]::Replace($source, $pattern, '${1}36')
[System.IO.File]::WriteAllText((Resolve-Path $file).Path, $updated, [System.Text.UTF8Encoding]::new($false))
Write-Host 'Android target SDK set to 36 for local debug sideload. Restore current target and implement LAN runtime permission before release.'
