# Touchly - cree la cle de signature Android (cle d'importation) et le fichier android\key.properties
#
# A lancer depuis la racine du projet Flutter (le dossier qui contient pubspec.yaml) :
#   powershell -ExecutionPolicy Bypass -File .\creer-cle-touchly.ps1
#
# La cle est creee sur TON ordinateur et ne part nulle part.

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$props = Join-Path $root 'android\key.properties'

if (-not (Test-Path (Join-Path $root 'android\app\build.gradle.kts'))) {
    Write-Host "Lance ce script depuis la racine du projet Touchly (le dossier qui contient pubspec.yaml)." -ForegroundColor Red
    exit 1
}
if (Test-Path $props) {
    Write-Host "android\key.properties existe deja : la cle est deja configuree, rien a faire." -ForegroundColor Yellow
    exit 0
}

# keytool est fourni avec Android Studio
$candidates = @(
    "$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe",
    "$env:ProgramFiles\Android\Android Studio\jre\bin\keytool.exe",
    "$env:LOCALAPPDATA\Programs\Android Studio\jbr\bin\keytool.exe"
)
if ($env:JAVA_HOME) { $candidates += (Join-Path $env:JAVA_HOME 'bin\keytool.exe') }
$keytool = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $keytool) {
    $cmd = Get-Command keytool -ErrorAction SilentlyContinue
    if ($cmd) { $keytool = $cmd.Source }
}
if (-not $keytool) {
    Write-Host "keytool introuvable. Il est fourni avec Android Studio : verifie qu'il est bien installe." -ForegroundColor Red
    exit 1
}

# Dossier de rangement de la cle
$defaultDir = Join-Path $env:USERPROFILE 'Documents\touchly-cle'
Write-Host ""
Write-Host "Ou ranger la cle ? Si c'est le PC du travail, mets plutot ta cle USB (ex. E:\touchly)."
$dir = Read-Host "Dossier (Entree = $defaultDir)"
if ([string]::IsNullOrWhiteSpace($dir)) { $dir = $defaultDir }
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$jks = Join-Path $dir 'upload-keystore.jks'
if (Test-Path $jks) {
    Write-Host "Le fichier $jks existe deja : je ne l'ecrase pas. Supprime-le ou choisis un autre dossier." -ForegroundColor Red
    exit 1
}

# Mot de passe (lettres, chiffres et symboles simples, sans accent ni antislash)
function Read-Plain([string]$prompt) {
    $s = Read-Host $prompt -AsSecureString
    $p = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try { return [Runtime.InteropServices.Marshal]::PtrToStringAuto($p) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($p) }
}
while ($true) {
    $a = Read-Plain "Choisis un mot de passe (8 caracteres minimum, sans accent)"
    $b = Read-Plain "Retape-le"
    if ($a -ne $b) { Write-Host "Les deux mots de passe sont differents, recommence." -ForegroundColor Yellow; continue }
    if ($a.Length -lt 8) { Write-Host "8 caracteres minimum." -ForegroundColor Yellow; continue }
    if ($a -match '[^\x21-\x7E]' -or $a.Contains('\')) {
        Write-Host "Evite les accents, les espaces et l'antislash \ ." -ForegroundColor Yellow; continue
    }
    break
}

# Creation de la cle
& $keytool -genkeypair -v -keystore $jks -storetype PKCS12 -keyalg RSA -keysize 2048 -validity 10000 `
    -alias upload -storepass $a -keypass $a -dname "CN=Touchly, O=Interactive Games, C=FR"
if ($LASTEXITCODE -ne 0) { Write-Host "La creation de la cle a echoue." -ForegroundColor Red; exit 1 }

# Fichier android\key.properties (lu par android\app\build.gradle.kts)
$storeFile = $jks.Replace('\', '/')
@(
    "storePassword=$a",
    "keyPassword=$a",
    "keyAlias=upload",
    "storeFile=$storeFile"
) | Set-Content -Path $props -Encoding ASCII
$a = $null; $b = $null

# Ne jamais envoyer la cle ni le mot de passe sur git
$gi = Join-Path $root 'android\.gitignore'
$content = if (Test-Path $gi) { Get-Content $gi -Raw } else { '' }
foreach ($line in @('key.properties', '**/*.jks')) {
    if ($content -notmatch [regex]::Escape($line)) { Add-Content -Path $gi -Value $line }
}

Write-Host ""
Write-Host "C'est fait." -ForegroundColor Green
Write-Host "  Cle       : $jks"
Write-Host "  Reglages  : android\key.properties"
Write-Host ""
Write-Host "IMPORTANT : sauvegarde le fichier upload-keystore.jks et ton mot de passe (gestionnaire de mots" -ForegroundColor Yellow
Write-Host "de passe + une copie sur un autre support). Sans eux, tu ne pourras plus mettre l'appli a jour." -ForegroundColor Yellow
Write-Host "Ne les envoie a personne et ne les mets jamais sur git." -ForegroundColor Yellow
Write-Host ""
Write-Host "Etape suivante :  flutter build appbundle --release"
