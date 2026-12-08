# Creates the permanent signing key for Android releases. Run it yourself, once:
#   .\tool\create_signing_key.ps1
# It writes the key outside the project, and android\key.properties (ignored by
# git) so that release builds can use it.
param([string]$KeystorePath = "$HOME\.android-keys\beep-reminder.jks")

$ErrorActionPreference = 'Stop'
$properties = Join-Path $PSScriptRoot '..\android\key.properties'

if (Test-Path $KeystorePath) { throw "A key already exists at $KeystorePath. Nothing was changed." }
if (Test-Path $properties) { throw 'android\key.properties already exists. Nothing was changed.' }

$keytool = @(
    "$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe"
    "$env:JAVA_HOME\bin\keytool.exe"
) | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $keytool) { $keytool = (Get-Command keytool).Source }

function Read-Secret($prompt) {
    $secure = Read-Host $prompt -AsSecureString
    (New-Object System.Net.NetworkCredential('', $secure)).Password
}

$password = Read-Secret 'Choose a signing password (8 or more characters, no spaces)'
if ($password -cnotmatch '^[!-~]{8,}$') {
    throw 'Use at least 8 letters, digits or symbols, without spaces. Nothing was created.'
}
if ($password -cne (Read-Secret 'Type it again')) { throw 'The passwords differ. Nothing was created.' }

New-Item -ItemType Directory -Force (Split-Path $KeystorePath) | Out-Null
# Passed through the environment so it never appears on a command line.
$env:BEEP_KEY_PASSWORD = $password
try {
    & $keytool -genkeypair -keystore $KeystorePath -storetype PKCS12 -alias beep `
        -keyalg RSA -keysize 4096 -validity 10000 -dname 'CN=Beep Reminder' `
        '-storepass:env' BEEP_KEY_PASSWORD '-keypass:env' BEEP_KEY_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw 'keytool could not create the key.' }
} finally {
    Remove-Item Env:BEEP_KEY_PASSWORD
}

$escaped = $password.Replace('\', '\\')
$storeFile = (Resolve-Path $KeystorePath).Path.Replace('\', '/')
[IO.File]::WriteAllLines($properties, [string[]]@(
        "storePassword=$escaped"
        "keyPassword=$escaped"
        'keyAlias=beep'
        "storeFile=$storeFile"
    ))

Write-Host ''
Write-Host "Key created: $KeystorePath"
Write-Host 'Now back up that file AND the password somewhere safe, such as a password manager.'
Write-Host 'Without both, you can never publish an update that installs over this one.'
