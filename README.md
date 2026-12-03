# Club MStar: DLSS 5 + ReShade + 165 FPS

> [!CAUTION]
> **Использование этого мода на официальных серверах игры может привести к блокировке аккаунта.**
> Мод неофициальный и не связана с разработчиками Club MStar. Вы используете его на свой страх и риск.

Код установщика и настройки мода для Club MStar. Сам мод (архив со всеми файлами) скачивается
с сайта: https://mstar-presence.pages.dev/

Здесь лежит то, что написано для мода, чтобы можно было посмотреть, что именно он делает с игрой.
Чужие программы и библиотеки в репозиторий не входят — их список ниже.

## Что делает установщик (`install.ps1`)

1. Ищет папку игры (стандартные места на дисках и записи об установленных программах в реестре),
   спрашивает подтверждение или даёт выбрать папку вручную.
2. Проверяет, что игра закрыта, и показывает, какая у вас видеокарта.
3. Перед копированием сохраняет оригинальные файлы игры в папку `_dlss5_backup` внутри папки игры.
4. Копирует файлы мода в `Binaries` игры.
5. Снимает ограничение 60 FPS: меняет лимит в `NurienGame\Config\DefaultEngine.ini` на 165
   и пересчитывает файл проверки `NurienGame\Build\Hashes.sha`, иначе игра не запустится.
   Делается только для известной версии клиента (проверка по SHA-1 файла).
   Код этого шага (`MStarPatch.cs`) в репозиторий не выложен — он есть в архиве мода.

`uninstall.ps1` возвращает файлы из `_dlss5_backup` и удаляет то, что мод добавил.

Мод ничего не скачивает из интернета и никуда ничего не отправляет.

## Настройки

- `files/Binaries/ReShade.ini`, `ReShadePreset.ini` — ReShade и набор эффектов (меню — клавиша Home)
- `files/Binaries/dgVoodoo.conf` — dgVoodoo2 (переводит игру с DirectX 9 на современный DirectX)
- `files/Binaries/dlss5-feed.cfg` — DLSS5 Feeder
- `files/Binaries/host64/OptiScaler.ini`, `host64/ReShade.ini` — настройки 64-битного помощника, который запускает DLSS

## Чужие компоненты в архиве мода

- [ReShade](https://reshade.me/) 6.8.0 — `dxgi.dll`
- [dgVoodoo2](https://dege.freeweb.hu/) 2.87.6 — `d3d9.dll`, `dgVoodooCpl.exe`
- [OptiScaler](https://github.com/optiscaler/OptiScaler) — `host64/winmm.dll`
- DLSS5 Feeder — `dlss5-feed.addon32`, `host64/dlss5-feed-host64.exe`
- NVIDIA DLSS — `host64/nvngx_dlss.dll`, `host64/nvngx_dlssnr.dll`, `host64/nvngx.dll_dlssnr.dll`
- Шейдеры ReShade: qUINT, MartysMods, SweetFX, lumenite и другие (`reshade-shaders`)
