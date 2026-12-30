# Выпуск релиза

Версия приложения хранится в `Cargo.toml` (`version = "1.0.0"`) и в теге релиза
(`v1.0.0`). Ядро zapret в поставку не входит: приложение скачивает его с GitHub
Flowseal при установке.

## CI

[`.github/workflows/ci.yml`](../.github/workflows/ci.yml) запускается на push в
`main`/`master`, на pull request и вручную. На `windows-2022` он:

1. устанавливает Rust из `rust-toolchain.toml` и компоненты `rustfmt`, `clippy`;
2. проверяет форматирование (`cargo fmt --all -- --check`);
3. запускает `clippy` с `-D warnings`;
4. прогоняет тесты (`cargo test --frozen --all-targets --all-features`) без
   установки ядра, изменения сети и живой службы;
5. собирает release-бинарник и загружает `zapret-panel.exe` как артефакт.

Тесты не требуют прав администратора и внешней сети. Живые тесты службы и
Telegram требуют явного локального opt-in — не включайте их в CI.

## Сборка релиза Windows

Релизы собираются локально на Windows:

```powershell
# 1. Release-бинарник (около 6 минут)
cargo build --locked --release --bin zapret-panel
Copy-Item target\release\zapret-panel.exe dist\zapret-panel.exe

# 2. Контрольная сумма портативного EXE
$hash = (Get-FileHash dist\zapret-panel.exe -Algorithm SHA256).Hash.ToLowerInvariant()
"$hash  zapret-panel.exe" | Set-Content dist\zapret-panel.exe.sha256 -Encoding ascii

# 3. Установщик NSIS 3 (PRODUCT_VERSION в installer.nsi должен совпадать с версией)
makensis packaging\windows\installer.nsi
$setup = "Zapret-Panel-Setup-1.0.0-x64.exe"
$hash = (Get-FileHash "dist\$setup" -Algorithm SHA256).Hash.ToLowerInvariant()
"$hash  $setup" | Set-Content "dist\$setup.sha256" -Encoding ascii
```

Перед публикацией проверьте, что в папке с ассетами лежат ровно четыре файла и
все контрольные суммы верны:

```sh
python -m unittest discover -s scripts -p 'test_release_assets.py' -v
python scripts/release_assets.py path/to/release-assets
```

## Публикация на GitHub

```sh
git tag -a v1.0.0 -m "Zapret Panel v1.0.0"
git push origin main v1.0.0

gh release create v1.0.0 \
  dist/Zapret-Panel-Setup-1.0.0-x64.exe \
  dist/Zapret-Panel-Setup-1.0.0-x64.exe.sha256 \
  dist/zapret-panel.exe \
  dist/zapret-panel.exe.sha256 \
  --title "Zapret Panel v1.0.0" --notes-file release-notes.md
```

В тексте релиза перечислите изменения, требования (Windows 10/11 x64, права
администратора) и SHA-256 обоих EXE. Для исправлений выпускайте новую версию.

Встроенное самообновление (`src/selfupdate.rs`) читает Atom-ленту релизов
`https://github.com/403off/zapret-panel/releases.atom`, выбирает самый новый
тег выше текущей версии и скачивает из него `zapret-panel.exe` и
`zapret-panel.exe.sha256`. Поэтому в каждом опубликованном релизе должны быть
все четыре ассета, а тег релиза (`vX.Y.Z`) должен совпадать с `version` в
`Cargo.toml`. Пока `.sha256` или EXE не загружены, релиз для обновления
пропускается. После публикации новой версии работающие копии при следующей
проверке (при запуске или по кнопке «Проверить» в настройках) предложат
обновление.

## Версия

`build.rs` берёт версию из `ZAPRET_PANEL_VERSION`, затем из `Cargo.toml`.
Локальная сборка и релиз поэтому показывают одну и ту же версию. При выпуске
новой версии поднимите `version` в `Cargo.toml`, `PRODUCT_VERSION` и
`VIProductVersion` в `packaging/windows/installer.nsi`, а также ссылки на
установщик в `README.md`.

## Установщик Windows

`packaging/windows/installer.nsi` собирает
`dist/Zapret-Panel-Setup-<version>-x64.exe` через NSIS 3
(`makensis packaging\windows\installer.nsi`). Он упаковывает release-версию
`dist/zapret-panel.exe` (требует права администратора через встроенный
манифест) вместе с `LICENSE` и `NOTICE.md`, устанавливает приложение в
`%ProgramFiles%\Zapret Panel`, создаёт ярлыки в меню «Пуск» и на рабочем столе,
регистрирует деинсталлятор и при необходимости удаляет службу и данные
приложения. При обновлении поверх старой версии установщик очищает устаревшие
записи кэша иконок проводника и поиска Windows, чтобы новые значки-щиты
подхватились сразу.

## macOS

Исходники macOS-версии наследуются от zapret-ui и собираются командой
`sh scripts/build-macos.sh` (`.app`, ZIP, DMG и контрольные суммы в `dist/`).
Готовые сборки macOS в релизах этого репозитория не публикуются.
[Подробности сборки и диагностики](macos.md).
