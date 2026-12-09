<p align="center">
  <img src="data/planlet-logo.svg" width="96" height="96" alt="Planlet logo">
</p>

<h1 align="center">Planlet</h1>

<p align="center">
  Лёгкий планировщик задач для Linux (<code>x86_64</code>) с SQLite, CalDAV и Nextcloud.<br>
  Форк <a href="https://github.com/alainm23/planify">Planify</a> (GTK 4, libadwaita, Vala, Rust), оптимизированный по памяти, размеру и стабильности под Wayland и KDE Plasma.
</p>

<p align="center">
  <a href="https://github.com/skyarse/Planlet/releases/latest"><img src="https://img.shields.io/github/v/release/skyarse/Planlet?label=release" alt="Latest Release"></a>
  <a href="https://github.com/skyarse/Planlet/actions/workflows/planlet.yml"><img src="https://github.com/skyarse/Planlet/actions/workflows/planlet.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--or--later-blue" alt="GPL-3.0-or-later"></a>
</p>

## О проекте

**Planlet** — облегчённый и доработанный форк [alainm23/planify](https://github.com/alainm23/planify). Сохраняет весь основной функционал планировщика (локальные проекты, секции, подзадачи, метки, приоритеты, напоминания, повторы, режимы «Список» и «Доска», Quick Add, CLI, синхронизацию с CalDAV / Baïkal / Nextcloud), но избавлен от тяжёлых зависимостей, Todoist, утечек памяти и лишних языков.

## Установка

Готовые пакеты для Linux `x86_64` и контрольные суммы `SHA256SUMS` доступны на странице [релизов GitHub](https://github.com/skyarse/Planlet/releases/latest).

### AppImage

Скачайте `Planlet-x86_64.AppImage`, сделайте файл исполняемым и запустите:

```sh
chmod +x Planlet-x86_64.AppImage
./Planlet-x86_64.AppImage
```

В AppImage встроена информация об обновлениях (`gh-releases-zsync` через `Planlet-x86_64.AppImage.zsync`), поэтому менеджеры вроде **Gear Lever** автоматически подхватывают обновления из GitHub Releases. AppImage хранит данные и настройки в изолированном профиле `~/.local/share/planlet` и `~/.config/planlet`, автоматически подхватывает оформление GTK 4 (`~/.config/gtk-4.0`) и при первом запуске переносит существующий профиль от прежних сборок `planify-rust-preview`.

### Flatpak

Установка с автоматическими обновлениями и полными метаданными (иконка, описание, лицензия и релизы в KDE Discover / GNOME Software) через подписанный OSTree-репозиторий:

```sh
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak remote-add --user --if-not-exists planlet https://skyarse.github.io/Planlet/Planlet.flatpakrepo
flatpak install --user planlet io.github.skyarse.Planlet
flatpak run io.github.skyarse.Planlet
```

Если ранее Planlet устанавливался через `Planlet.flatpakref` и в KDE Discover не отображается иконка или метаданные (из-за флага `no-enumerate`), один раз включите индексацию репозитория и обновите AppStream:

```sh
flatpak remote-modify --user --enumerate planlet
flatpak update --user --appstream planlet
```

Либо офлайн-установка из `.flatpak`-бандла со страницы релизов (нужен Flathub для рантайма `org.gnome.Platform//50`):

```sh
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user Planlet-*-x86_64.flatpak
flatpak run io.github.skyarse.Planlet
```

### Проверка контрольных сумм

```sh
sha256sum -c SHA256SUMS
```

## Отличия от оригинального Planify

- **Без лишних интеграций**: полностью удалены Evolution Data Server, GNOME Online Accounts, GNOME Shell Search Provider, Todoist и зависимость от `org.gnome.ScreenSaver` (используется стандартный `org.freedesktop.ScreenSaver`).
- **Надёжная синхронизация CalDAV**: персистентная оффлайн-очередь с 3-way merge по полям и индикатором оффлайна в заголовке, относительные напоминания `VALARM` (libical 3 и 4), обработка серверных особенностей (слабые ETag, канонизация URL, WebDAV-редиректы), откат UI при ошибках сервера и синхронизация эмодзи/описания проектов через `cal:calendar-description`.
- **Умный ввод дат на русском и английском**: распознавание дат вроде «17 июля», «завтра в 15:00», «в пятницу», «через 3 дня», «каждые 2 недели» с автоматическим вырезанием распознанной даты (вместе с пробелами после неё) и переводом первой буквы оставшегося текста в заглавную.
- **Низкий расход RAM**: виртуализированный пикер эмодзи на `Gtk.GridView` (с русским и английским поиском), ленивое создание тяжёлых виджетов (`ItemSidebarView`, `MultiSelectToolbar`, строки задач), SQLite в режиме WAL с индексами, безопасная отписка сигналов через `GLib.WeakRef` (`Utils.SignalMap`) и освобождение памяти после синхронизации.
- **Стабильность на Wayland / KDE Plasma**: рантайм `org.gnome.Platform//50` (GTK 4.22, libadwaita 1.9), адаптивная вёрстка для узких окон, перетаскиваемый ресайз боковой панели, воспроизведение звука завершения задач через `pw-play`/`paplay` в AppImage без падений GStreamer.
- **Только нужные языки**: в поставке оставлены только английский и русский (`en` / `ru`) с переключателем языка прямо в настройках.

## Документация

- [ARCHITECTURE.md](ARCHITECTURE.md) — архитектура модулей, базы данных и синхронизации.
- [docs/planify-parity.md](docs/planify-parity.md) — актуальный статус компонентов и известных пробелов.

## Сборка и CI

Автоматическая сборка, тесты (Rust + Meson), упаковка AppImage/Flatpak, публикация подписанного OSTree-репозитория на GitHub Pages и проверка безопасности (Trivy) выполняются в [.github/workflows/planlet.yml](.github/workflows/planlet.yml).

## Лицензия и происхождение

Распространяется по лицензии **GPL-3.0-or-later** (см. [LICENSE](LICENSE)).

**Planlet** является форком проекта **[Planify](https://github.com/alainm23/planify)** авторства Alain M. Все права на оригинальный код и дизайн сохраняются за авторами upstream в соответствии с GPL-3.0.
