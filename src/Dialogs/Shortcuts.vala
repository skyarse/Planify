/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Native Adw.Dialog keyboard shortcuts overlay with search and backdrop dismissal.
 */

public class Dialogs.Shortcuts : Adw.Dialog {
    private class ShortcutEntry : GLib.Object {
        public string accelerator;
        public string title;
        public Gtk.Widget row;

        public ShortcutEntry (string accelerator, string title, Gtk.Widget row) {
            this.accelerator = accelerator;
            this.title = title;
            this.row = row;
        }
    }

    private class GroupSection : GLib.Object {
        public Gtk.Widget container;
        public Gee.ArrayList<ShortcutEntry> entries = new Gee.ArrayList<ShortcutEntry> ();

        public GroupSection (Gtk.Widget container) {
            this.container = container;
        }
    }

    private Gee.ArrayList<GroupSection> sections = new Gee.ArrayList<GroupSection> ();
    private Gtk.Stack content_stack;
    private Gtk.SearchBar search_bar;
    private Gtk.SearchEntry search_entry;
    private Gtk.ToggleButton search_button;
    private Utils.SignalMap signal_map = new Utils.SignalMap ();

    public Shortcuts () {
        Object (
            title: _("Keyboard Shortcuts"),
            content_width: 780,
            content_height: 520
        );
    }

    ~Shortcuts () {
        debug ("Destroying - Dialogs.Shortcuts\n");
    }

    private static string tr (string msgid) {
        return GLib.dpgettext2 (Build.GETTEXT_PACKAGE, "shortcut window", msgid);
    }

    construct {
        search_button = new Gtk.ToggleButton () {
            icon_name = "system-search-symbolic",
            tooltip_text = _("Search"),
            valign = CENTER
        };
        search_button.add_css_class ("flat");

        var headerbar = new Adw.HeaderBar () {
            show_title = true
        };
        headerbar.pack_start (search_button);

        search_entry = new Gtk.SearchEntry () {
            placeholder_text = _("Search"),
            hexpand = true,
            max_width_chars = 36
        };

        search_bar = new Gtk.SearchBar () {
            child = search_entry,
            show_close_button = false
        };
        search_bar.connect_entry (search_entry);
        search_bar.key_capture_widget = this;

        search_button.bind_property (
            "active",
            search_bar,
            "search-mode-enabled",
            GLib.BindingFlags.BIDIRECTIONAL | GLib.BindingFlags.SYNC_CREATE
        );

        var left_col = new Gtk.Box (Gtk.Orientation.VERTICAL, 20) {
            hexpand = true,
            valign = START
        };
        var right_col = new Gtk.Box (Gtk.Orientation.VERTICAL, 20) {
            hexpand = true,
            valign = START
        };

        var left_keys = new Gtk.SizeGroup (Gtk.SizeGroupMode.HORIZONTAL);
        var right_keys = new Gtk.SizeGroup (Gtk.SizeGroupMode.HORIZONTAL);

        var g_anywhere = add_group (left_col, tr ("Used Anywhere"));
        add_shortcut (g_anywhere, left_keys, "a", tr ("Create a New Task"));
        add_shortcut (g_anywhere, left_keys, "<ctrl>v", tr ("Paste Plain Text to Create New Task"));
        add_shortcut (g_anywhere, left_keys, "p", tr ("Create a New Project"));
        add_shortcut (g_anywhere, left_keys, "s", tr ("Create a New Section in a Project"));

        var g_search = add_group (left_col, tr ("Search"));
        add_shortcut (g_search, left_keys, "<ctrl>f", tr ("Open Quick Find"));

        var g_windows = add_group (left_col, tr ("Control Windows"));
        add_shortcut (g_windows, left_keys, "<ctrl>q", tr ("Quit"));
        add_shortcut (g_windows, left_keys, "<ctrl>comma", tr ("Open Preferences"));
        add_shortcut (g_windows, left_keys, "m", tr ("Toggle Sidebar"));
        add_shortcut (g_windows, left_keys, "F1", tr ("Open Keyboard Shortcuts"));

        var g_navigate = add_group (right_col, tr ("Navigate"));
        add_shortcut (g_navigate, right_keys, "<ctrl>h", tr ("Open Homepage"));
        add_shortcut (g_navigate, right_keys, "<ctrl>i", tr ("Open Inbox"));
        add_shortcut (g_navigate, right_keys, "<ctrl>t", tr ("Open Today"));
        add_shortcut (g_navigate, right_keys, "<ctrl>u", tr ("Open Scheduled"));
        add_shortcut (g_navigate, right_keys, "<ctrl>l", tr ("Open Labels"));
        add_shortcut (g_navigate, right_keys, "<ctrl>p", tr ("Open Pinboard"));
        add_shortcut (g_navigate, right_keys, "<ctrl>1...<ctrl>9", tr ("Open the Nth Project"));
        add_shortcut (g_navigate, right_keys, "<ctrl>Page_Down", tr ("Open Next Project"));
        add_shortcut (g_navigate, right_keys, "<ctrl>Page_Up", tr ("Open Previous Project"));

        var columns_box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 36) {
            homogeneous = true,
            margin_top = 18,
            margin_bottom = 24,
            margin_start = 24,
            margin_end = 24
        };
        columns_box.append (left_col);
        columns_box.append (right_col);

        var scrolled = new Gtk.ScrolledWindow () {
            hscrollbar_policy = NEVER,
            vscrollbar_policy = AUTOMATIC,
            vexpand = true,
            hexpand = true,
            child = columns_box
        };

        var empty_page = new Adw.StatusPage () {
            icon_name = "system-search-symbolic",
            title = _("No results found")
        };

        content_stack = new Gtk.Stack () {
            vexpand = true,
            hexpand = true
        };
        content_stack.add_named (scrolled, "list");
        content_stack.add_named (empty_page, "empty");
        content_stack.visible_child_name = "list";

        var body_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 0);
        body_box.append (search_bar);
        body_box.append (content_stack);

        var toolbar_view = new Adw.ToolbarView () {
            content = body_box
        };
        toolbar_view.add_top_bar (headerbar);

        child = toolbar_view;

        signal_map[search_entry.search_changed.connect (() => {
            apply_filter (search_entry.text);
        })] = search_entry;

        closed.connect (() => {
            signal_map.disconnect_all ();
        });
    }

    private GroupSection add_group (Gtk.Box column, string title) {
        var heading = new Gtk.Label (title) {
            halign = START,
            css_classes = { "heading" }
        };

        var group_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 8);
        group_box.append (heading);
        column.append (group_box);

        var section = new GroupSection (group_box);
        sections.add (section);
        return section;
    }

    private void add_shortcut (GroupSection section, Gtk.SizeGroup key_size_group, string accelerator, string title) {
        var key_label = new Gtk.ShortcutLabel (accelerator) { // vala-lint=deprecated
            halign = START,
            valign = CENTER
        };
        key_size_group.add_widget (key_label);

        var title_label = new Gtk.Label (title) {
            halign = START,
            valign = CENTER,
            wrap = true,
            xalign = 0,
            hexpand = true
        };

        var row = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 16) {
            margin_top = 2,
            margin_bottom = 2
        };
        row.append (key_label);
        row.append (title_label);

        ((Gtk.Box) section.container).append (row);
        section.entries.add (new ShortcutEntry (accelerator, title, row));
    }

    private void apply_filter (string raw_query) {
        string query = raw_query.strip ().down ();
        bool any_visible = false;

        foreach (var section in sections) {
            bool group_visible = false;
            foreach (var entry in section.entries) {
                bool match = query == "" ||
                    entry.title.down ().contains (query) ||
                    entry.accelerator.down ().contains (query);
                entry.row.visible = match;
                if (match) {
                    group_visible = true;
                    any_visible = true;
                }
            }
            section.container.visible = group_visible;
        }

        content_stack.visible_child_name = any_visible ? "list" : "empty";
    }
}
