param([switch]$CheckOnly)

$ErrorActionPreference = 'Stop'
$demoRoot = $PSScriptRoot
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
foreach ($requiredFile in @('backend/functions/package.json', 'backend/firebase/firebase.json',
    'web/student/index.html', 'web/counsellor/index.html', 'web/admin/index.html')) {
    if (!(Test-Path -LiteralPath (Join-Path $demoRoot $requiredFile))) {
        throw "Extract the complete demo ZIP before starting it. Missing: $requiredFile"
    }
}
if ($CheckOnly) {
    Write-Output 'Node, Java and packaged application files are available.'
    exit 0
}
$demoPorts = @(4000, 4400, 4500, 5001, 8080, 9099, 9150, 8301, 8302, 8303)
$occupiedPorts = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
    Where-Object { $_.LocalPort -in $demoPorts }
if ($occupiedPorts) {
    throw 'A required demo port is in use. Close older MindCare emulators and servers, then retry.'
}
New-Item -ItemType Directory -Path (Join-Path $demoRoot 'logs') -Force | Out-Null
foreach ($backendFolder in @('backend/functions', 'backend/firebase')) {
    $installationMarker = Join-Path $demoRoot "$backendFolder/node_modules/.mindcare-installed"
    if (!(Test-Path -LiteralPath $installationMarker)) {
        & npm.cmd --prefix (Join-Path $demoRoot $backendFolder) ci
        if ($LASTEXITCODE -ne 0) { throw 'Dependency setup failed. Check the internet connection and retry.' }
        [System.IO.File]::WriteAllText($installationMarker, 'Installed from the packaged lockfile.')
    }
}
$secretPath = Join-Path $demoRoot 'backend/functions/.secret.local'
if (!(Test-Path -LiteralPath $secretPath)) {
    $secureKey = Read-Host 'Enter the Gemini key (hidden), or leave empty for the keyword demo' -AsSecureString
    $geminiKey = [System.Net.NetworkCredential]::new('', $secureKey).Password
    [System.IO.File]::WriteAllText($secretPath, "GEMINI_API_KEY=$geminiKey`n", [System.Text.UTF8Encoding]::new($false))
    $geminiKey = $null
}
if (!(Test-Path -LiteralPath 'backend/functions/.env.local')) {
    Copy-Item -LiteralPath 'backend/functions/.env.example' -Destination 'backend/functions/.env.local'
}
$hasGeminiKey = [System.Text.RegularExpressions.Regex]::IsMatch(
    [System.IO.File]::ReadAllText($secretPath), '(?m)^GEMINI_API_KEY=\S+')
if (!$hasGeminiKey) {
    $settingsPath = Join-Path $demoRoot 'backend/functions/.env.local'
    $settings = [System.IO.File]::ReadAllText($settingsPath)
    $settings = [System.Text.RegularExpressions.Regex]::Replace($settings, '(?m)^GEMINI_ENABLED=[^\r\n]*', 'GEMINI_ENABLED=false')
    [System.IO.File]::WriteAllText($settingsPath, $settings, [System.Text.UTF8Encoding]::new($false))
    Write-Output 'Gemini is off. The keyword and human-review demonstration remains available.'
}
$env:GCLOUD_PROJECT = 'demo-mindcare'
$env:FUNCTIONS_EMULATOR = 'true'
$env:FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099'
$env:FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080'
$env:FUNCTIONS_EMULATOR_HOST = '127.0.0.1:5001'
$env:FUNCTIONS_DISCOVERY_TIMEOUT = '45'

$nodePath = (Get-Command node.exe).Source
$webArguments = '"{0}" "{1}"' -f (Join-Path $demoRoot 'scripts/demo/serve_apps.js'), (Join-Path $demoRoot 'web')
$prepareArguments = '"{0}" "{1}"' -f (Join-Path $demoRoot 'scripts/demo/prepare_demo.js'), $demoRoot
$webProcess = $null
$prepareProcess = $null
try {
    $webProcess = Start-Process -FilePath $nodePath -ArgumentList $webArguments -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $demoRoot 'logs/web.log') -RedirectStandardError (Join-Path $demoRoot 'logs/web-error.log')
    $prepareProcess = Start-Process -FilePath $nodePath -ArgumentList $prepareArguments -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $demoRoot 'logs/preparation.log') -RedirectStandardError (Join-Path $demoRoot 'logs/preparation-error.log')
    Write-Output 'Wait until logs/preparation.log says Demo ready before signing in.'
    Write-Output 'Student: http://127.0.0.1:8301   Counsellor: http://127.0.0.1:8302   Admin: http://127.0.0.1:8303'
    Write-Output 'Leave this window open. Press Ctrl+C to stop and export local demo data.'
    $firebaseArguments = @('emulators:start', '--project', 'demo-mindcare', '--only', 'auth,firestore,functions',
        '--config', 'backend/firebase/firebase.json', '--export-on-exit', 'demo-data')
    if (Test-Path -LiteralPath 'demo-data/firebase-export-metadata.json') {
        $firebaseArguments += @('--import', 'demo-data')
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
