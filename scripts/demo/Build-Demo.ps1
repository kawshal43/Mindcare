$ErrorActionPreference = 'Stop'
$repositoryRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$packageName = 'MindCare-Windows-Demo-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
$outputRoot = Join-Path $repositoryRoot 'build/delivery'
$packageRoot = Join-Path $outputRoot $packageName
New-Item -ItemType Directory -Path $packageRoot -Force | Out-Null

foreach ($appName in @('student', 'counsellor', 'admin')) {
    $appFolder = $appName + '_app'
    if ($appName -eq 'admin') { $appFolder = 'admin_dashboard' }
    $webBuild = Join-Path $repositoryRoot "apps/$appFolder/build/web"
    if (!(Test-Path -LiteralPath (Join-Path $webBuild 'main.dart.js'))) {
        throw "Build the $appName web app in emulator debug mode before packaging."
    }
    $destination = Join-Path $packageRoot "web/$appName"
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    Copy-Item -Path (Join-Path $webBuild '*') -Destination $destination -Recurse
}
foreach ($relativeFolder in @('backend/functions/src', 'backend/functions/scripts', 'scripts/demo')) {
    $destination = Join-Path $packageRoot $relativeFolder
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    Copy-Item -Path (Join-Path $repositoryRoot "$relativeFolder/*") -Destination $destination -Recurse
}
foreach ($relativeFile in @('backend/functions/package.json', 'backend/functions/package-lock.json',
    'backend/functions/.env.example', 'backend/functions/.secret.local.example', 'backend/firebase/package.json',
    'backend/firebase/package-lock.json', 'backend/firebase/firebase.json', 'backend/firebase/firestore.rules',
    'backend/firebase/firestore.indexes.json')) {
    $destination = Join-Path $packageRoot $relativeFile
    New-Item -ItemType Directory -Path (Split-Path -Parent $destination) -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $repositoryRoot $relativeFile) -Destination $destination
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Start-Demo.ps1') -Destination (Join-Path $packageRoot 'Start-Demo.ps1')
Copy-Item -LiteralPath (Join-Path $repositoryRoot 'docs/windows-demo.md') -Destination (Join-Path $packageRoot 'README.md')
$verificationText = [System.IO.File]::ReadAllText((Join-Path $repositoryRoot 'docs/reports/delivery-verification.md'))
$verificationText = $verificationText.Replace('(../windows-demo.md)', '(README.md)')
[System.IO.File]::WriteAllText((Join-Path $packageRoot 'VERIFICATION.md'), $verificationText, [System.Text.UTF8Encoding]::new($false))
$demoSettings = "GEMINI_ENABLED=true`nGEMINI_MODEL=gemini-3.5-flash-lite`nGEMINI_SYNTHETIC_STUDENT_IDS=student-demo`nGEMINI_MAX_REQUESTS_PER_DAY=50`n"
[System.IO.File]::WriteAllText((Join-Path $packageRoot 'backend/functions/.env.local'), $demoSettings, [System.Text.UTF8Encoding]::new($false))
if (Test-Path -LiteralPath (Join-Path $packageRoot 'backend/functions/.secret.local')) {
    throw 'The demo package must not contain a Gemini key.'
}
$archivePath = Join-Path $outputRoot "$packageName.zip"
Compress-Archive -LiteralPath $packageRoot -DestinationPath $archivePath
Write-Output $archivePath
