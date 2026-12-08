#!/usr/bin/env python3

import re
import shutil
import subprocess
import sys
from pathlib import Path


HOST_LIBRARIES = {
    'ld-linux-x86-64.so.2', 'libc.so.6', 'libdl.so.2', 'libgcc_s.so.1',
    'libm.so.6', 'libpthread.so.0', 'libresolv.so.2', 'librt.so.1',
    'libstdc++.so.6', 'libutil.so.1', 'libdrm.so.2',
    'libEGL.so.1', 'libGL.so.1', 'libGLESv2.so.2', 'libGLX.so.0',
    'libGLdispatch.so.0', 'libvulkan.so.1',
    'libwayland-client.so.0', 'libwayland-egl.so.1', 'libwayland-cursor.so.0',
    'libexpat.so.1', 'libffi.so.8', 'libz.so.1', 'libzstd.so.1',
    'libgio-2.0.so.0', 'libglib-2.0.so.0', 'libgmodule-2.0.so.0',
    'libgobject-2.0.so.0', 'libgthread-2.0.so.0',
    'libpcre2-8.so.0', 'libfontconfig.so.1', 'libfreetype.so.6',
    'libgdk_pixbuf-2.0.so.0',
    'libgnutls.so.30', 'libp11-kit.so.0', 'libtasn1.so.6',
    'libnettle.so.8', 'libhogweed.so.6', 'libgmp.so.10',
    'libdbus-1.so.3', 'libsystemd.so.0', 'libudev.so.1', 'libcap.so.2',
    'libuuid.so.1', 'libgpg-error.so.0',
    'libX11.so.6', 'libxcb.so.1', 'libxcb-shm.so.0', 'libxcb-render.so.0',
    'libXext.so.6', 'libXfixes.so.3', 'libXi.so.6', 'libXrandr.so.2',
    'libXrender.so.1', 'libXcursor.so.1', 'libXdamage.so.1', 'libXinerama.so.1',
    'libXau.so.6', 'libXdmcp.so.6', 'libxkbcommon.so.0',
}
APP_ID = 'io.github.skyarse.Planlet'
ALLOWED_LOCALES = {'ru', 'en'}


def is_allowed_locale(name):
    return name in ALLOWED_LOCALES or name.startswith(('ru_', 'en_'))


def elf(path):
    if not path.is_file():
        return False
    with path.open('rb') as source:
        return source.read(4) == b'\x7fELF'


def find_library(name, search_dirs):
    for directory in search_dirs:
        candidate = directory / name
        if candidate.is_file():
            return candidate
    return None


def bundle_dependencies(appdir, search_dirs):
    destination = appdir / 'lib'
    destination.mkdir(parents=True, exist_ok=True)
    roots = [
        appdir / 'bin',
        appdir / 'libexec',
        appdir / 'lib' / 'gtk-4.0',
        appdir / 'lib' / 'enchant-2',
    ]
    pending = []
    for root in roots:
        if root.is_dir():
            pending.extend(path for path in root.rglob('*') if elf(path))

    visited = set()
    for path in pending:
        real_path = path.resolve()
        if real_path in visited:
            continue
        visited.add(real_path)
        dynamic = subprocess.check_output(['readelf', '-d', real_path], text=True)
        for name in re.findall(r'\(NEEDED\).*?\[([^]]+)\]', dynamic):
            if name in HOST_LIBRARIES or (destination / name).is_file():
                continue
            source = find_library(name, search_dirs)
            if source is None:
                searched = ', '.join(str(d) for d in search_dirs)
                raise SystemExit(f'{real_path.name} requires {name}, missing in [{searched}]')
            copy = destination / name
            shutil.copy2(source.resolve(), copy)
            pending.append(copy)


def copy_if_dir(src, dst, ignore=None):
    if src.is_dir():
        shutil.copytree(src, dst, symlinks=True, dirs_exist_ok=True, ignore=ignore)


def copy_gtk_schemas(src_schemas, dst_schemas):
    if not src_schemas.is_dir():
        return
    dst_schemas.mkdir(parents=True, exist_ok=True)
    for schema in src_schemas.glob('org.gtk.gtk4.*.gschema.xml'):
        shutil.copy2(schema, dst_schemas / schema.name)


def prune_locales(app_locale):
    if not app_locale.is_dir():
        return
    for entry in list(app_locale.iterdir()):
        if not is_allowed_locale(entry.name):
            if entry.is_dir() and not entry.is_symlink():
                shutil.rmtree(entry)
            else:
                entry.unlink()


def copy_emoji_resources(src_emoji, dst_emoji):
    if not src_emoji.is_dir():
        return
    dst_emoji.mkdir(parents=True, exist_ok=True)
    for res in src_emoji.glob('*.gresource'):
        if is_allowed_locale(res.stem):
            shutil.copy2(res, dst_emoji / res.name)


def copy_runtime_locales(app_locale, runtime_locale_root):
    if not app_locale.is_dir():
        return
    prune_locales(app_locale)
    sources = []
    if runtime_locale_root is not None and runtime_locale_root.is_dir():
        sources.append(('flatpak', runtime_locale_root))
    sys_locale = Path('/usr/share/locale')
    if sys_locale.is_dir():
        sources.append(('system', sys_locale))

    for lang_dir in app_locale.iterdir():
        if not lang_dir.is_dir():
            continue
        lang = lang_dir.name
        for domain in ('gtk40.mo', 'libadwaita.mo'):
            dst_mo = lang_dir / 'LC_MESSAGES' / domain
            if dst_mo.exists():
                continue
            for kind, root in sources:
                if kind == 'flatpak':
                    candidates = [
                        root / lang / 'share' / lang / 'LC_MESSAGES' / domain,
                        root / lang.split('_')[0] / 'share' / lang / 'LC_MESSAGES' / domain,
                    ]
                else:
                    candidates = [root / lang / 'LC_MESSAGES' / domain]
                found = next((c for c in candidates if c.is_file()), None)
                if found is not None:
                    dst_mo.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(found, dst_mo)
                    break


def copy_gtksourceview_data(src_gsv, dst_gsv):
    if not src_gsv.is_dir():
        return
    copy_if_dir(src_gsv / 'styles', dst_gsv / 'styles')
    src_specs = src_gsv / 'language-specs'
    if src_specs.is_dir():
        dst_specs = dst_gsv / 'language-specs'
        dst_specs.mkdir(parents=True, exist_ok=True)
        keep = {
            'def.lang', 'markdown.lang', 'html.lang', 'xml.lang', 'css.lang',
            'language2.rng', 'language.rng', 'language.dtd', 'styles.rng',
        }
        for spec in src_specs.iterdir():
            if spec.is_file() and spec.name in keep:
                shutil.copy2(spec, dst_specs / spec.name)


def strip_elfs(appdir):
    strip_bin = shutil.which('strip')
    if not strip_bin:
        return
    for root_name in ('bin', 'libexec', 'lib'):
        root = appdir / root_name
        if not root.is_dir():
            continue
        for path in root.rglob('*'):
            if path.is_symlink() or not elf(path):
                continue
            subprocess.run([strip_bin, '--strip-unneeded', str(path)], check=False)


def stage(app_files, runtime_files, appdir, runtime_locale=None):
    if appdir.exists():
        shutil.rmtree(appdir)
    appdir.mkdir(parents=True, exist_ok=True)

    for directory in ('bin', 'libexec', 'share'):
        copy_if_dir(app_files / directory, appdir / directory)

    rt_share = runtime_files / 'share'
    rt_lib = runtime_files / 'lib' / 'x86_64-linux-gnu'
    if not rt_lib.is_dir():
        rt_lib = runtime_files / 'lib'

    copy_emoji_resources(rt_share / 'gtk-4.0' / 'emoji', appdir / 'share' / 'gtk-4.0' / 'emoji')
    copy_gtksourceview_data(rt_share / 'gtksourceview-5', appdir / 'share' / 'gtksourceview-5')
    copy_if_dir(
        rt_share / 'icons' / 'Adwaita',
        appdir / 'share' / 'icons' / 'Adwaita',
        ignore=shutil.ignore_patterns('cursors'),
    )
    copy_gtk_schemas(rt_share / 'glib-2.0' / 'schemas', appdir / 'share' / 'glib-2.0' / 'schemas')

    copy_if_dir(
        rt_lib / 'gtk-4.0',
        appdir / 'lib' / 'gtk-4.0',
        ignore=shutil.ignore_patterns('libprintbackend-cups.so', 'media'),
    )
    copy_if_dir(rt_lib / 'enchant-2', appdir / 'lib' / 'enchant-2')

    schemas_dir = appdir / 'share' / 'glib-2.0' / 'schemas'
    if schemas_dir.is_dir():
        subprocess.check_call(['glib-compile-schemas', str(schemas_dir)])

    cursors = appdir / 'share' / 'icons' / 'Adwaita' / 'cursors'
    if cursors.exists():
        shutil.rmtree(cursors)

    copy_runtime_locales(appdir / 'share' / 'locale', runtime_locale)

    launcher = Path(__file__).with_name('AppRun')
    shutil.copy2(launcher, appdir / 'AppRun')
    (appdir / 'AppRun').chmod(0o755)

    desktop = appdir / 'share' / 'applications' / (APP_ID + '.desktop')
    desktop_text = desktop.read_text(encoding='utf-8')
    (appdir / desktop.name).write_text(desktop_text, encoding='utf-8')
    desktop.write_text(desktop_text, encoding='utf-8')

    metainfo_src = appdir / 'share' / 'metainfo' / (APP_ID + '.metainfo.xml')
    if metainfo_src.is_file():
        usr_metainfo = appdir / 'usr' / 'share' / 'metainfo'
        usr_metainfo.mkdir(parents=True, exist_ok=True)
        shutil.copy2(metainfo_src, usr_metainfo / (APP_ID + '.appdata.xml'))
        usr_apps = appdir / 'usr' / 'share' / 'applications'
        usr_apps.mkdir(parents=True, exist_ok=True)
        (usr_apps / desktop.name).write_text(desktop_text, encoding='utf-8')

    svg_icon = appdir / 'share' / 'icons' / 'hicolor' / 'scalable' / 'apps' / (APP_ID + '.svg')
    png_target = appdir / (APP_ID + '.png')
    if svg_icon.is_file() and shutil.which('rsvg-convert'):
        subprocess.check_call(['rsvg-convert', '-w', '256', '-h', '256', '-o', str(png_target), str(svg_icon)])
    elif svg_icon.is_file() and shutil.which('magick'):
        subprocess.check_call(['magick', '-background', 'none', str(svg_icon), '-resize', '256x256', str(png_target)])
    else:
        fallback = appdir / 'share' / 'icons' / 'hicolor' / '128x128' / 'apps' / (APP_ID + '.png')
        if fallback.is_file():
            shutil.copy2(fallback, png_target)
        elif svg_icon.is_file():
            png_target = appdir / (APP_ID + '.svg')
            shutil.copy2(svg_icon, png_target)

    dir_icon = appdir / '.DirIcon'
    if dir_icon.exists() or dir_icon.is_symlink():
        dir_icon.unlink()
    dir_icon.symlink_to(png_target.name)

    search_dirs = [
        app_files / 'lib',
        app_files / 'lib64',
        rt_lib,
        runtime_files / 'lib',
    ]
    bundle_dependencies(appdir, [d for d in search_dirs if d.is_dir()])
    strip_elfs(appdir)


if __name__ == '__main__':
    if len(sys.argv) == 4:
        app_files, runtime_files, appdir = (Path(arg).resolve() for arg in sys.argv[1:])
        stage(app_files, runtime_files, appdir, None)
    elif len(sys.argv) == 5:
        app_files, runtime_files, appdir, runtime_locale = (Path(arg).resolve() for arg in sys.argv[1:])
        stage(app_files, runtime_files, appdir, runtime_locale)
    else:
        raise SystemExit('Usage: stage.py APP_FILES RUNTIME_FILES APPDIR [RUNTIME_LOCALE_FILES]')
