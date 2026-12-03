# Удаление мода DLSS 5 / ReShade / 165 FPS из Club MStar
$ErrorActionPreference = 'Stop'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$PatchedEngineSha1 = '412adba06b94245bba5302b97feccbc1dd963c8d'
function Say([string]$t, [string]$c = 'Gray') { Write-Host $t -ForegroundColor $c }

Say '=== Club MStar: удаление DLSS 5 + ReShade + 165 FPS ===' 'Cyan'

function Test-Game([string]$p) { return ($p -and (Test-Path (Join-Path $p '_dlss5_backup'))) }
$Game = $null
$cands = @((Split-Path $Here -Parent))
foreach ($d in [IO.DriveInfo]::GetDrives()) {
    if ($d.DriveType -eq 'Fixed' -and $d.IsReady) {
        foreach ($sub in @('MStar', 'Club MStar', 'ClubMStar', 'Games\MStar', 'Games\Club MStar')) { $cands += (Join-Path $d.RootDirectory.FullName $sub) }
    }
}
foreach ($c in $cands) { if (Test-Game $c) { $Game = $c; break } }
if (-not $Game) {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Выбери папку Club MStar, куда ставился мод'
    if ($dlg.ShowDialog() -ne 'OK' -or -not (Test-Game $dlg.SelectedPath)) { Say 'Мод в этой папке не найден.' 'Red'; exit 1 }
    $Game = $dlg.SelectedPath
}
Say "Папка игры: $Game"
while (Get-Process -Name 'Nurien' -ErrorAction SilentlyContinue) {
    Read-Host 'Игра запущена. Закрой Club MStar полностью и нажми Enter' | Out-Null
}

$Backup = Join-Path $Game '_dlss5_backup'
$addedList = Join-Path $Backup 'added.txt'

# 1. удалить файлы, которых не было до установки
if (Test-Path $addedList) {
    foreach ($rel in (Get-Content $addedList)) {
        if (-not $rel) { continue }
        $p = Join-Path $Game $rel
        if (Test-Path $p) { Remove-Item $p -Force }
    }
}
# логи и временные файлы мода
$Bin = Join-Path $Game 'Binaries'
foreach ($n in @('dlss5-feed.log', 'dlss5-feed-crash.dmp', 'ReShade.log', 'ReShade.ini.bak', 'ReShadePreset.ini.bak', 'dgVoodoo.conf.bak')) {
    $p = Join-Path $Bin $n; if (Test-Path $p) { Remove-Item $p -Force }
}
foreach ($dir in @('host64', 'reshade-shaders')) {
    $p = Join-Path $Bin $dir
    if (Test-Path $p) {
        Get-ChildItem $p -Recurse -File -Include '*.log' | Remove-Item -Force -ErrorAction SilentlyContinue
        # удаляем пустые папки снизу вверх
        Get-ChildItem $p -Recurse -Directory | Sort-Object { $_.FullName.Length } -Descending | Where-Object { -not (Get-ChildItem $_.FullName -Force) } | Remove-Item -Force
        if (-not (Get-ChildItem $p -Force)) { Remove-Item $p -Force }
    }
}

# 2. вернуть оригиналы
$engRel = 'NurienGame\Config\DefaultEngine.ini'
$shaRel = 'NurienGame\Build\Hashes.sha'
$curEng = Join-Path $Game $engRel
$restoreFps = $true
if (Test-Path $curEng) {
    $sha1 = [Security.Cryptography.SHA1]::Create()
    $h = ($sha1.ComputeHash([IO.File]::ReadAllBytes($curEng)) | ForEach-Object { $_.ToString('x2') }) -join ''
    # если игра обновилась и сама вернула свои файлы - старые копии не трогаем
    if ($h -ne $PatchedEngineSha1) { $restoreFps = $false }
}
Get-ChildItem $Backup -Recurse -File | Where-Object { $_.Name -ne 'added.txt' } | ForEach-Object {
    $rel = $_.FullName.Substring($Backup.Length + 1)
    if (-not $restoreFps -and ($rel -eq $engRel -or $rel -eq $shaRel)) { return }
    $dst = Join-Path $Game $rel
    New-Item -ItemType Directory -Path (Split-Path $dst -Parent) -Force | Out-Null
    Copy-Item $_.FullName $dst -Force
}
Remove-Item $Backup -Recurse -Force

Say ''
Say 'Готово: игра возвращена в исходное состояние.' 'Green'
