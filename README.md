# Помощник DeepSeek

**Плагин сообщества [YaJarvis](https://github.com/newfpv/YaJarvis)** · Lua · v1.1.3

**DeepSeek как альтернативный помощник (текстовая LLM) для YaJarvis.** Плагин позволяет подключить другого «мозга» — DeepSeek по собственному API-ключу — вместо встроенных провайдеров: OpenAI, Google Gemini, xAI Grok и ChatGPT.

[![release](https://img.shields.io/github/v/release/justvladcreate/yajarvis-plugin-deepseek?color=23232e&labelColor=14141b&style=flat-square)](https://github.com/justvladcreate/yajarvis-plugin-deepseek/releases/latest)
[![build](https://img.shields.io/github/actions/workflow/status/justvladcreate/yajarvis-plugin-deepseek/release.yml?label=build&color=23232e&labelColor=14141b&style=flat-square)](https://github.com/justvladcreate/yajarvis-plugin-deepseek/actions)
[![license](https://img.shields.io/badge/license-MIT-blue?style=flat-square)](LICENSE)

## Зачем это нужно

В YaJarvis уже есть несколько вариантов текстовой модели: OpenAI, Google Gemini, xAI Grok и ChatGPT по подписке. Этот плагин добавляет ещё один — **DeepSeek**. Вы вставляете свой API-ключ DeepSeek, выбираете плагин как текстовую модель в профиле ассистента и получаете другого помощника вместо имеющихся.

Плагин не заменяет голосовой движок и не создаёт отдельного голосового ассистента: он даёт именно **текстовую модель (LLM)**. Голосовой разговор может остаться у Gemini Live / GPT-Live / Grok Voice / ElevenLabs, а DeepSeek будет отвечать в переписке и выполнять поручения; в «Своём пайплайне (STT → LLM → TTS)» DeepSeek занимает шаг LLM.

## Что умеет

- Модели DeepSeek: `deepseek-flash` (быстрая, поддерживает инструменты) и `deepseek-v4-pro` (сложные задачи).
- **Помнит контекст разговора:** DeepSeek получает предыдущие сообщения диалога, поэтому понимает продолжение разговора и уточнения вроде «а теперь включи то же самое».
- **Умеет выполнять действия:** плагин передаёт DeepSeek список инструментов Джарвиса (музыка, поиск, умный дом, таймеры и другие), и модель может вызвать нужный инструмент, а не только ответить текстом.
- Выбор модели в профиле ассистента; если модель не указана — берётся модель из настроек плагина.
- Кнопка **«Проверить ключ и API»**: проверяет ключ, связь с `api.deepseek.com`, список моделей и баланс.

Технически плагин отправляет запросы в формате OpenAI Chat Completions (`POST /chat/completions` к `api.deepseek.com`) с полями `messages` (история) и `tools` (инструменты) — поэтому DeepSeek работает так же, как встроенные текстовые модели YaJarvis.

## Где использовать

Плагин добавляет альтернативную текстовую модель и выбирается в профиле ассистента:

- **Gemini Live / GPT-Live / Grok Voice / ElevenLabs**: вкладка **Модель** → поле **«Текстовая модель из плагина»** → **Помощник DeepSeek**. Голос остаётся у выбранного движка, а DeepSeek отвечает в переписке и выполняет поручения.
- **Свой пайплайн (STT → LLM → TTS)**: поле **«2. Текстовая модель (LLM)»** → **Помощник DeepSeek**. Поле «Модель (необязательно)» переопределяет модель из настроек плагина.

Примеры:

| Где | Что будет |
|---|---|
| Чат в панели | DeepSeek отвечает и помнит историю |
| Поручения ассистенту | Поиск музыки, инструменты и команды через DeepSeek |
| Сложный вопрос | `deepseek-v4-pro` в профиле или в поле модели |

## Установка

1. Откройте панель колонки с YaJarvis 0.10.5 или новее.
2. **Плагины → Каталог → От сообщества → Помощник DeepSeek → Установить.**
   Или **Плагины → Каталог → Плагин из файла** и загрузите `jarvis-plugin.zip` из [последнего релиза](https://github.com/justvladcreate/yajarvis-plugin-deepseek/releases/latest).
3. Откройте карточку плагина, вставьте **API-ключ DeepSeek** и нажмите **«Проверить ключ и API»**.

Колонка скачает архив из релиза, сверит `SHA256SUMS` и дальше сможет обновлять плагин сама.

## Настройки

| Настройка | Что делает | По умолчанию |
|---|---|---|
| API-ключ DeepSeek | Ключ из [консоли DeepSeek](https://platform.deepseek.com/api_keys). Хранится в настройках плагина на колонке и отправляется только на `api.deepseek.com` | — |
| Модель по умолчанию | `deepseek-flash` или `deepseek-v4-pro`. Если в профиле ассистента модель не указана, используется эта | `deepseek-flash` |

Кнопка **«Проверить ключ и API»** делает два запроса без расхода токенов: `GET /models` и `GET /user/balance`. В ответе показывает доступные модели, баланс или понятную ошибку (неверный ключ, нет связи, модель не найдена).

## Доступ

- Права: `network` — доступ в интернет.
- Сеть только к: `api.deepseek.com`.
- Плагин не запрашивает `storage`, `tools` или `commands`: это чистая текстовая модель.

## Как устроен

```
plugin.json      манифест: id, версия, права, настройки, кнопка проверки
main.lua         код плагина (Lua 5.4)
README.md        документация
LICENSE          MIT
.github/         проверка синтаксиса, сборка и релиз по тегу
```

## Разработка

```sh
luac -p main.lua   # проверить синтаксис (Lua 5.4)
```

**Выпуск версии.** Поднимите `version` в `plugin.json` и отправьте тег:

```sh
git tag v1.2.3 && git push origin v1.2.3
```

GitHub Actions проверит синтаксис, соберёт `jarvis-plugin.zip` и `SHA256SUMS` и опубликует релиз.

Плагин не является официальным продуктом DeepSeek или YaJarvis; API DeepSeek платный, ключ и баланс — на стороне пользователя.

## Лицензия

MIT
