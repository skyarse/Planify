# Статус модулей Planlet

Актуальная сводка состояния компонентов Planlet (на базе форка Planify `4.20.x`) и известных пробелов.

## Настольное приложение (Linux `x86_64`)

| Область | Статус | Комментарий |
| --- | --- | --- |
| Задачи, подзадачи, секции, проекты, метки, приоритеты, вложения | Готово | Локальная БД SQLite (WAL + индексы), режимы «Список» и «Доска», защита Inbox от удаления, корректная инвалидация кеша подзадач. |
| Markdown, ссылки, проверка орфографии | Готово | Rust-обработчик непересекающихся спанов (`markdown_spans.rs`), опциональный `libspelling`. |
| Напоминания и повторы | Готово | Абсолютные и относительные `VALARM` (libical 3/4), локальные уведомления и `TimeMonitor`. |
| Синхронизация CalDAV / Baïkal / Nextcloud | Готово | Discovery, `sync-collection` + ETag fallback, персистентная `OfflineQueue` с 3-way merge, серверные квирки, синхронизация эмодзи и описаний проектов (`cal:calendar-description`), покрытие mock-server тестами. |
| Nextcloud Deck | Унаследовано | Работает на коде upstream Planify. |
| Todoist и GNOME DE интеграции | Удалены намеренно | Убраны Todoist (сервис, OAuth-ключи, UI), EDS, GOA, GNOME Shell Search Provider и `org.gnome.ScreenSaver` (используется `org.freedesktop.ScreenSaver`). |
| Умный ввод дат (`chrono`) | Готово | Поддерживает русский (`ru`), английский (`en`) и испанский (`es`) с двуязычным fallback; в Quick Add распознанная дата вырезается вместе с последующими пробелами, а первая буква оставшегося текста делается заглавной. |
| Интерфейс, темы и локализация | Готово | GTK 4.22 / libadwaita 1.9 (`org.gnome.Platform//50`), узкие окна, ресайз сайдбара, темы (включая Dark / Dark Blue), языки `en`/`ru` с живым переключением. |
| Quick Add и CLI | Готово | Отдельные бинарники `io.github.skyarse.Planlet.quick-add` и `io.github.skyarse.Planlet.cli`, связь с основным окном через D-Bus. |
| Дистрибуция и CI | Готово | Flatpak + подписанный OSTree на GitHub Pages, AppImage + `zsync` (Gear Lever), Trivy security gate, Dependabot. |

## Известные пробелы

| Область | Текущее состояние |
| --- | --- |
| Android-компаньон (`android/`) | Экспериментальная версия `0.1.0-dev` (`local.plan.tasks`): локальные задачи и односторонний импорт VTODO из CalDAV; не синхронизирована с релизами Planlet. |
| Покрытие автотестами | Покрыты CalDAV, SQLite `Database`/`Store`, `JsonUtils`, `DueDate`, распознавание дат, сортировка, Markdown и CLI-валидация; GUI и Nextcloud Deck покрыты слабо. |
