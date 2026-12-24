# DpiTray

Небольшой трей-лаунчер для Windows: помогает открывать привычные сервисы, когда сеть их режет или сильно тормозит.

Запускает `winws2` (ядро zapret2) со стратегиями из Flowseal 2.0.0 и узкими списками доменов — без «лечения» всего интернета сразу.

## Быстрый старт

```bat
build.bat
dist\START.bat
```

Или скачай готовый релиз, распакуй и запусти `START.bat` **от администратора**.

В трее выбери стратегию и нажми **Старт (zapret + TG)**.

## Стратегии

В комплекте все актуальные профили Flowseal 2.0.0:

`general`, `ALT`…`ALT14`, `SIMPLE FAKE`, `SIMPLE FAKE ALT`, `SIMPLE FAKE ALT2`, `FAKE TLS AUTO`…`ALT4`, `EXP`.

Какая сработает — зависит от провайдера. Не угадывай: открой в трее **Тест стратегий...**

## Тест стратегий

Как `service.bat` → Run Tests у Flowseal:

1. По очереди запускается каждая стратегия
2. Проверяются Discord, YouTube, Google, Cloudflare (HTTP / TLS 1.2 / TLS 1.3 + ping)
3. В таблице видно, где OK и где ERROR
4. Кнопка **Включить лучшую** выбирает стратегию с наибольшим числом успешных проверок

Проверка идёт несколько минут. Потом нажми **Старт**.

## Telegram

В трее есть пункт **Telegram (TgWsProxy)**. По умолчанию он стартует вместе с zapret.

В Telegram: **Настройки → Данные и память → Прокси** → MTProto `127.0.0.1:1443` (secret смотри в окне TgWsProxy).

## Если Discord пишет update failed

1. В `START.bat` выбери пункт про Discord / кэш  
2. Стратегия **SIMPLE FAKE ALT2** → Старт  
3. Перезапусти Discord

Рабочие файлы лежат в `C:\ProgramData\DpiTray`.

## Безопасность

Качай DpiTray из [релизов этого репозитория](https://github.com/MajikkuQQ/DpiTray/releases).  
Подробности — в [SECURITY.md](SECURITY.md).

## Благодарности

DpiTray — просто удобная обёртка. Спасибо людям, без чьих проектов этого бы не было:

- **[bol-van](https://github.com/bol-van)** — автор [zapret](https://github.com/bol-van/zapret) и [zapret2](https://github.com/bol-van/zapret2)
- **[basil00](https://github.com/basil00)** — автор [WinDivert](https://github.com/basil00/WinDivert)
- **[Flowseal](https://github.com/Flowseal)** — автор [zapret-discord-youtube](https://github.com/Flowseal/zapret-discord-youtube) и [tg-ws-proxy](https://github.com/Flowseal/tg-ws-proxy)

Если DpiTray помог — поддержите и их.
