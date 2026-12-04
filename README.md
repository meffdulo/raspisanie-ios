# Shhdule для iOS

Порт расписания РГРТУ на SwiftUI для iOS 17 и новее. Текущий этап охватывает каталог групп, преподавателей и аудиторий, навигацию по неделям, выбор даты, чётность недели, переходы из пары в расписание преподавателя или аудитории, офлайн-кэш и темы Shhware, Softpaw и RSREU.

## Сборка и проверки

На macOS с Xcode 16.4 и iOS Simulator 18.5:

```sh
swift test
brew install xcodegen
xcodegen generate
xcodebuild test -project ShhSchedule.xcodeproj -scheme ShhSchedule \
  -destination 'platform=iOS Simulator,name=iPhone 16,OS=18.5'
```

GitHub Actions запускает модульные тесты, тестирует приложение на симуляторе, затем архивирует сборку для iPhone. Артефакт `ShhSchedule-unsigned-ipa` содержит неподписанный IPA. Для установки на устройство нужен IPA, подписанный с подходящим профилем Apple. Для подписанной сборки откройте сгенерированный проект в Xcode, укажите команду Apple Developer и подходящий Bundle ID в Signing & Capabilities, затем создайте архив и экспортируйте его из Organizer. Журналы Xcode и результат тестов доступны в артефакте `xcode-diagnostics`.

## Сверка с Android

Ориентир — [shh-schedule v1.1.0-prototype.10](https://github.com/kiran-why/shh-schedule/releases/tag/v1.1.0-prototype.10), коммит `deedc0707f42c3e12ca246180d56dd930d7b0c93`. APK релиза имеет SHA-256 `7f65a84a5a65f6e291d502ae3534c7343ca5ca75e505f8d091d15b485815fb2f`. Для интерфейса использованы экраны и палитры из репозитория Android. Старый iOS-код сохранён в ветке `archive/legacy-ios`.

При переносе следующих обновлений сравнивайте базовый коммит с новым Android-тегом. Изменения в `schedule/sources/rsreu` сверяйте с `RsreuParser` и `RsreuSource` в Swift-пакете. При изменениях формата добавьте или обновите HTML-фикстуру и проверьте дату понедельника по Москве, выбранную группу, чётность и разбор занятий. Контракт `ScheduleSource` отделяет загрузку от SwiftUI, а формат кэша версионируется в имени файла. Обновляйте базовый тег после прохождения тестов.

Журнал, библиотека, контакты, задания, отработки, виджеты, напоминания, терминал, игры и анимации Android требуют отдельного переноса. В этом этапе проверяется расписание РГРТУ.
