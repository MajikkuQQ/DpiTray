# Безопасность

## Откуда лучше брать DpiTray

Скачивай только из официальных релизов этого репозитория:  
https://github.com/MajikkuQQ/DpiTray/releases

Исходники лаунчера открыты — можно собрать сам через `build.bat`.

## Что скачивается при сборке

- `winws2` / WinDivert / lua / фейки — из официального архива [Flowseal/zapret-discord-youtube 2.0.0](https://github.com/Flowseal/zapret-discord-youtube/releases/tag/2.0.0), с проверкой SHA256 (`scripts/fetch-runtime.ps1`)
- TgWsProxy — только с официального релиза [Flowseal/tg-ws-proxy v1.12.0](https://github.com/Flowseal/tg-ws-proxy/releases/tag/v1.12.0), с проверкой SHA256 (`scripts/fetch-tgproxy.ps1`)

Не подкладывай в папку `bin` / `lua` / `tgproxy` файлы из случайных архивов и «сборников» из чатов — бери то, что качает сама сборка, или сверяй хеши.

## Права администратора

WinDivert нужен для работы на уровне сети, поэтому DpiTray запрашивает права администратора. Это нормально для таких инструментов.

## Благодарности

Спасибо **[bol-van](https://github.com/bol-van)** (zapret / zapret2), **[basil00](https://github.com/basil00)** (WinDivert) и **[Flowseal](https://github.com/Flowseal)** (zapret-discord-youtube, tg-ws-proxy).
