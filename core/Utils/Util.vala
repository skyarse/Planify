/*
* Copyright © 2023 Alain M. (https://github.com/alainm23/planify)
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public
* License as published by the Free Software Foundation; either
* version 3 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA
*
* Authored by: Alain M. <alainmh23@gmail.com>
*/

public class Util : GLib.Object {
    private static Util? _instance;
    public static Util get_default () {
        if (_instance == null) {
            _instance = new Util ();
        }

        return _instance;
    }

    /*
    *  Colors Utils
    */

    private Gee.HashMap<string, Objects.Color>? colors;
    public Gee.HashMap<string, Objects.Color> get_colors () {
        if (colors == null) {
            colors = new Gee.HashMap<string, Objects.Color> ();

            colors.set ("berry_red", new Objects.Color (30, _("Berry Red"), "berry_red", "#c42d78"));
            colors.set ("red", new Objects.Color (31, _("Red"), "red", "#e23d3d"));
            colors.set ("orange", new Objects.Color (32, _("Orange"), "orange", "#ff8a2a"));
            colors.set ("yellow", new Objects.Color (33, _("Yellow"), "yellow", "#f5c400"));
            colors.set ("olive_green", new Objects.Color (34, _("Olive Green"), "olive_green", "#9cab3a"));
            colors.set ("lime_green", new Objects.Color (35, _("Lime Green"), "lime_green", "#70c741"));
            colors.set ("green", new Objects.Color (36, _("Green"), "green", "#27983a"));
            colors.set ("mint_green", new Objects.Color (37, _("Mint Green"), "mint_green", "#55cbb0"));
            colors.set ("teal", new Objects.Color (38, _("Teal"), "teal", "#1492b2"));
            colors.set ("sky_blue", new Objects.Color (39, _("Sky Blue"), "sky_blue", "#139ef7"));
            colors.set ("light_blue", new Objects.Color (40, _("Light Blue"), "light_blue", "#7fb9e8"));
            colors.set ("blue", new Objects.Color (41, _("Blue"), "blue", "#3c6dff"));
            colors.set ("grape", new Objects.Color (42, _("Grape"), "grape", "#7b44e6"));
            colors.set ("violet", new Objects.Color (43, _("Violet"), "violet", "#a02adb"));
            colors.set ("lavender", new Objects.Color (44, _("Lavender"), "lavender", "#d89ae8"));
            colors.set ("magenta", new Objects.Color (45, _("Magenta"), "magenta", "#d6458d"));
            colors.set ("salmon", new Objects.Color (46, _("Salmon"), "salmon", "#f77c70"));
            colors.set ("charcoal", new Objects.Color (47, _("Charcoal"), "charcoal", "#666666"));
            colors.set ("grey", new Objects.Color (48, _("Grey"), "grey", "#a0a0a0"));
            colors.set ("taupe", new Objects.Color (49, _("Taupe"), "taupe", "#b99780"));

        }

        return colors;
    }

    public string get_color_name (string key) {
        return get_colors ().get (key).name;
    }

    public string get_color (string ? key) {
        if (key == null || key == "") {
            return "#1e63ec";
        }
        
        if (get_colors ().has_key (key)) {
            return get_colors ().get (key).hexadecimal;
        }

        var rgba = new Gdk.RGBA ();
        if (rgba.parse (key)) {
            return key;
        }

        return "#1e63ec";
    }

    public string get_random_color () {
        string returned = "berry_red";
        int random = GLib.Random.int_range (30, 50);
        foreach (var entry in get_colors ().entries) {
            if (entry.value.id == random) {
                returned = entry.key;
            }
        }

        return returned;
    }

    // Providers
    private Gee.HashMap<string, Gtk.CssProvider>? providers;
    public void set_widget_color (string ? color, Gtk.Widget ? widget) {
        if (color == null || color == "" || widget == null) {
            return;
        }
        
        if (providers == null) {
            providers = new Gee.HashMap<string, Gtk.CssProvider> ();
        }
 
        if (!providers.has_key (color)) {
            string style = """
                @define-color colorAccent %s;
                @define-color accent_color %s;
            """.printf (color, color);

            var style_provider = new Gtk.CssProvider ();
            style_provider.load_from_string (style);

            providers[color] = style_provider;
        }

        unowned Gtk.StyleContext style_context = widget.get_style_context ();
        var new_provider = providers[color];
        unowned Gtk.CssProvider? old_provider = widget.get_data<Gtk.CssProvider?> ("planlet-color-provider");
        if (old_provider == new_provider) {
            return;
        }
        if (old_provider != null) {
            style_context.remove_provider (old_provider);
        }
        style_context.add_provider (new_provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
        widget.set_data<Gtk.CssProvider?> ("planlet-color-provider", new_provider);
    }

    public void set_widget_priority (int priority, Gtk.Widget widget) {
        widget.remove_css_class ("priority-1-color");
        widget.remove_css_class ("priority-2-color");
        widget.remove_css_class ("priority-3-color");
        widget.remove_css_class ("priority-4-color");

        if (priority == Constants.PRIORITY_1) {
            widget.add_css_class ("priority-1-color");
        } else if (priority == Constants.PRIORITY_2) {
            widget.add_css_class ("priority-2-color");
        } else if (priority == Constants.PRIORITY_3) {
            widget.add_css_class ("priority-3-color");
        } else if (priority == Constants.PRIORITY_4) {
            widget.add_css_class ("priority-4-color");
        }
    }

    public void download_profile_image (string id, string avatar_url) {
        if (id == null) {
            return;
        }
        
        var file_path = File.new_for_path (get_avatar_path (id));
        var file_from_uri = File.new_for_uri (avatar_url);

        if (!file_path.query_exists ()) {
            MainLoop loop = new MainLoop ();

            file_from_uri.copy_async.begin (file_path, 0, Priority.DEFAULT, null, (current_num_bytes, total_num_bytes) => {}, (obj, res) => {
                try {
                    if (file_from_uri.copy_async.end (res)) {
                        // Services.EventBus.get_default ().avatar_downloaded ();
                    }
                } catch (Error e) {
                    debug ("Error: %s\n", e.message);
                }

                loop.quit ();
            });

            loop.run ();
        }
    }

    public string get_avatar_path (string id) {
        return GLib.Path.build_filename (
            Environment.get_user_data_dir () + "/io.github.skyarse.Planlet", id + ".jpg"
        );
    }

    public string generate_id (Objects.BaseObject? base_object = null) {
        if (base_object == null) {
            return Uuid.string_random ();
        }

        var collection = Services.Store.instance ().get_collection_by_type (base_object);
        var id = Uuid.string_random ();

        if (check_id_exists (collection, id)) {
            return generate_id (base_object);
        }

        return id;
    }

    private bool check_id_exists (Gee.ArrayList<Objects.BaseObject> items, string id) {
        bool returned = false;
        foreach (Objects.BaseObject base_object in items) {
            if (base_object.id == id) {
                returned = true;
                break;
            }
        }

        return returned;
    }

    public string generate_string () {
        return generate_id ();
    }

    public string get_encode_text (string text) {
        return text.replace ("&", "%26").replace ("#", "%23");
    }

    public string get_theme_name () {
        string returned = "";
        int appearance_mode = Services.Settings.get_default ().settings.get_enum ("appearance");
        
        switch (appearance_mode) {
            case 0:
                returned = _("Light");
                break;
            case 1:
                returned = _("Dark");
                break;
            case 2:
                returned = _("Dark Blue");
                break;
        }

        return returned;
    }

    private static bool orig_locale_captured = false;
    private static string? orig_language = null;
    private static string? orig_lc_all = null;
    private static string? orig_lc_messages = null;
    private static string? orig_lang = null;

    private static void capture_orig_locale_env () {
        if (orig_locale_captured) {
            return;
        }
        orig_language = Environment.get_variable ("LANGUAGE");
        orig_lc_all = Environment.get_variable ("LC_ALL");
        orig_lc_messages = Environment.get_variable ("LC_MESSAGES");
        orig_lang = Environment.get_variable ("LANG");
        orig_locale_captured = true;
    }

    public static string resolve_app_language (string saved_lang, string? language_env, string? lc_all_env, string? lc_messages_env, string? lang_env) {
        if (saved_lang == "ru" || saved_lang == "en") {
            return saved_lang;
        }

        string candidate = "";
        if (language_env != null && language_env.strip () != "") {
            candidate = language_env.split (":")[0].strip ();
        } else if (lc_all_env != null && lc_all_env.strip () != "") {
            candidate = lc_all_env.strip ();
        } else if (lc_messages_env != null && lc_messages_env.strip () != "") {
            candidate = lc_messages_env.strip ();
        } else if (lang_env != null && lang_env.strip () != "") {
            candidate = lang_env.strip ();
        }

        string code = candidate.down ();
        if ("@" in code) code = code.split ("@")[0];
        if ("." in code) code = code.split (".")[0];
        if ("_" in code) code = code.split ("_")[0];
        if ("-" in code) code = code.split ("-")[0];

        return (code == "ru") ? "ru" : "en";
    }

    public static string gettext_domain { get; private set; default = "io.github.skyarse.Planlet"; }

    public static void apply_language_setting (string saved_lang, string gettext_package, string default_locale_dir) {
        capture_orig_locale_env ();

        string effective = resolve_app_language (saved_lang, orig_language, orig_lc_all, orig_lc_messages, orig_lang);

        // LC_ALL overrides LANGUAGE and LC_MESSAGES on glibc; clear it so explicit selection applies uniformly.
        Environment.unset_variable ("LC_ALL");

        if (effective == "ru") {
            Environment.set_variable ("LANGUAGE", "ru_RU:ru", true);
            Environment.set_variable ("LC_MESSAGES", "ru_RU.UTF-8", true);
            Environment.set_variable ("LC_TIME", "ru_RU.UTF-8", true);
            Environment.set_variable ("LANG", "ru_RU.UTF-8", true);
            Intl.setlocale (LocaleCategory.ALL, "");
            string? active_msg = Intl.setlocale (LocaleCategory.MESSAGES, null);
            if (active_msg == null || active_msg == "C" || active_msg == "POSIX") {
                // GNU gettext ignores LANGUAGE when LC_MESSAGES is C/POSIX; use a UTF-8 locale if ru_RU is absent.
                if (Intl.setlocale (LocaleCategory.MESSAGES, "en_US.UTF-8") == null) {
                    Intl.setlocale (LocaleCategory.MESSAGES, "C.UTF-8");
                }
            }
        } else {
            // Stop GNU gettext from falling through KDE lists like LANGUAGE=en_US:ru into Russian.
            Environment.set_variable ("LANGUAGE", "C", true);
            Environment.set_variable ("LC_MESSAGES", "C.UTF-8", true);
            Environment.set_variable ("LC_TIME", "C.UTF-8", true);
            Environment.set_variable ("LANG", "C.UTF-8", true);
            if (Intl.setlocale (LocaleCategory.ALL, "C.UTF-8") == null) {
                Intl.setlocale (LocaleCategory.ALL, "C");
            }
        }

        string? env_locale_dir = Environment.get_variable ("PLANIFY_LOCALE_DIR");
        string langpack_dir = (env_locale_dir != null && env_locale_dir != "") ? env_locale_dir : default_locale_dir;
        gettext_domain = gettext_package;
        Intl.bindtextdomain (gettext_package, langpack_dir);
        Intl.bind_textdomain_codeset (gettext_package, "UTF-8");
        Intl.textdomain (gettext_package);

        if (env_locale_dir != null && env_locale_dir != "") {
            Intl.bindtextdomain ("gtk40", env_locale_dir);
            Intl.bind_textdomain_codeset ("gtk40", "UTF-8");
            Intl.bindtextdomain ("libadwaita", env_locale_dir);
            Intl.bind_textdomain_codeset ("libadwaita", "UTF-8");
        }
    }

    public static string get_user_language () {
        capture_orig_locale_env ();
        string saved = Services.Settings.get_default ().settings.get_string ("app-language");
        return resolve_app_language (saved, orig_language, orig_lc_all, orig_lc_messages, orig_lang);
    }

    public string get_badge_name () {
        string returned = "";
        int badge_count = Services.Settings.get_default ().settings.get_enum ("badge-count");
        
        switch (badge_count) {
            case 0:
                returned = _("None");
                break;
            case 1:
                returned = _("Inbox");
                break;
            case 2:
                returned = _("Today");
                break;
            case 3:
                returned = _("Today + Inbox");
                break;
        }

        return returned;
    }

    public string get_accent_color () {
        if (Services.Settings.get_default ().settings.get_boolean ("use-system-accent")) {
            if (Adw.StyleManager.get_default ().get_system_supports_accent_colors ()) {
                var rgba = Adw.StyleManager.get_default ().get_accent_color_rgba ();
                return "#%02x%02x%02x".printf (
                    (uint) (rgba.red * 255),
                    (uint) (rgba.green * 255),
                    (uint) (rgba.blue * 255)
                );
            }
        }
        return Constants.DEFAULT_ACCENT_COLOR;
    }

    public void update_theme () {
        Appearance appearance_mode = Appearance.parse (Services.Settings.get_default ().settings.get_enum ("appearance"));
        bool dark_mode = Services.Settings.get_default ().settings.get_boolean ("dark-mode");
        bool system_appearance = Services.Settings.get_default ().settings.get_boolean ("system-appearance");
        var color_scheme_settings = ColorSchemeSettings.Settings.get_default ();

        if (system_appearance) {
            dark_mode = color_scheme_settings.prefers_color_scheme == ColorSchemeSettings.Settings.ColorScheme.DARK;
        }

        string accent_color = get_accent_color ();

        string window_bg_color = "";
        string popover_bg_color = "";
        string sidebar_bg_color = "";
        string item_border_color = "";
        string upcoming_bg_color = "";
        string upcoming_fg_color = "";
        string selected_color = "";
        string card_bg_color = "";

        if (dark_mode) {
            if (appearance_mode == Appearance.DARK_BLUE) {
                window_bg_color = "#0C0D12";
                popover_bg_color = "#16171D";
                sidebar_bg_color = "#14151a";
                item_border_color = "#2d2f35";
                upcoming_bg_color = "#2a2d34";
                upcoming_fg_color = "#e6e9ef";
                selected_color = "#2a303a";
                card_bg_color = "#1E2026";
                Adw.StyleManager.get_default ().color_scheme = Adw.ColorScheme.FORCE_DARK;
            } else {
                window_bg_color = "#181818";
                popover_bg_color = "#202020";
                sidebar_bg_color = "#1f1f1f";
                item_border_color = "#3a3a3a";
                upcoming_bg_color = "#2d2d2d";
                upcoming_fg_color = "#f0f0f0";
                selected_color = "#2e3a46";
                card_bg_color = "#222222";
                Adw.StyleManager.get_default ().color_scheme = Adw.ColorScheme.FORCE_DARK;
            }
        } else {
            window_bg_color = "#f9f9f9";
            popover_bg_color = "#ffffff";
            sidebar_bg_color = "#f3f4f6";
            item_border_color = "#dcdfe3";
            upcoming_bg_color = "#f0f1f3";
            upcoming_fg_color = "#2d2e32";
            selected_color = "#dbeafe";
            card_bg_color = "#ffffff";
            Adw.StyleManager.get_default ().color_scheme = Adw.ColorScheme.FORCE_LIGHT;
        }

        string toast_css = "";
        if (dark_mode) {
            toast_css = """
                toast,
                toastoverlay toast {
                    background-color: @popover_bg_color;
                    color: @upcoming_fg_color;
                    box-shadow: 0 3px 10px rgba(0, 0, 0, 0.55), inset 0 0 0 1px @item_border_color;
                }
                toast button,
                toastoverlay toast button {
                    color: @upcoming_fg_color;
                }
                toast button:hover,
                toastoverlay toast button:hover {
                    background-color: alpha(#ffffff, 0.10);
                }
            """;
        }

        string css = """
            @define-color window_bg_color %s;
            @define-color popover_bg_color %s;
            @define-color sidebar_bg_color %s;
            @define-color item_border_color %s;
            @define-color upcoming_bg_color %s;
            @define-color upcoming_fg_color %s;
            @define-color selected_color %s;
            @define-color card_bg_color %s;
            @define-color accent_color %s;
            @define-color accent_bg_color %s;
            %s
        """.printf (
            window_bg_color,
            popover_bg_color,
            sidebar_bg_color,
            item_border_color,
            upcoming_bg_color,
            upcoming_fg_color,
            selected_color,
            card_bg_color,
            accent_color,
            accent_color,
            toast_css
        );

        var display = Gdk.Display.get_default ();
        if (display != null) {
            if (theme_provider == null) {
                theme_provider = new Gtk.CssProvider ();
                Gtk.StyleContext.add_provider_for_display (
                    display, theme_provider,
                    Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
                );
            }
            theme_provider.load_from_string (css);
        }

        Services.EventBus.get_default ().theme_changed ();
    }

    private Gtk.CssProvider? theme_provider = null;
    private Gtk.CssProvider? font_scale_provider = null;

    public void update_font_scale () {
        double font_scale = Services.Settings.get_default ().get_double ("font-scale");
        int scale_pct = (int) (font_scale * 100.0 + 0.5);
        if (scale_pct < 50) {
            scale_pct = 50;
        } else if (scale_pct > 200) {
            scale_pct = 200;
        }

        string css = """
            window,
            popover,
            popover.background {
                font-size: %d.%02drem;
            }
        """.printf (scale_pct / 100, scale_pct % 100);

        var display = Gdk.Display.get_default ();
        if (display == null) {
            return;
        }

        if (font_scale_provider == null) {
            font_scale_provider = new Gtk.CssProvider ();
            Gtk.StyleContext.add_provider_for_display (
                display, font_scale_provider,
                Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
            );
        }

        font_scale_provider.load_from_string (css);
    }

    /**
    * Replaces all line breaks with a space and
    * replaces multiple spaces with a single one.
    */
    
    private GLib.Regex line_break_to_space_regex = null;
    public string line_break_to_space (string str) {
        if (line_break_to_space_regex == null) {
            try {
                line_break_to_space_regex = new GLib.Regex ("(^\\s+|\\s+$|\n|\\s\\s+)");
            } catch (GLib.RegexError e) {
                critical (e.message);
            }
        }

        try {
            return line_break_to_space_regex.replace (str, str.length, 0, " ");
        } catch (GLib.RegexError e) {
            warning (e.message);
        }

        return str;
    }

    private Gtk.MediaFile? _audio_media = null;
    private string? _audio_cache_path = null;
    private bool _audio_cache_checked = false;

    public void play_audio () {
        if (is_flatpak ()) {
            if (_audio_media != null) {
                _audio_media.pause ();
                _audio_media = null;
            }
            var media = Gtk.MediaFile.for_resource ("/io/github/skyarse/Planlet/success.ogg");
            media.loop = false;
            media.notify["ended"].connect (() => {
                if (_audio_media == media) {
                    _audio_media = null;
                }
            });
            _audio_media = media;
            media.play ();
            return;
        }

        string? player = Environment.find_program_in_path ("pw-play");
        if (player == null) {
            player = Environment.find_program_in_path ("paplay");
        }
        if (player == null) {
            return;
        }

        if (!_audio_cache_checked) {
            _audio_cache_checked = true;
            try {
                var bytes = GLib.resources_lookup_data ("/io/github/skyarse/Planlet/success.ogg", GLib.ResourceLookupFlags.NONE);
                var cache_dir = Environment.get_user_cache_dir ();
                DirUtils.create_with_parents (cache_dir, 0755);
                var path = Path.build_filename (cache_dir, "planlet-success.ogg");
                FileUtils.set_data (path, bytes.get_data ());
                _audio_cache_path = path;
            } catch (Error e) {
                warning ("Failed to prepare completion sound: %s", e.message);
                return;
            }
        }

        if (_audio_cache_path == null) {
            return;
        }

        try {
            var launcher = new GLib.SubprocessLauncher (
                GLib.SubprocessFlags.STDOUT_SILENCE | GLib.SubprocessFlags.STDERR_SILENCE
            );
            // Restore host library/config env so AppImage's bundled runtime libs do not break host pw-play/paplay.
            string? host_ld = Environment.get_variable ("PLANLET_HOST_LD_LIBRARY_PATH");
            if (host_ld != null) {
                if (host_ld == "") {
                    launcher.unsetenv ("LD_LIBRARY_PATH");
                } else {
                    launcher.setenv ("LD_LIBRARY_PATH", host_ld, true);
                }
            } else if (Environment.get_variable ("APPIMAGE") != null) {
                launcher.unsetenv ("LD_LIBRARY_PATH");
            }
            string? host_cfg = Environment.get_variable ("PLANLET_HOST_XDG_CONFIG_HOME");
            if (host_cfg != null) {
                if (host_cfg == "") {
                    launcher.unsetenv ("XDG_CONFIG_HOME");
                } else {
                    launcher.setenv ("XDG_CONFIG_HOME", host_cfg, true);
                }
            }
            launcher.spawnv ({ player, _audio_cache_path });
        } catch (Error e) {
            debug ("Could not play audio via %s: %s", player, e.message);
        }
    }    

    public bool is_input_valid (Gtk.Entry entry) {
        return entry.get_text_length () > 0;
    }

    public bool is_text_valid (string text) {
        return text.length > 0;
    }

    public string get_short_name (string name, int size = Constants.SHORT_NAME_SIZE) {
        string returned = name;
        
        int char_count = name.char_count ();
        if (char_count > size) {
            returned = name.substring (0, name.index_of_nth_char (size)) + "…";
        }

        return returned;
    }

    public void clear_database (string title, string message, Gtk.Window window) {
        var dialog = new Adw.AlertDialog (title, message);

        dialog.body_use_markup = true;
        dialog.add_response ("cancel", _("Cancel"));
        dialog.add_response ("delete", _("Delete All"));
        dialog.set_response_appearance ("delete", Adw.ResponseAppearance.DESTRUCTIVE);
        dialog.present (window);

        dialog.response.connect ((response) => {
            if (response == "delete") {
                Services.Database.get_default ().clear_database ();
                Services.Settings.get_default ().reset_settings ();
                show_alert_destroy (window);
            }
        });
    }

    public void show_alert_destroy (Gtk.Window window) {
        var dialog = new Adw.AlertDialog (null, _("Process completed, you need to start Planlet again."));

        dialog.add_response ("ok", _("Ok"));
        dialog.present (window);

        dialog.response.connect ((response) => {
            window.destroy ();
        });
    }



    public int get_default_priority () {
        int default_priority = Services.Settings.get_default ().settings.get_enum ("default-priority");
        int returned = 1;

        if (default_priority == 0) {
            returned = 4;
        } else if (default_priority == 1) {
            returned = 3;
        } else if (default_priority == 2) {
            returned = 2;
        } else if (default_priority == 3) {
            returned = 1;
        }

        return returned;
    }

    public int to_caldav_priority (int priority) {
        int returned = 1;

        if (priority == 4) {
            returned = 1;
        } else if (priority == 3) {
            returned = 5;
        } else if (priority == 2) {
            returned = 9;
        } else {
            returned = 0;
        }

        return returned;
    }

    /*
    *   Theme Utils
    */

    public bool is_dark_theme () {
        return Services.Settings.get_default ().settings.get_boolean ("dark-mode");
    }

    public bool is_flatpak () {
        var is_flatpak = Environment.get_variable ("FLATPAK_ID");
        if (is_flatpak != null) {
            return true;
        }
    
        return false;
    }
    
    public List<Gtk.ListBoxRow> get_children (Gtk.ListBox list) {
        List<Gtk.ListBoxRow> response = new List<Gtk.ListBoxRow> ();

        Gtk.ListBoxRow item_row = null;
        var row_index = 0;

        do {
            item_row = list.get_row_at_index (row_index);

            if (item_row != null) {
                response.append (item_row);
            }

            row_index++;
        } while (item_row != null);

        return response;
    }

    public List<Gtk.FlowBoxChild> get_flowbox_children (Gtk.FlowBox list) {
        List<Gtk.FlowBoxChild> response = new List<Gtk.FlowBoxChild> ();

        Gtk.FlowBoxChild item_row = null;
        var row_index = 0;

        do {
            item_row = list.get_child_at_index (row_index);

            if (item_row != null) {
                response.append (item_row);
            }

            row_index++;
        } while (item_row != null);

        return response;
    }

    public Adw.Toast create_toast (string title, uint timeout = 2, Adw.ToastPriority priority = Adw.ToastPriority.NORMAL) {
        var toast = new Adw.Toast (title);
        toast.timeout = timeout;
        toast.priority = priority;

        return toast;
    }

    public Objects.Source create_local_source () {
        Objects.Source local_source = new Objects.Source ();
        local_source.id = SourceType.LOCAL.to_string ();
        local_source.source_type = SourceType.LOCAL;
        local_source.display_name = _("On This Computer");
        Services.Store.instance ().insert_source (local_source);
        return local_source;
    }

    public Objects.Project create_inbox_project () {
        Objects.Project inbox_project = new Objects.Project ();
        inbox_project.source_id = SourceType.LOCAL.to_string ();
        inbox_project.id = Util.get_default ().generate_id (inbox_project);
        inbox_project.name = _("Inbox");
        inbox_project.inbox_project = true;
        inbox_project.color = "blue";

        Services.Store.instance ().insert_project (inbox_project);
        Services.Settings.get_default ().settings.set_string ("local-inbox-project-id", inbox_project.id);

        return inbox_project;
    }

    public Objects.Project? get_configured_dated_pages_project () {
        var settings = Services.Settings.get_default ().settings;
        string dated_id = settings.get_string ("dated-pages-project-id");
        if (dated_id == "") {
            return null;
        }

        var project = Services.Store.instance ().get_project (dated_id);
        if (project != null && !project.is_archived && !project.is_deleted) {
            return project;
        }

        return null;
    }

    public Objects.Project? get_dated_pages_project () {
        var configured = get_configured_dated_pages_project ();
        if (configured != null) {
            return configured;
        }

        string inbox_id = Services.Settings.get_default ().settings.get_string ("local-inbox-project-id");
        if (inbox_id != "") {
            var inbox = Services.Store.instance ().get_project (inbox_id);
            if (inbox != null && !inbox.is_archived && !inbox.is_deleted) {
                return inbox;
            }
        }

        return null;
    }

    public void create_default_labels () {
        var label_01 = new Objects.Label ();
        label_01.id = Util.get_default ().generate_id (label_01);
        label_01.source_id = SourceType.LOCAL.to_string ();
        label_01.name = _("💼️Work");
        label_01.color = "taupe";

        var label_02 = new Objects.Label ();
        label_02.id = Util.get_default ().generate_id (label_02);
        label_02.source_id = SourceType.LOCAL.to_string ();
        label_02.name = _("🎒️School");
        label_02.color = "berry_red";

        var label_03 = new Objects.Label ();
        label_03.id = Util.get_default ().generate_id (label_03);
        label_03.source_id = SourceType.LOCAL.to_string ();
        label_03.name = _("👉️Delegated");
        label_03.color = "yellow";

        var label_04 = new Objects.Label ();
        label_04.id = Util.get_default ().generate_id (label_04);
        label_04.source_id = SourceType.LOCAL.to_string ();
        label_04.name = _("🏡️Home");
        label_04.color = "lime_green";

        var label_05 = new Objects.Label ();
        label_05.id = Util.get_default ().generate_id (label_05);
        label_05.source_id = SourceType.LOCAL.to_string ();
        label_05.name = _("🏃‍♀️️Follow Up");
        label_05.color = "grey";

        Services.Store.instance ().insert_label (label_01);
        Services.Store.instance ().insert_label (label_02);
        Services.Store.instance ().insert_label (label_03);
        Services.Store.instance ().insert_label (label_04);
        Services.Store.instance ().insert_label (label_05);
    }

    public string markup_accel_tooltip (string description, string accel) {
        return "%s\n%s".printf (description, """<span weight="600" size="smaller" alpha="75%">%s</span>""".printf (accel));
    }

    public string markup_accels_tooltip (string description, string[] accels) {
        string result = "%s\n".printf (description);

        for (int index = 0; index < accels.length; index++) {
            string accel = """<span weight="600" size="smaller" alpha="75%">%s</span>""".printf (accels[index]);

            if (index < accels.length - 1) {
                result += accel + ", ";
            } else {
                result += accel;
            }
        }

        return result;
    }

    public static string generate_extra_data (string ical_url, string etag, string data) {
        var builder = new Json.Builder ();
        builder.begin_object ();

        builder.set_member_name ("ical_url");
        builder.add_string_value (ical_url);

        builder.set_member_name ("etag");
        builder.add_string_value (etag);
        
        builder.set_member_name ("calendar-data");
        builder.add_string_value (data);

        builder.end_object ();

        Json.Generator generator = new Json.Generator ();
        Json.Node root = builder.get_root ();
        generator.set_root (root);
        return generator.to_data (null);
    }

    public async void move_backend_type_item (Objects.Item item, Objects.Project target_project, string parent_id = "", bool notify = true) {
        var new_item = item.duplicate ();
        new_item.project_id = target_project.id;
        new_item.parent_id = parent_id;

        item.loading = true;
        item.sensitive = false;

        if (target_project.source_type == SourceType.LOCAL) {
            new_item.id = Util.get_default ().generate_id (new_item);
            yield add_final_duplicate_item (new_item, item, notify);
        } else if (target_project.source_type == SourceType.CALDAV) {
            new_item.id = Util.get_default ().generate_id (new_item);

            var caldav_client = Services.CalDAV.Core.get_default ().get_client (new_item.project.source);
            HttpResponse response = yield caldav_client.add_item (new_item);
            item.loading = false;

            if (response.status) {
                yield add_final_duplicate_item (new_item, item, notify);
            }
        }
    }

    public async void add_final_duplicate_item (Objects.Item new_item, Objects.Item item, bool notify = true) {
        if (new_item.has_parent) {
            new_item.parent.add_item_if_not_exists (new_item);
        } else {
            new_item.project.add_item_if_not_exists (new_item);
        }

        foreach (Objects.Reminder reminder in item.reminders) {
            var _reminder = reminder.duplicate ();
            _reminder.id = Util.get_default ().generate_id (_reminder);
            _reminder.item_id = new_item.id;
            new_item.add_reminder_if_not_exists (_reminder);
        }

        foreach (Objects.Attachment attachment in item.attachments) {
            var _attachment = attachment.duplicate ();
            _attachment.id = Util.get_default ().generate_id ();
            _attachment.item_id = new_item.id;
            new_item.add_attachment_if_not_exists (_attachment);
        }

        foreach (Objects.Item subitem in item.items) {
            yield move_backend_type_item (subitem, new_item.project, new_item.id, false);
        }

        if (notify) {
            Services.EventBus.get_default ().send_toast (
                create_toast (_("Moved to %s").printf (new_item.project.name))
            );
        }

        item.delete_item ();
    }

    public static Gee.ArrayList<Objects.Item> assign_duplicate_child_order (
        Objects.Item source_item,
        Objects.Item new_item,
        Gee.ArrayList<Objects.Item> siblings,
        SortOrderType sort_order = SortOrderType.ASC
    ) {
        var modified = new Gee.ArrayList<Objects.Item> ();
        var active = new Gee.ArrayList<Objects.Item> ();

        foreach (var sib in siblings) {
            if (!sib.checked && !sib.is_deleted && sib != new_item && (new_item.id == "" || sib.id != new_item.id)) {
                active.add (sib);
            }
        }

        active.sort ((a, b) => {
            if (a.child_order != b.child_order) {
                return a.child_order < b.child_order ? -1 : 1;
            }
            return strcmp (a.id ?? "", b.id ?? "");
        });

        int idx = -1;
        for (int i = 0; i < active.size; i++) {
            if (active[i] == source_item || (source_item.id != "" && active[i].id == source_item.id)) {
                idx = i;
                break;
            }
        }

        if (idx == -1) {
            int64 fallback = (int64) source_item.child_order + (sort_order == SortOrderType.DESC ? -1000 : 1000);
            new_item.child_order = (int) fallback.clamp (int.MIN + 1000, int.MAX - 1000);
            return modified;
        }

        if (sort_order == SortOrderType.DESC) {
            if (idx == 0) {
                int64 val = (int64) source_item.child_order - 1000;
                new_item.child_order = val >= int.MIN ? (int) val : int.MIN;
                return modified;
            }

            var prev_item = active[idx - 1];
            int64 mid = ((int64) prev_item.child_order + (int64) source_item.child_order) / 2;
            if (mid > prev_item.child_order && mid < source_item.child_order) {
                new_item.child_order = (int) mid;
                return modified;
            }

            int spacing = 1000;
            for (int i = 0; i < active.size; i++) {
                int target = (i < idx ? (i + 1) : (i + 2)) * spacing;
                if (active[i].child_order != target) {
                    active[i].child_order = target;
                    modified.add (active[i]);
                }
            }
            new_item.child_order = (idx + 1) * spacing;
            return modified;
        }

        if (idx == active.size - 1) {
            int64 val = (int64) source_item.child_order + 1000;
            new_item.child_order = val <= int.MAX ? (int) val : int.MAX;
            return modified;
        }

        var next_item = active[idx + 1];
        int64 mid = ((int64) source_item.child_order + (int64) next_item.child_order) / 2;
        if (mid > source_item.child_order && mid < next_item.child_order) {
            new_item.child_order = (int) mid;
            return modified;
        }

        int spacing = 1000;
        for (int i = 0; i < active.size; i++) {
            int target = (i <= idx ? (i + 1) : (i + 2)) * spacing;
            if (active[i].child_order != target) {
                active[i].child_order = target;
                modified.add (active[i]);
            }
        }
        new_item.child_order = (idx + 2) * spacing;
        return modified;
    }

    public async void duplicate_item (Objects.Item item, string project_id, string section_id = "", string parent_id = "", bool notify = true) {
        var new_item = item.duplicate ();
        new_item.project_id = project_id;
        new_item.section_id = section_id;
        new_item.parent_id = parent_id;

        bool same_container = (
            project_id == item.project_id &&
            section_id == item.section_id &&
            parent_id == item.parent_id
        );
        Gee.ArrayList<Objects.Item>? reordered_siblings = null;
        if (same_container) {
            Gee.ArrayList<Objects.Item>? siblings = null;
            if (parent_id != "" && item.parent != null) {
                siblings = item.parent.items;
            } else if (section_id != "" && item.section != null) {
                siblings = item.section.items;
            } else if (item.project != null) {
                siblings = item.project.items;
            }

            if (siblings != null) {
                SortOrderType sort_order = (item.project != null) ? item.project.sort_order : SortOrderType.ASC;
                reordered_siblings = assign_duplicate_child_order (item, new_item, siblings, sort_order);
            }
        }

        item.loading = true;
        item.sensitive = false;

        if (new_item.project.source_type == SourceType.LOCAL) {
            new_item.id = Util.get_default ().generate_id (new_item);

            item.loading = false;
            item.sensitive = true;

            if (reordered_siblings != null) {
                foreach (var sib in reordered_siblings) {
                    sib.update_async ();
                }
            }

            yield insert_duplicate_item (new_item, item, notify);
        } else if (new_item.project.source_type == SourceType.CALDAV) {
            new_item.id = Util.get_default ().generate_id (new_item);
            var caldav_client = Services.CalDAV.Core.get_default ().get_client (new_item.project.source);
            HttpResponse response = yield caldav_client.add_item (new_item);
            
            item.loading = false;
            item.sensitive = true;

            if (response.status) {
                if (reordered_siblings != null) {
                    foreach (var sib in reordered_siblings) {
                        sib.update_async ();
                    }
                }
                yield insert_duplicate_item (new_item, item, notify);
            }
        }
    }

    private async void insert_duplicate_item (Objects.Item new_item, Objects.Item item, bool notify = true) {
        if (new_item.has_parent) {
			new_item.parent.add_item_if_not_exists (new_item);
		} else {
            if (new_item.section_id != "") {
                new_item.section.add_item_if_not_exists (new_item);
            } else {
                new_item.project.add_item_if_not_exists (new_item);
            }
        }

        Services.EventBus.get_default ().update_section_sort_func (new_item.project_id, new_item.section_id, false);

        foreach (Objects.Reminder reminder in item.reminders) {
            var _reminder = reminder.duplicate ();
            _reminder.id = Util.get_default ().generate_id (_reminder);
            _reminder.item_id = new_item.id;
            new_item.add_reminder_if_not_exists (_reminder);
        }

        foreach (Objects.Attachment attachment in item.attachments) {
            var _attachment = attachment.duplicate ();
            _attachment.id = Util.get_default ().generate_id ();
            _attachment.item_id = new_item.id;
            new_item.add_attachment_if_not_exists (_attachment);
        }

        foreach (Objects.Item subitem in item.items) {
            yield duplicate_item (subitem, new_item.project_id, new_item.section_id, new_item.id, false);
        }

        if (notify) {
            Services.EventBus.get_default ().send_toast (
                Util.get_default ().create_toast (_("Task duplicated"))
            );
        }
    }

    public async void duplicate_section (Objects.Section section, string project_id, bool notify = true) {
        var new_section = section.duplicate ();
        new_section.project_id = project_id;

        section.loading = true;
        section.sensitive = false;

        if (new_section.project.source_type == SourceType.LOCAL) {
            new_section.id = Util.get_default ().generate_id (new_section);
            yield insert_duplicate_section (new_section, section, notify);
        }
    }

    private async void insert_duplicate_section (Objects.Section new_section, Objects.Section section, bool notify = true) {
        new_section.project.add_section_if_not_exists (new_section);

        foreach (Objects.Item item in section.items) {
            yield duplicate_item (item, new_section.project_id, new_section.id, item.parent_id, false);
        }

        section.loading = false;
        section.sensitive = true;

        if (notify) {
            Services.EventBus.get_default ().send_toast (
                Util.get_default ().create_toast (_("Section duplicated"))
            );
        }
    }

    public async void duplicate_project (Objects.Project project, string parent_id = "") {
        var new_project = project.duplicate ();
        new_project.parent_id = parent_id;

        project.loading = true;

        if (project.source_type == SourceType.LOCAL) {
            new_project.id = Util.get_default ().generate_id (new_project);
            Services.Store.instance ().insert_project (new_project);

            foreach (Objects.Item item in project.items) {
                yield duplicate_item (item, new_project.id, item.section_id, item.parent_id, false);
            }

            foreach (Objects.Section section in project.sections) {
                yield duplicate_section (section, new_project.id, false);
            }

            project.loading = false;

            Services.EventBus.get_default ().send_toast (
                Util.get_default ().create_toast (_("Project duplicated"))
            );
        } else if (project.source_type == SourceType.CALDAV) {
            new_project.id = Util.get_default ().generate_id (new_project);
            
            var caldav_client = Services.CalDAV.Core.get_default ().get_client (new_project.source);
            HttpResponse response = yield caldav_client.create_project (new_project);

            if (response.status) {
                Services.Store.instance ().insert_project (new_project);
            
                foreach (Objects.Item item in project.items) {
                    yield duplicate_item (item, new_project.id, "", item.parent_id, false);
                }
    
                project.loading = false;
    
                Services.EventBus.get_default ().send_toast (
                    Util.get_default ().create_toast (_("Project duplicated"))
                );
            }
        }
    }

    public static int get_reminders_mm_offset () {
        int value = Services.Settings.get_default ().settings.get_enum ("automatic-reminders");
        int return_value = 0;

        switch (value) {
            case 0:
                return_value = 0;
                break;
            case 1:
                return_value = 10;
                break;
            case 2:
                return_value = 30;
                break;
            case 3:
                return_value = 45;
                break;
            case 4:
                return_value = 60;
                break;
            case 5:
                return_value = 120;
                break;
            case 6:
                return_value = 180;
                break;
        }

        return return_value;
    }

    public static string get_reminders_mm_offset_text (int value) {
        string return_value = "";

        switch (value) {
            case 0:
                return_value = _("At due time");
                break;
            case 10:
                return_value = _("10 minutes before");
                break;
            case 30:
                return_value = _("30 minutes before");
                break;
            case 45:
                return_value = _("45 minutes before");
                break;
            case 60:
                return_value = _("1 hour before");
                break;
            case 120:
                return_value = _("2 hours before");
                break;
            case 180:
                return_value = _("3 hours before");
                break;
        }

        return return_value;
    }

    // https://wiki.gnome.org/Projects/Vala/AsyncSamples#Async_sleep_example
    public static async void nap (uint interval, int priority = GLib.Priority.DEFAULT) {
        GLib.Timeout.add (interval, () => {
            nap.callback ();
            return false;
        }, priority);

        yield;
    }

    public int natural_compare (string a, string b) {
        Regex regex;

        try {
            regex = new Regex ("(\\d+)|(\\D+)");

            MatchInfo ma = null;
            MatchInfo mb = null;

            if (!regex.match_full (a, a.length, 0, 0, out ma) || !regex.match_full (b, b.length, 0, 0, out mb)) {
                return a.collate (b);
            }

            while (ma.matches () && mb.matches ()) {
                string part_a = ma.fetch (0);
                string part_b = mb.fetch (0);

                if (Regex.match_simple ("^\\d+$", part_a, 0, 0) && Regex.match_simple ("^\\d+$", part_b, 0, 0)) {
                    int na = int.parse (part_a);
                    int nb = int.parse (part_b);
                    if (na != nb)
                        return na - nb;
                } else {
                    int result = part_a.collate (part_b);
                    if (result != 0)
                        return result;
                }

                if (!ma.next () || !mb.next ())
                    break;
            }

            return a.collate (b);
        } catch (RegexError e) {
            return a.collate (b);
        }
    }

    /**
     * Compares two items for a view that groups tasks by project: by project name, then by
     * project id so two projects sharing a name never interleave, and finally by priority
     * (highest first, ties broken by date added) inside a group.
     *
     * sort_order flips the grouping only. Priority stays highest first in both directions,
     * because the toggle controls the grouping, not the ranking inside it.
     */
    public int set_item_project_sort_func (Objects.Item item1, Objects.Item item2, SortOrderType sort_order) {
        // A project may be missing for an orphaned task, so fall back to empty values
        // rather than dereferencing null while sorting.
        Objects.Project ? project1 = item1.project;
        Objects.Project ? project2 = item2.project;

        int result = (project1 == null ? "" : project1.name).collate (
            project2 == null ? "" : project2.name
        );

        if (result == 0) {
            // Opaque identifiers: compare bytes, not locale collation.
            result = strcmp (
                project1 == null ? "" : project1.id,
                project2 == null ? "" : project2.id
            );
        }

        if (result != 0) {
            return sort_order == SortOrderType.ASC ? result : -result;
        }

        return set_item_sort_func (item1, item2, SortedByType.PRIORITY, SortOrderType.ASC);
    }

    public int set_item_sort_func (Objects.Item item1, Objects.Item item2, SortedByType sorted_by, SortOrderType sort_order) {
        int result = 0;
        
        if (sorted_by == SortedByType.MANUAL) {
            result = item1.child_order - item2.child_order;
        } else if (sorted_by == SortedByType.NAME) {
            string content1 = item1.content ?? "";
            string content2 = item2.content ?? "";
            result = natural_compare (content1.strip (), content2.strip ());
        } else if (sorted_by == SortedByType.DUE_DATE) {
            if (item1.has_due && item2.has_due) {
                var date1 = item1.due.datetime;
                var date2 = item2.due.datetime;

                result = date1.compare (date2);
                if (result == 0) {
                    result = item2.priority - item1.priority;
                }
                if (result == 0) {
                    result = item1.child_order - item2.child_order;
                }
            } else if (!item1.has_due && item2.has_due) {
                result = 1;
            } else if (item1.has_due && !item2.has_due) {
                result = -1;
            }
        } else if (sorted_by == SortedByType.ADDED_DATE) {
            result = item1.added_datetime.compare (item2.added_datetime);
        } else if (sorted_by == SortedByType.UPDATED_DATE) {
            var date1 = item1.updated_at != "" ? item1.updated_datetime : item1.added_datetime;
            var date2 = item2.updated_at != "" ? item2.updated_datetime : item2.added_datetime;
            result = date1.compare (date2);
        } else if (sorted_by == SortedByType.PRIORITY) {
            result = item2.priority - item1.priority;
            if (result == 0) {
                result = item1.added_datetime.compare (item2.added_datetime);
            }
        }

        return sort_order == SortOrderType.ASC ? result : -result;
    }

    public static bool is_date_match_committed_by_space (string text, int end_index) {
        if (end_index < 0 || end_index >= text.length) {
            return false;
        }
        char next = text[end_index];
        return next == ' ' || next == '\t';
    }

    public static GLib.DateTime resolve_detected_due_date (
        GLib.DateTime? existing_due,
        GLib.DateTime detected_date,
        bool is_time_only,
        GLib.DateTime? reference_now = null
    ) {
        if (!is_time_only || existing_due == null) {
            return detected_date;
        }

        var now = reference_now ?? new GLib.DateTime.now_local ();
        var combined = new GLib.DateTime.local (
            existing_due.get_year (),
            existing_due.get_month (),
            existing_due.get_day_of_month (),
            detected_date.get_hour (),
            detected_date.get_minute (),
            0
        );
        if (combined == null) {
            return detected_date;
        }

        if (combined.compare (now) <= 0) {
            return detected_date;
        }

        return combined;
    }

    public static void apply_chrono_recurrence (Objects.DueDate duedate, Chrono.RecurrenceRule? rule) {
        if (rule == null) {
            return;
        }

        duedate.is_recurring = true;
        duedate.recurrency_interval = rule.interval > 0 ? rule.interval : 1;
        duedate.recurrency_last_day_of_month = rule.last_day;

        switch (rule.recurrence_type) {
            case Chrono.RecurrenceType.DAILY:
                duedate.recurrency_type = RecurrencyType.EVERY_DAY;
                break;
            case Chrono.RecurrenceType.WEEKLY:
                duedate.recurrency_type = RecurrencyType.EVERY_WEEK;
                break;
            case Chrono.RecurrenceType.MONTHLY:
                duedate.recurrency_type = RecurrencyType.EVERY_MONTH;
                break;
            case Chrono.RecurrenceType.YEARLY:
                duedate.recurrency_type = RecurrencyType.EVERY_YEAR;
                break;
        }

        if (rule.days_of_week != null && rule.days_of_week.size > 0) {
            var parts = new Gee.ArrayList<string> ();
            foreach (var day in rule.days_of_week) {
                int iso_day = (day == 0) ? 7 : day;
                parts.add (iso_day.to_string ());
            }
            duedate.recurrency_weeks = string.joinv (",", parts.to_array ());
        }
    }

    public static Objects.DueDate merge_detected_duedate (
        Objects.DueDate? existing_duedate,
        Chrono.ParseResult result,
        GLib.DateTime? reference_now = null
    ) {
        var now = reference_now ?? new GLib.DateTime.now_local ();
        GLib.DateTime? existing_due = (existing_duedate != null && existing_duedate.date != "")
            ? existing_duedate.datetime
            : null;
        bool existing_has_time = existing_due != null && (existing_due.get_hour () != 0 || existing_due.get_minute () != 0);

        if (result.is_time_only) {
            var resolved = resolve_detected_due_date (existing_due, result.date, true, now);
            if (existing_duedate != null && existing_duedate.is_recurring) {
                var duedate = existing_duedate.duplicate ();
                duedate.date = Utils.Datetime.get_todoist_datetime_format (resolved);
                return duedate;
            }
            var duedate = new Objects.DueDate ();
            duedate.date = Utils.Datetime.get_todoist_datetime_format (resolved);
            return duedate;
        }

        if (result.recurrence != null) {
            var duedate = new Objects.DueDate ();
            GLib.DateTime final_date = result.date;

            if (result.is_recurrence_without_date && existing_due != null) {
                int hour = result.has_explicit_time
                    ? result.date.get_hour ()
                    : (existing_has_time ? existing_due.get_hour () : 0);
                int minute = result.has_explicit_time
                    ? result.date.get_minute ()
                    : (existing_has_time ? existing_due.get_minute () : 0);

                var combined = new GLib.DateTime.local (
                    existing_due.get_year (),
                    existing_due.get_month (),
                    existing_due.get_day_of_month (),
                    hour,
                    minute,
                    0
                );
                if (combined != null) {
                    if (result.has_explicit_time && combined.compare (now) <= 0) {
                        final_date = result.date;
                    } else {
                        final_date = combined;
                    }
                }
            }

            duedate.date = Utils.Datetime.get_todoist_datetime_format (final_date);
            apply_chrono_recurrence (duedate, result.recurrence);
            return duedate;
        }

        if (result.is_start_date_update && existing_duedate != null && existing_duedate.is_recurring) {
            var duedate = existing_duedate.duplicate ();
            int hour = result.has_explicit_time
                ? result.date.get_hour ()
                : (existing_has_time ? existing_due.get_hour () : 0);
            int minute = result.has_explicit_time
                ? result.date.get_minute ()
                : (existing_has_time ? existing_due.get_minute () : 0);

            var updated = new GLib.DateTime.local (
                result.date.get_year (),
                result.date.get_month (),
                result.date.get_day_of_month (),
                hour,
                minute,
                0
            );
            var final_date = updated ?? result.date;
            duedate.date = Utils.Datetime.get_todoist_datetime_format (final_date);

            // If a single-weekday weekly rule is moved to a different weekday, clear the stale weekday pin.
            if (duedate.recurrency_type == RecurrencyType.EVERY_WEEK &&
                duedate.recurrency_weeks != null && duedate.recurrency_weeks != "") {
                string[] days = duedate.recurrency_weeks.split (",");
                if (days.length == 1 && days[0].strip () != final_date.get_day_of_week ().to_string ()) {
                    duedate.recurrency_weeks = "";
                }
            }

            return duedate;
        }

        var duedate = new Objects.DueDate ();
        duedate.date = Utils.Datetime.get_todoist_datetime_format (result.date);
        return duedate;
    }

    public static string strip_detected_date_text (string text, int start_index, int end_index) {
        if (start_index < 0 || end_index <= start_index || end_index > text.length) {
            return text;
        }

        string before = text.substring (0, start_index);
        string after = text.substring (end_index);

        int after_idx = 0;
        while (after_idx < after.length && (after[after_idx] == ' ' || after[after_idx] == '\t')) {
            after_idx++;
        }
        string after_clean = after.substring (after_idx);

        string combined;
        if (after_clean.length == 0) {
            combined = before.chomp ();
        } else if (before.length == 0) {
            combined = after_clean;
        } else if (before.has_suffix (" ") || before.has_suffix ("\t")) {
            combined = before + after_clean;
        } else {
            combined = before + " " + after_clean;
        }

        if (combined.length == 0) {
            return "";
        }

        unichar first_char;
        int char_idx = 0;
        if (combined.get_next_char (ref char_idx, out first_char)) {
            var sb = new StringBuilder ();
            sb.append_unichar (first_char.toupper ());
            sb.append (combined.substring (char_idx));
            return sb.str;
        }

        return combined;
    }

#if HAVE_MALLOC_TRIM
    [CCode (cname = "malloc_trim", cheader_filename = "malloc.h")]
    private extern static int glibc_malloc_trim (size_t pad);
#endif

    public static void trim_memory () {
#if HAVE_MALLOC_TRIM
        glibc_malloc_trim (0);
#endif
    }
}
