# Haalt de laatste versie van main binnen en opent daarna het project in Godot.
# Lokale wijzigingen blijven staan. Lukt iets niet, dan blijft alles zoals het was.
param(
    [string]$Documents = "$env:USERPROFILE\Documents",
    [string]$Repo = "$Documents\Autobattler",
    [string]$Godot = "$Documents\Tools\Godot\Godot_v4.7.2-stable_win64.exe",
    [string]$BackupRoot = "$Documents\Autobattler-backups",
    [switch]$TestRun  # Geen vensters en Godot niet openen.
)
$ErrorActionPreference = 'Continue'
$env:GIT_TERMINAL_PROMPT = '0'
$script:Restore = @{}

$GitProgram = (Get-Command git -CommandType Application | Select-Object -First 1).Source
function Invoke-Git { & $GitProgram -c core.safecrlf=false -C $Repo @args 2>&1 | ForEach-Object { "$_" } }
# Alleen het antwoord, zonder waarschuwingen van git ertussen.
function Read-Git { & $GitProgram -c core.safecrlf=false -C $Repo @args 2>$null }

function Open-Godot {
    if ($TestRun) { Write-Host 'TEST: Godot openen'; return }
    Start-Process -FilePath $Godot -ArgumentList @('--editor', '--path', "`"$Repo`"")
}

function Stop-WithMessage([string]$Reason) {
    foreach ($file in $script:Restore.Keys) { Copy-Item -LiteralPath $script:Restore[$file] -Destination $file -Force }
    Write-Host "Niet bijgewerkt: $Reason"
    if ($TestRun) { exit 1 }
    Add-Type -AssemblyName System.Windows.Forms
    $text = "De laatste versie kon niet worden opgehaald.`n`n$Reason`n`nEr is niets kwijt. Wil je de versie openen die nu op je pc staat?"
    $answer = [System.Windows.Forms.MessageBox]::Show($text, 'Autobattler', 'YesNo', 'Warning')
    if ($answer -eq 'Yes') { Open-Godot }
    exit 1
}

# Dubbele instellingen in hetzelfde blok: dan hebben jij en de update dezelfde regel gewijzigd.
function Test-DuplicateSetting([string[]]$Lines) {
    $section = ''
    $seen = @{}
    foreach ($line in $Lines) {
        if ($line -match '^\[(.+)\]\s*$') { $section = $Matches[1]; continue }
        if ($line -match '^([A-Za-z_][\w/\.]*)=') {
            $key = "$section/$($Matches[1])"
            if ($seen.ContainsKey($key)) { return $true }
            $seen[$key] = $true
        }
    }
    return $false
}

if (-not (Test-Path -LiteralPath (Join-Path $Repo 'project.godot'))) { Stop-WithMessage "Het project staat niet in $Repo." }

if (-not $TestRun) {
    $running = Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" |
        Where-Object { $_.CommandLine -and $_.CommandLine.Replace('/', '\') -like "*$Repo*" -and $_.CommandLine -notlike "*$Repo-*" }
    if ($running) { Stop-WithMessage 'Godot of de game staat nog open. Sluit die eerst en start daarna opnieuw.' }
}

Write-Host 'Laatste versie ophalen...'
$output = Invoke-Git fetch origin main
if ($LASTEXITCODE -ne 0) { Stop-WithMessage "Geen verbinding met GitHub.`n$($output | Select-Object -Last 2 | Out-String)" }
$old = Read-Git rev-parse HEAD
$new = Read-Git rev-parse FETCH_HEAD
Invoke-Git merge-base --is-ancestor $new HEAD | Out-Null
if ($LASTEXITCODE -eq 0) {
    Write-Host 'Je hebt al de laatste versie.'
    Open-Godot
    exit 0
}

# Bestanden die lokaal zijn aangepast en ook in de update zitten, worden eerst los samengevoegd.
$local = @(Read-Git -c core.quotepath=off diff-index --name-only HEAD)
$incoming = @(Read-Git -c core.quotepath=off diff --no-renames --name-only HEAD $new)
$both = @($local | Where-Object { $incoming -contains $_ })
$merged = @{}
foreach ($file in $both) {
    # Alleen andere regeleinden, of importgegevens van een bestand dat verdwijnt: neem de update.
    $changes = Read-Git diff --ignore-cr-at-eol HEAD '--' $file
    $kept = Read-Git ls-tree --name-only $new '--' $file
    if (-not $changes -or ($file -like '*.import' -and -not $kept)) { continue }
    $mine = Read-Git hash-object -w '--' $file
    $base = Read-Git rev-parse "HEAD:$file"
    $theirs = Read-Git rev-parse "${new}:$file"
    if ("$mine$base$theirs" -notmatch '^[0-9a-f]{120}$') { Stop-WithMessage "De update en jij hebben allebei $file gewijzigd." }
    if ($file -eq 'project.godot') { $result = Read-Git merge-file --object-id --union $mine $base $theirs }
    else { $result = Read-Git merge-file --object-id $mine $base $theirs }
    if ($LASTEXITCODE -ne 0 -or "$result" -notmatch '^[0-9a-f]{40}$') { Stop-WithMessage "De update en jij hebben allebei $file gewijzigd." }
    if ($file -eq 'project.godot' -and (Test-DuplicateSetting @(Read-Git cat-file -p $result))) {
        Stop-WithMessage "De update en jij hebben dezelfde instelling in $file gewijzigd."
    }
    $merged[$file] = "$result"
}

if ($both.Count -gt 0) {
    $backup = Join-Path $BackupRoot (Get-Date -Format 'yyyy-MM-dd_HHmmss')
    foreach ($file in $both) {
        $target = Join-Path $backup $file
        New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
        Copy-Item -LiteralPath (Join-Path $Repo $file) -Destination $target -ErrorAction SilentlyContinue
        if (-not (Test-Path -LiteralPath $target)) { Stop-WithMessage "Er kon geen kopie van $file worden gemaakt." }
        $script:Restore[(Join-Path $Repo $file)] = $target
    }
    foreach ($file in $both) { Invoke-Git checkout HEAD '--' $file | Out-Null }
}

$output = Invoke-Git merge --ff-only $new
if ($LASTEXITCODE -ne 0) { Stop-WithMessage "Git weigert de update.`n$($output | Select-Object -First 6 | Out-String)" }

foreach ($file in $both) {
    if (-not $merged.ContainsKey($file)) {
        $script:Restore.Remove((Join-Path $Repo $file))
        continue
    }
    Invoke-Git update-index --cacheinfo "100644,$($merged[$file]),$file" | Out-Null
    Invoke-Git checkout-index -f '--' $file | Out-Null
    $ok = $LASTEXITCODE -eq 0
    Invoke-Git reset -q '--' $file | Out-Null
    if (-not $ok) { Stop-WithMessage "Je eigen wijzigingen in $file konden niet worden teruggezet. De kopie staat in $backup." }
}

Write-Host 'Bijgewerkt. Nieuw in deze versie:'
Read-Git log --first-parent --format='  - %b' "$old..$new" | Where-Object { $_.Trim(' -') } | Select-Object -First 10 | ForEach-Object { Write-Host $_ }
Open-Godot
if (-not $TestRun) { Start-Sleep -Seconds 5 }
exit 0
