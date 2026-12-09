# Архитектура Planlet

Planlet — форк Planify на GTK 4, libadwaita, Vala и небольшом Rust-модуле для разбора Markdown. Сборка описана в `meson.build`, идентификатор приложения — `io.github.skyarse.Planlet` (для профиля `development` — `io.github.skyarse.Planlet.Devel`).

## Модули репозитория

| Директория | Назначение |
| --- | --- |
| `core/` | Библиотека `libplanify`: модели данных, SQLite-слой, `Store`, клиенты синхронизации (CalDAV, Nextcloud Deck), утилиты, Rust-модуль `markdown_spans.rs` и общие GTK-виджеты. |
| `src/` | Настольное приложение: `App.vala`, `MainWindow.vala`, представления (`Project` в режимах списка и доски, `Scheduled`, `Label`), диалоги (`Preferences`, `QuickFind`, `ProductivityReport`) и UI-сервисы. |
| `quick-add/` | Отдельное окно быстрого добавления задач `io.github.skyarse.Planlet.quick-add`, взаимодействующее с основным процессом по D-Bus. |
| `cli/` | Консольная утилита `io.github.skyarse.Planlet.cli` (JSON-вывод проектов/задач, создание и обновление задач, уведомление окна по D-Bus). |
| `subprojects/chrono/` | Встроенный парсер дат на естественном языке (`ru`, `en`, `es`) с двуязычным fallback `ru` ↔ `en`. |
| `data/` и `po/` | Схема GSettings (`io.github.skyarse.Planlet.gschema.xml`), CSS-стили, SVG-иконки, man-страница и переводы (`en`, `ru`). |
| `test/` | Наборы автотестов Meson (`core`, `cli`, `caldav` с Python mock-сервером, `caldav-integration`). |
| `build-aux/` и `.github/` | Манифест Flatpak, сборка AppImage (`AppRun`, `stage.py`), генератор OSTree-репозитория для GitHub Pages, Trivy-сканер и CI workflows. |
| `android/` | Экспериментальный Android-компаньон на Java (`local.plan.tasks`, `0.1.0-dev`), собираемый отдельным workflow `.github/workflows/android.yml`. |

## Поток данных и хранение

```mermaid
flowchart LR
    UI["src/ (GTK 4 / libadwaita Views & Dialogs)"] <--> Store["core/Services/Store.vala"]
    Store <--> DB["core/Services/Database.vala (SQLite WAL)"]
    Store <--> CalDAV["core/Services/CalDAV/* + OfflineQueue"]
    Store <--> Deck["core/Services/Deck/*"]
    CLI["cli/ & quick-add/"] <--> DBus["src/Services/DBusServer.vala"]
    DBus --> Store
```

- **Хранилище (`core/Services/Database.vala`)**: локальная БД SQLite (`$XDG_DATA_HOME/io.github.skyarse.Planlet/database.db`) в режиме `WAL`, с `PRAGMA foreign_keys = ON`, `busy_timeout = 5000`, проверкой целостности и индексами по ключевым связям (`Items`, `Sections`, `Reminders`, `Attachments`). Основные таблицы: `Sources`, `Projects`, `Sections`, `Items`, `Labels`, `Reminders`, `Attachments`, `Queue`, `CurTempIds`, `OEvents`.
- **Контроллер состояния (`core/Services/Store.vala`)**: держит in-memory коллекции и кеши по `id` / `project_id` / подзадачам, рассылает GObject-сигналы представлениям и синхронизирует изменения с `Database`.
- **Безопасность памяти и сигналов**:
  - `core/Utils/SignalMap.vala` хранит подписки через `GLib.WeakRef`, исключая UAF при уничтожении виджетов.
  - `core/Utils/markdown_spans.rs` (подключается через C ABI `markdown_spans.h` и `markdown-spans.vapi`) выбирает непересекающиеся спаны Markdown с приоритетами.
  - Тяжёлые панели (`ItemSidebarView`, `MultiSelectToolbar`) инициализируются лениво; после синхронизации и вытеснения кешей вызывается `malloc_trim` (при наличии в glibc).

## Синхронизация

- **CalDAV (`core/Services/CalDAV/`)**:
  - `WebDAVClient.vala` и `CalDAVClient.vala` реализуют discovery (`.well-known/caldav`), `PROPFIND`/`PROPPATCH`/`REPORT`/`PUT`/`DELETE`, поддержку `sync-collection` с откатом на сравнение ETag, работу со слабыми ETag и WebDAV-редиректами.
  - Проектные эмодзи и описания синхронизируются через `cal:calendar-description`.
  - `OfflineQueue.vala` сохраняет операции создания, изменения, перемещения и удаления в таблицу `Queue` при отсутствии сети или ошибках сервера и при восстановлении связи выполняет 3-way merge по полям.
  - Поддерживаются абсолютные и относительные `VALARM` (для libical 3 и 4).
- **Nextcloud Deck (`core/Services/Deck/`)**: сохранён из upstream Planify. Интеграция Todoist полностью удалена.
- **Уведомления и системные сервисы (`src/Services/`)**:
  - `Notification.vala` и `TimeMonitor.vala` планируют уведомления по напоминаниям и пересчитывают расписание в полночь.
  - Интеграции GNOME DE (Evolution Data Server, GNOME Online Accounts, GNOME Shell Search Provider, `org.gnome.ScreenSaver`) удалены; используется стандартный `org.freedesktop.ScreenSaver` и `xdg-desktop-portal` (`libportal`).

## Сборка и проверка

CI (`.github/workflows/planlet.yml`) выполняет:
1. Unit-тесты Rust (`core/Utils/markdown_spans.rs`) и Meson (`--suite core --suite cli --suite caldav`).
2. Сборку Flatpak (рантайм `org.gnome.Platform//50`), подписанного GPG OSTree-репозитория и AppImage с `gh-releases-zsync`.
3. Сканирование безопасности Trivy по репозиторию, распакованному AppImage и Flatpak.
4. Публикацию OSTree на GitHub Pages и артефактов релиза на GitHub Releases (для `main`).
