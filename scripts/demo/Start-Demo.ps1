param([switch]$CheckOnly, [switch]$BuildOnly, [ValidateRange(2, 3)][int]$AppCount = 3)

$ErrorActionPreference = 'Stop'
$demoRoot = $PSScriptRoot
$repositoryRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$sourceCheckout = Test-Path -LiteralPath (Join-Path $repositoryRoot 'apps/student_app/pubspec.yaml')
if ($sourceCheckout) {
    $demoRoot = $repositoryRoot
}
Set-Location -LiteralPath $demoRoot

foreach ($requiredCommand in @('node.exe', 'npm.cmd', 'java.exe')) {
    if (!(Get-Command $requiredCommand -ErrorAction SilentlyContinue)) {
        throw "Install Node.js 24.12 or later and Java 21 or later first. Missing: $requiredCommand"
    }
}
$nodeVersion = & node.exe -p 'process.versions.node'
if ([version]$nodeVersion -lt [version]'24.12.0') {
    throw 'Install Node.js 24.12 or later before starting the demo.'
}
$javaInformation = & cmd.exe /d /c 'java.exe -XshowSettings:properties -version 2>&1'
$javaVersionLine = $javaInformation | Select-String -Pattern 'java.specification.version = (\d+)' | Select-Object -First 1
if (!$javaVersionLine -or [int]$javaVersionLine.Matches[0].Groups[1].Value -lt 21) {
    throw 'Install Java 21 or later and open a new PowerShell window before starting the demo.'
}
$requiredFiles = @('backend/functions/package.json', 'backend/firebase/firebase.json')
if ($sourceCheckout) {
    if (!(Get-Command flutter.bat -ErrorAction SilentlyContinue)) {
        throw 'Install Flutter with Dart 3.13 or later and add Flutter/bin to PATH first.'
    }
    $flutterInformation = (& flutter.bat --version --machine | Out-String) | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0 -or !$flutterInformation.dartSdkVersion) {
        throw 'Flutter could not start. Check the Flutter installation.'
    }
    $dartVersionMatch = [regex]::Match($flutterInformation.dartSdkVersion, '^\d+\.\d+\.\d+')
    $flutterVersionMatch = [regex]::Match($flutterInformation.frameworkVersion, '^\d+\.\d+\.\d+')
    if (!$dartVersionMatch.Success -or [version]$dartVersionMatch.Value -lt [version]'3.13.0') {
        throw 'The checked-in dependency lockfile requires Flutter with Dart 3.13 or later.'
    }
    if (!$flutterVersionMatch.Success -or [version]$flutterVersionMatch.Value -lt [version]'3.44.0') {
        throw 'The checked-in dependency lockfile requires Flutter 3.44 or later.'
    }
} else {
    $requiredFiles += @('web/student/index.html', 'web/counsellor/index.html')
    if ($AppCount -eq 3) { $requiredFiles += 'web/admin/index.html' }
}
foreach ($requiredFile in $requiredFiles) {
    if (!(Test-Path -LiteralPath (Join-Path $demoRoot $requiredFile))) {
        throw "The demo files are incomplete. Missing: $requiredFile"
    }
}
if ($CheckOnly) {
    Write-Output 'The required tools and project files are available.'
    exit 0
}
$demoPorts = @(4000, 4400, 4500, 5001, 8080, 9099, 9150, 8301, 8302)
if ($AppCount -eq 3) { $demoPorts += 8303 }
$occupiedPorts = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
    Where-Object { $_.LocalPort -in $demoPorts }
if ($occupiedPorts -and !$BuildOnly) {
    throw 'A required demo port is in use. Close older MindCare emulators and servers, then retry.'
}
if ($sourceCheckout) {
    & flutter.bat pub get
    if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency setup failed. Check the SDK and internet connection.' }
    $appFolders = @('student_app', 'counsellor_app')
    if ($AppCount -eq 3) { $appFolders += 'admin_dashboard' }
    foreach ($appFolder in $appFolders) {
        Push-Location -LiteralPath (Join-Path $demoRoot "apps/$appFolder")
        try {
            & flutter.bat build web --debug --no-pub --dart-define=USE_FIREBASE_EMULATORS=true
            if ($LASTEXITCODE -ne 0) { throw "The $appFolder web build failed. Check the Flutter output." }
        } finally {
            Pop-Location
        }
    }
}
if ($BuildOnly) {
    Write-Output "The $AppCount web builds are ready. Run the launcher without -BuildOnly to start the demo."
    exit 0
}
$runtimeRoot = $demoRoot
if ($sourceCheckout) { $runtimeRoot = Join-Path $demoRoot 'build/demo-runtime' }
$logDirectory = Join-Path $runtimeRoot 'logs'
$dataDirectory = Join-Path $runtimeRoot 'demo-data'
New-Item -ItemType Directory -Path $logDirectory -Force | Out-Null
foreach ($backendFolder in @('backend/functions', 'backend/firebase')) {
    $installationMarker = Join-Path $demoRoot "$backendFolder/node_modules/.mindcare-installed"
    $lockfileHash = (Get-FileHash -LiteralPath (Join-Path $demoRoot "$backendFolder/package-lock.json") -Algorithm SHA256).Hash
    $installedHash = ''
    if (Test-Path -LiteralPath $installationMarker) {
        $installedHash = [System.IO.File]::ReadAllText($installationMarker).Trim()
    }
    if ($installedHash -ne $lockfileHash) {
        & npm.cmd --prefix (Join-Path $demoRoot $backendFolder) ci
        if ($LASTEXITCODE -ne 0) { throw 'Dependency setup failed. Check the internet connection and retry.' }
        [System.IO.File]::WriteAllText($installationMarker, $lockfileHash)
    }
}
$secretPath = Join-Path $demoRoot 'backend/functions/.secret.local'
if (!(Test-Path -LiteralPath $secretPath)) {
    $secureKey = Read-Host 'Enter the Gemini key (hidden), or leave empty for the keyword demo' -AsSecureString
    $geminiKey = [System.Net.NetworkCredential]::new('', $secureKey).Password
    [System.IO.File]::WriteAllText($secretPath, "GEMINI_API_KEY=$geminiKey`n", [System.Text.UTF8Encoding]::new($false))
    $geminiKey = $null
}
$hasGeminiKey = [System.Text.RegularExpressions.Regex]::IsMatch(
    [System.IO.File]::ReadAllText($secretPath), '(?m)^GEMINI_API_KEY=\S+')
$settingsPath = Join-Path $demoRoot 'backend/functions/.env.local'
if (!(Test-Path -LiteralPath $settingsPath)) {
    $enabledSetting = 'false'
    if ($hasGeminiKey) { $enabledSetting = 'true' }
    $settings = "GEMINI_ENABLED=$enabledSetting`nGEMINI_MODEL=gemini-3.5-flash-lite`nGEMINI_SYNTHETIC_STUDENT_IDS=student-demo`nGEMINI_MAX_REQUESTS_PER_DAY=50`n"
    [System.IO.File]::WriteAllText($settingsPath, $settings, [System.Text.UTF8Encoding]::new($false))
}
if (!$hasGeminiKey) {
    $settings = [System.IO.File]::ReadAllText($settingsPath)
    if ([regex]::IsMatch($settings, '(?m)^GEMINI_ENABLED=true\s*$')) {
        throw 'Your existing settings enable Gemini, but the local key is empty. Add the key or set GEMINI_ENABLED=false in .env.local.'
    }
    Write-Output 'Gemini is off. The keyword and human-review demonstration remains available.'
}
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FUNCTIONS_EMULATOR = 'true'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
$env:FUNCTIONS_EMULATOR_HOST = '127.0.0.1:5001'
$env:FUNCTIONS_DISCOVERY_TIMEOUT = '300'

$nodePath = (Get-Command node.exe).Source
$webRoot = Join-Path $demoRoot 'web'
if ($sourceCheckout) { $webRoot = $demoRoot }
$webArguments = '"{0}" "{1}" 8301 {2}' -f (Join-Path $demoRoot 'scripts/demo/serve_apps.js'), $webRoot, $AppCount
$prepareArguments = '"{0}" "{1}"' -f (Join-Path $demoRoot 'scripts/demo/prepare_demo.js'), $demoRoot
$webProcess = $null
$prepareProcess = $null
try {
    $webProcess = Start-Process -FilePath $nodePath -ArgumentList $webArguments -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $logDirectory 'web.log') -RedirectStandardError (Join-Path $logDirectory 'web-error.log')
    $prepareProcess = Start-Process -FilePath $nodePath -ArgumentList $prepareArguments -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $logDirectory 'preparation.log') -RedirectStandardError (Join-Path $logDirectory 'preparation-error.log')
    Write-Output ('Wait until ' + (Join-Path $logDirectory 'preparation.log') + ' says Demo ready before signing in.')
    Write-Output 'Student: http://127.0.0.1:8301   Counsellor: http://127.0.0.1:8302'
    if ($AppCount -eq 3) { Write-Output 'Admin: http://127.0.0.1:8303' }
    Write-Output 'Leave this window open. Press Ctrl+C to stop and export local demo data.'
    $firebaseArguments = @('emulators:start', '--project', 'demo-mindcare', '--only', 'auth,firestore,functions',
        '--config', 'backend/firebase/firebase.json', '--export-on-exit', $dataDirectory)
    if (Test-Path -LiteralPath (Join-Path $dataDirectory 'firebase-export-metadata.json')) {
        $firebaseArguments += @('--import', $dataDirectory)
    }
    & $nodePath (Join-Path $demoRoot 'backend/firebase/node_modules/firebase-tools/lib/bin/firebase.js') @firebaseArguments
    if ($LASTEXITCODE -ne 0) { throw 'The emulator stopped with an error. Check its console output.' }
} finally {
    foreach ($startedProcess in @($webProcess, $prepareProcess)) {
        if ($startedProcess -and !$startedProcess.HasExited) {
            Stop-Process -Id $startedProcess.Id -ErrorAction SilentlyContinue
        }
    }
}
