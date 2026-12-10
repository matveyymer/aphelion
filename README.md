<p align="center"><img src="www/icon.svg" alt="Логотип Aphelion" width="96"></p>
<h1 align="center">Aphelion</h1>
<p align="center">Интерактивная карта Солнечной системы и ближайших звёзд</p>
<p align="center"><a href="https://github.com/matveyymer/aphelion/releases/latest"><strong>Скачать Aphelion</strong></a> · <a href="https://github.com/matveyymer/aphelion/releases">Все релизы</a> · <a href="https://github.com/matveyymer/aphelion/issues">Сообщить об ошибке</a></p>

## Скачать

| Платформа | Файл | Что нужно знать |
| --- | --- | --- |
| Android | [APK](https://github.com/matveyymer/aphelion/releases/latest/download/Aphelion-android-debug.apk) | Тестовая сборка (debug), не из Google Play. |
| iPhone | [IPA](https://github.com/matveyymer/aphelion/releases/latest/download/Aphelion-ios-unsigned.ipa) | Без подписи. Для установки потребуется подписать IPA. Это не App Store и не TestFlight. |
| Windows | [Установщик](https://github.com/matveyymer/aphelion/releases/latest/download/Aphelion-windows-installer.exe) · [Портативная версия](https://github.com/matveyymer/aphelion/releases/latest/download/Aphelion-windows-portable.exe) | Сборки для 64-битной Windows. |

В каждом релизе есть список изменений и `SHA256SUMS.txt` для проверки файлов.

## Что внутри

- Карта Солнечной системы с орбитами, спутниками, космическими аппаратами и карточками тел. Можно переключаться между видом сверху и сбоку.
- Эфемериды JPL и расчёт взаимного притяжения для поддерживаемых тел Солнечной системы. Остальные траектории могут быть приближёнными.
- Каталог ближайших звёзд и экзопланет, визуализации нейтронных звёзд и календарь космических событий.
- Настройки доступности: крупный текст, повышенная контрастность и уменьшение движения и прозрачности.

## Разработка

Веб-часть находится в `src/`, готовая сборка в `www/`. Мобильные приложения используют Capacitor, версия для Windows использует Tauri.

```sh
npm ci
npm run build:web
npm run check:web
npm test
```

[Документация по исходникам](src/README.md) · [Журнал изменений](www/changelog.json)

### Публикация релиза

Дождитесь успешных сборок iOS, Android и Windows для нужного коммита в `main`. Откройте [Actions → Публикация релиза](https://github.com/matveyymer/aphelion/actions/workflows/publish-release.yml), нажмите **Run workflow** и вставьте полный SHA этого коммита. Версия и список изменений берутся из самого коммита. Уже опубликованные релизы не перезаписываются.
