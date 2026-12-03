# Установщик DLSS 5 + ReShade + 165 FPS для Club MStar
# Запускается через INSTALL.bat
$ErrorActionPreference = 'Stop'
$Here  = Split-Path -Parent $MyInvocation.MyCommand.Path
$Files = Join-Path $Here 'files'
$Fps   = 165
$PatchedEngineSha1 = '412adba06b94245bba5302b97feccbc1dd963c8d'

function Say([string]$t, [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }
function Fail([string]$t) { Say ''; Say "ОШИБКА: $t" 'Red'; exit 1 }

Say '=== Club MStar: DLSS 5 + ReShade + 165 FPS ===' 'Cyan'
Say ''

try { Get-ChildItem -Path $Here -Recurse -File | Unblock-File } catch { }

# ---------- 1. Папка игры ----------
function Test-Game([string]$p) {
    return ($p -and (Test-Path (Join-Path $p 'Binaries\Nurien.exe')) -and (Test-Path (Join-Path $p 'NurienGame\Config')))
}

$cands = New-Object System.Collections.Generic.List[string]
$cands.Add((Split-Path $Here -Parent))
foreach ($d in [IO.DriveInfo]::GetDrives()) {
    if ($d.DriveType -ne 'Fixed' -or -not $d.IsReady) { continue }
    $r = $d.RootDirectory.FullName
    foreach ($sub in @('MStar', 'Club MStar', 'ClubMStar', 'Games\MStar', 'Games\Club MStar', 'Program Files\MStar', 'Program Files (x86)\MStar')) {
        $cands.Add((Join-Path $r $sub))
    }
}
foreach ($root in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')) {
    try {
        Get-ChildItem $root -ErrorAction SilentlyContinue | ForEach-Object {
            $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
            if ($p.DisplayName -like '*MStar*' -and $p.InstallLocation) { $cands.Add($p.InstallLocation.TrimEnd('\')) }
        }
    } catch { }
}

$Game = $null
foreach ($c in $cands) { if (Test-Game $c) { $Game = (Resolve-Path $c).Path; break } }

if ($Game) {
    Say "Найдена игра: $Game"
    $ans = Read-Host 'Ставить сюда? (Enter = да, n = выбрать другую папку)'
    if ($ans -match '^[nNнН]') { $Game = $null }
}
if (-not $Game) {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Выбери папку Club MStar (в ней лежат Binaries и NurienGame)'
    if ($dlg.ShowDialog() -ne 'OK') { Fail 'папка игры не выбрана.' }
    $Game = $dlg.SelectedPath
    if (-not (Test-Game $Game)) { Fail "в папке $Game нет Binaries\Nurien.exe. Нужна корневая папка игры." }
}
$Bin = Join-Path $Game 'Binaries'

# ---------- 2. Права на запись ----------
try {
    $t = Join-Path $Bin '__write_test.tmp'
    [IO.File]::WriteAllText($t, 'x'); Remove-Item $t -Force
} catch {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($isAdmin) { Fail "нет доступа на запись в $Bin" }
    Say 'Нужны права администратора, перезапускаю...' 'Yellow'
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$($MyInvocation.MyCommand.Path)`""
    exit 0
}

# ---------- 3. Игра должна быть закрыта ----------
while (Get-Process -Name 'Nurien' -ErrorAction SilentlyContinue) {
    Read-Host 'Игра запущена. Закрой Club MStar полностью и нажми Enter' | Out-Null
}

# ---------- 4. Видеокарта ----------
$gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
Say ('Видеокарта: ' + ($gpus -join ', '))
if (-not ($gpus -match 'NVIDIA')) {
    Say 'Видеокарта не NVIDIA: DLSS работать не будет (ReShade и 165 FPS - будут).' 'Yellow'
    $ans = Read-Host 'Продолжить? (y/n)'
    if ($ans -notmatch '^[yYдД]') { exit 0 }
} elseif (-not ($gpus -match 'RTX')) {
    Say 'Похоже, это не RTX: DLSS, скорее всего, не заработает.' 'Yellow'
}

# ---------- 5. Бэкап ----------
$Backup = Join-Path $Game '_dlss5_backup'
$firstInstall = -not (Test-Path $Backup)
if ($firstInstall) { New-Item -ItemType Directory -Path $Backup | Out-Null }
$addedList = Join-Path $Backup 'added.txt'
$added = New-Object System.Collections.Generic.List[string]
if (Test-Path $addedList) { Get-Content $addedList | ForEach-Object { $added.Add($_) } }

function Backup-One([string]$rel) {
    $src = Join-Path $Game $rel
    $dst = Join-Path $Backup $rel
    if (Test-Path $dst) { return }              # уже сохранён при прошлой установке
    if ($added.Contains($rel)) { return }       # это наш файл с прошлой установки
    if (Test-Path $src) {
        New-Item -ItemType Directory -Path (Split-Path $dst -Parent) -Force | Out-Null
        Copy-Item $src $dst -Force
    } else {
        $added.Add($rel)
    }
}

Say ''
Say 'Копирую файлы мода...' 'Cyan'
$srcBin = Join-Path $Files 'Binaries'
if (-not (Test-Path $srcBin)) { Fail 'не найдена папка files\Binaries рядом с установщиком. Распакуй архив целиком.' }
$modFiles = Get-ChildItem $srcBin -Recurse -File
foreach ($f in $modFiles) {
    $rel = 'Binaries\' + $f.FullName.Substring($srcBin.Length + 1)
    Backup-One $rel
    $dst = Join-Path $Game $rel
    New-Item -ItemType Directory -Path (Split-Path $dst -Parent) -Force | Out-Null
    Copy-Item $f.FullName $dst -Force
}
Say ("  скопировано файлов: " + $modFiles.Count) 'Green'

# ---------- 6. Модель DLSS 5 ----------
Say ''
$nrDll = Join-Path $Bin 'host64\nvngx_dlssnr.dll'
if ((Test-Path $nrDll) -and (Get-Item $nrDll).Length -gt 50MB) {
    Say '  DLSS 5: модель на месте' 'Green'
} else {
    Say '  DLSS 5: модель не найдена в паке, будет работать только DLAA. Попроси пак заново.' 'Yellow'
}
$opti = Join-Path $Bin 'host64\OptiScaler.ini'
$optiText = [IO.File]::ReadAllText($opti)
$optiText = [Text.RegularExpressions.Regex]::Replace($optiText, '(?m)^NvngxFeaturePath=[^\r\n]*', 'NvngxFeaturePath=auto')
[IO.File]::WriteAllText($opti, $optiText, (New-Object Text.UTF8Encoding $false))

# ---------- 7. Снятие ограничения 60 FPS ----------
Say ''
Say "Снимаю ограничение FPS (62 -> $Fps)..." 'Cyan'
$engPath = Join-Path $Game 'NurienGame\Config\DefaultEngine.ini'
$shaPath = Join-Path $Game 'NurienGame\Build\Hashes.sha'
$fpsStatus = ''
if (-not (Test-Path $engPath) -or -not (Test-Path $shaPath)) {
    $fpsStatus = 'пропущено: не найдены DefaultEngine.ini или Hashes.sha'
} else {
    if (-not ('MStarPatch' -as [type])) { Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $Here 'MStarPatch.cs'))) }
    $eng = [IO.File]::ReadAllBytes($engPath)
    $engSha = [MStarPatch]::Sha1Hex($eng)
    if ($engSha -eq $PatchedEngineSha1) {
        $fpsStatus = 'уже было снято раньше'
    } elseif ($engSha -ne [MStarPatch]::OrigEngineSha1) {
        $fpsStatus = 'пропущено: другая версия клиента (DefaultEngine.ini не совпадает). Напиши автору пака.'
    } else {
        try {
            Backup-One 'NurienGame\Config\DefaultEngine.ini'
            Backup-One 'NurienGame\Build\Hashes.sha'
            $newEng = [MStarPatch]::BuildPatchedEngine($eng, $Fps)
            $newSha = [MStarPatch]::BuildPatchedHashes([IO.File]::ReadAllBytes($shaPath), [MStarPatch]::OrigEngineSha1, $newEng)
            [IO.File]::WriteAllBytes($shaPath, $newSha)
            [IO.File]::WriteAllBytes($engPath, $newEng)
            $fpsStatus = "готово, лимит $Fps FPS"
        } catch {
            $fpsStatus = 'пропущено: ' + $_.Exception.Message
        }
    }
}
if ($fpsStatus -like 'пропущено*') { Say "  FPS: $fpsStatus" 'Yellow' } else { Say "  FPS: $fpsStatus" 'Green' }

$added | Sort-Object -Unique | Set-Content $addedList -Encoding UTF8

# ---------- Итог ----------
Say ''
Say '=== Готово! ===' 'Green'
Say 'Запусти игру. Появится маленькое окно "32-bit DLSS 5 Feeder" - это нормально, не закрывай его.'
Say 'Меню ReShade - клавиша Home. Эффект "DLSS 5 Feed" должен стоять с галочкой ПОД "LUMENITE: Kernel 2.0".'
Say 'После обновления игры запусти INSTALL.bat ещё раз. Удалить всё - UNINSTALL.bat.'
Say "Резервные копии оригинальных файлов: $Backup"
