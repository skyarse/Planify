# Planify

Планировщик задач для Linux (x86_64) с локальной базой SQLite и синхронизацией по CalDAV, Nextcloud и Todoist. Сборка на базе **Planify 4.20** (Vala, GTK 4, libadwaita, SQLite и Rust-модуль разбора Markdown), оптимизированная по памяти и адаптированная под Wayland и KDE Plasma.

## Быстрый старт

Готовые пакеты для Linux `x86_64` и контрольные суммы `SHA256SUMS` публикуются на странице [релизов GitHub](https://github.com/skyarse/Planify/releases/latest).

### AppImage

Скачайте `Planify-<version>-x86_64.AppImage`, сделайте файл исполняемым и запустите:

```sh
chmod +x Planify-*-x86_64.AppImage
./Planify-*-x86_64.AppImage
```

AppImage хранит настройки и локальную базу отдельно от других сборок — в профиле `planify-rust-preview` (`~/.local/share/planify-rust-preview`, `~/.config/planify-rust-preview`), и автоматически подхватывает системную конфигурацию GTK 4 (`~/.config/gtk-4.0`).

Для обновления достаточно заменить файл `.AppImage` новой версией — данные профиля сохраняются.

### Flatpak

Убедитесь, что подключён репозиторий Flathub (нужен для рантайма `org.gnome.Platform//50`), затем установите пакет:

```sh
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user Planify-*-x86_64.flatpak
flatpak run io.github.alainm23.planify.Devel
```

Для обновления установите новый `.flatpak` той же командой `flatpak install --user` — пользовательские данные и настройки сохраняются.

### Проверка контрольных сумм

```sh
sha256sum -c SHA256SUMS
```

## Возможности и отличия сборки

- Локальные проекты, секции, подзадачи, метки, приоритеты, напоминания, повторы, режимы «Список» и «Доска» (Kanban), поиск и резервные копии.
- Синхронизация задач по CalDAV (включая Baïkal), Nextcloud и Todoist.
- Лёгкая сборка без зависимостей Evolution Data Server и GNOME Online Accounts (`-Devolution=false -Dgoa=false`).
- Виртуализированный пикер эмодзи для проектов на `Gtk.GridView` с поддержкой русского и английского поиска и категорий GTK.
- Индексированный SQLite в режиме WAL, ленивое создание тяжёлых виджетов строк задач и исправленные утечки сигналов и поповеров.
- Поддержка аппаратного рендеринга Wayland / Vulkan и нативного оформления GTK 4 в KDE Plasma.

## Исходный код и проверка

Исходники и скрипты упаковки AppImage/Flatpak находятся в архиве [rust-preview/Planify-4.20-AppImage-source.tar.gz](rust-preview/Planify-4.20-AppImage-source.tar.gz). Сборка, модульные тесты (Rust и Meson) и упаковка выполняются автоматически в GitHub Actions ([.github/workflows/planify.yml](.github/workflows/planify.yml)).

## Лицензия и авторы

Распространяется по лицензии **GPL-3.0-or-later** (полный текст в [LICENSE](LICENSE)).
Основано на проекте [alainm23/planify](https://github.com/alainm23/planify).
