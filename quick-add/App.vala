public class QuickAdd : Adw.Application {
    public MainWindow? main_window = null;
    private Gtk.CssProvider? css_provider = null;

    public static QuickAdd _instance = null;
    public static QuickAdd instance {
        get {
            if (_instance == null) {
                _instance = new QuickAdd ();
            }
            return _instance;
        }
    }

    construct {
        application_id = "io.github.skyarse.Planlet.quick-add";
        flags |= ApplicationFlags.FLAGS_NONE;

        string saved_lang = new GLib.Settings ("io.github.skyarse.Planlet").get_string ("app-language");
        if (saved_lang == "en") {
            GLib.Environment.set_variable ("LANGUAGE", "en:C", true);
        } else if (saved_lang == "ru") {
            GLib.Environment.set_variable ("LANGUAGE", "ru_RU:ru", true);
        }

        Intl.setlocale (LocaleCategory.ALL, "");
        string langpack_dir = Environment.get_variable ("PLANIFY_LOCALE_DIR") ??
            Path.build_filename (Build.INSTALL_PREFIX, "share", "locale");
        Intl.bindtextdomain (Build.GETTEXT_PACKAGE, langpack_dir);
        Intl.bind_textdomain_codeset (Build.GETTEXT_PACKAGE, "UTF-8");
        Intl.textdomain (Build.GETTEXT_PACKAGE);
    }

    protected override void activate () {
        if (main_window != null) {
            main_window.present ();
            return;
        }

        if (css_provider == null) {
            var display = Gdk.Display.get_default ();
            if (display != null) {
                css_provider = new Gtk.CssProvider ();
                css_provider.load_from_resource ("/io/github/skyarse/Planlet/index.css");
                Gtk.StyleContext.add_provider_for_display (
                    display, css_provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
                );
            }

            var quit_action = new SimpleAction ("quit", null);
            add_action (quit_action);
            set_accels_for_action ("app.quit", { "Escape" });

            quit_action.activate.connect (() => {
                if (main_window != null && main_window.can_close) {
                    main_window.hide_destroy ();
                }
            });
        }

        Util.get_default ().update_theme ();
        Util.get_default ().update_font_scale ();

        main_window = new MainWindow (this);
        main_window.present ();
    }

    public static int main (string[] args) {
        QuickAdd app = QuickAdd.instance;
        return app.run (args);
    }
}
