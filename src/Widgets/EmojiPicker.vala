/*
 * Copyright © 2026 Planify Contributors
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
 */

public class Widgets.EmojiPicker : Gtk.Popover {
    private class EmojiEntry : GLib.Object {
        public string emoji { get; construct; }
        public string name { get; construct; }
        public string search_text { get; construct; }
        public uint group { get; construct; }

        public EmojiEntry (string emoji, string name, string search_text, uint group) {
            Object (
                emoji: emoji,
                name: name,
                search_text: search_text,
                group: group
            );
        }
    }

    private class FilterState {
        public uint active_group = 0;
        public string[] search_tokens = {};

        public bool matches (GLib.Object obj) {
            var entry = obj as EmojiEntry;
            if (entry == null) {
                return false;
            }

            if (search_tokens.length > 0) {
                foreach (unowned string token in search_tokens) {
                    if (token.length > 0 && !entry.search_text.contains (token)) {
                        return false;
                    }
                }
                return true;
            }

            return entry.group == active_group;
        }
    }

    private struct CategoryDef {
        public uint group_id;
        public string icon_name;
        public string title_msgid;
    }

    private const CategoryDef[] CATEGORIES = {
        { 0, "emoji-people-symbolic", "Smileys & People" },
        { 1, "emoji-body-symbolic", "Body & Clothing" },
        { 3, "emoji-nature-symbolic", "Animals & Nature" },
        { 4, "emoji-food-symbolic", "Food & Drink" },
        { 5, "emoji-travel-symbolic", "Travel & Places" },
        { 6, "emoji-activities-symbolic", "Activities" },
        { 7, "emoji-objects-symbolic", "Objects" },
        { 8, "emoji-symbols-symbolic", "Symbols" },
        { 9, "emoji-flags-symbolic", "Flags" }
    };

    private static GLib.ListStore? shared_store = null;

    private FilterState filter_state;
    private Gtk.CustomFilter custom_filter;
    private Gtk.FilterListModel filter_model;
    private Gtk.NoSelection selection_model;
    private Gtk.SearchEntry search_entry;
    private Gtk.Label section_label;
    private Gtk.ScrolledWindow scrolled;
    private Gtk.GridView grid_view;
    private Gtk.Stack content_stack;

    public signal void emoji_picked (string emoji);

    public EmojiPicker () {
        Object (
            has_arrow: false
        );
    }

    construct {
        filter_state = new FilterState ();

        search_entry = new Gtk.SearchEntry () {
            hexpand = true,
            placeholder_text = GLib.dgettext ("gtk40", "Search")
        };

        section_label = new Gtk.Label (get_category_title (0)) {
            halign = Gtk.Align.START,
            margin_start = 4,
            css_classes = { "caption-heading", "dim-label" }
        };

        var state = filter_state;
        custom_filter = new Gtk.CustomFilter ((item) => {
            return state.matches (item);
        });

        filter_model = new Gtk.FilterListModel (get_shared_store (), custom_filter);
        selection_model = new Gtk.NoSelection (filter_model);

        var factory = new Gtk.SignalListItemFactory ();
        factory.setup.connect ((list_item_obj) => {
            var list_item = (Gtk.ListItem) list_item_obj;
            var label = new Gtk.Label ("") {
                width_request = 40,
                height_request = 40,
                halign = Gtk.Align.CENTER,
                valign = Gtk.Align.CENTER,
                css_classes = { "emoji-picker-cell" }
            };
            list_item.child = label;
        });
        factory.bind.connect ((list_item_obj) => {
            var list_item = (Gtk.ListItem) list_item_obj;
            var entry = list_item.item as EmojiEntry;
            var label = list_item.child as Gtk.Label;
            if (entry != null && label != null) {
                label.label = entry.emoji;
                label.tooltip_text = entry.name;
            }
        });
        factory.unbind.connect ((list_item_obj) => {
            var list_item = (Gtk.ListItem) list_item_obj;
            var label = list_item.child as Gtk.Label;
            if (label != null) {
                label.tooltip_text = null;
            }
        });

        grid_view = new Gtk.GridView (selection_model, factory) {
            min_columns = 7,
            max_columns = 7,
            single_click_activate = true,
            enable_rubberband = false,
            css_classes = { "emoji-picker-grid" }
        };

        scrolled = new Gtk.ScrolledWindow () {
            hscrollbar_policy = Gtk.PolicyType.NEVER,
            vscrollbar_policy = Gtk.PolicyType.AUTOMATIC,
            min_content_width = 324,
            min_content_height = 240,
            max_content_height = 260,
            propagate_natural_height = true,
            child = grid_view
        };

        var empty_label = new Gtk.Label (GLib.dgettext ("gtk40", "No Results Found")) {
            halign = Gtk.Align.CENTER,
            valign = Gtk.Align.CENTER,
            css_classes = { "dim-label" }
        };

        content_stack = new Gtk.Stack () {
            vexpand = true,
            hexpand = true
        };
        content_stack.add_named (scrolled, "grid");
        content_stack.add_named (empty_label, "empty");
        content_stack.visible_child_name = "grid";

        var category_bar = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 2) {
            homogeneous = true,
            margin_top = 2
        };

        Gtk.ToggleButton? first_group_btn = null;
        foreach (var cat in CATEGORIES) {
            var title = GLib.dpgettext2 ("gtk40", "emoji category", cat.title_msgid);
            var btn = new Gtk.ToggleButton () {
                icon_name = cat.icon_name,
                tooltip_text = title,
                css_classes = { "flat" }
            };
            btn.set_data<uint> ("emoji-group", cat.group_id);

            if (first_group_btn == null) {
                first_group_btn = btn;
                btn.active = true;
            } else {
                btn.group = first_group_btn;
            }

            btn.toggled.connect (on_category_toggled);
            category_bar.append (btn);
        }

        var root_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 6) {
            margin_top = 4,
            margin_bottom = 4,
            margin_start = 4,
            margin_end = 4
        };
        root_box.append (search_entry);
        root_box.append (section_label);
        root_box.append (content_stack);
        root_box.append (new Gtk.Separator (Gtk.Orientation.HORIZONTAL));
        root_box.append (category_bar);

        this.child = root_box;

        search_entry.search_changed.connect (on_search_changed);
        search_entry.activate.connect (on_search_activate);
        grid_view.activate.connect (on_grid_activate);
        this.show.connect (on_popover_show);
    }

    private void on_popover_show () {
        if (search_entry.text != "") {
            search_entry.text = "";
        }
        scrolled.vadjustment.value = 0;
        search_entry.grab_focus ();
    }

    private void on_search_changed () {
        var raw = search_entry.text.strip ().down ().replace ("ё", "е");
        if (raw.length == 0) {
            filter_state.search_tokens = {};
            section_label.label = get_category_title (filter_state.active_group);
            section_label.visible = true;
        } else {
            filter_state.search_tokens = raw.split (" ");
            section_label.visible = false;
        }

        custom_filter.changed (Gtk.FilterChange.DIFFERENT);
        scrolled.vadjustment.value = 0;
        update_empty_state ();
    }

    private void on_search_activate () {
        if (selection_model.get_n_items () > 0) {
            on_grid_activate (0);
        }
    }

    private void on_grid_activate (uint position) {
        var entry = selection_model.get_item (position) as EmojiEntry;
        if (entry != null) {
            emoji_picked (entry.emoji);
            popdown ();
        }
    }

    private void on_category_toggled (Gtk.ToggleButton btn) {
        if (!btn.active) {
            return;
        }

        uint group_id = btn.get_data<uint> ("emoji-group");
        filter_state.active_group = group_id;

        if (search_entry.text != "") {
            search_entry.text = "";
        } else {
            section_label.label = get_category_title (group_id);
            section_label.visible = true;
            custom_filter.changed (Gtk.FilterChange.DIFFERENT);
            scrolled.vadjustment.value = 0;
            update_empty_state ();
        }
    }

    private void update_empty_state () {
        content_stack.visible_child_name = selection_model.get_n_items () > 0 ? "grid" : "empty";
    }

    private static string get_category_title (uint group_id) {
        foreach (var cat in CATEGORIES) {
            if (cat.group_id == group_id) {
                return GLib.dpgettext2 ("gtk40", "emoji category", cat.title_msgid);
            }
        }
        return "";
    }

    private static GLib.ListStore get_shared_store () {
        if (shared_store != null) {
            return shared_store;
        }

        var store = new GLib.ListStore (typeof (EmojiEntry));
        GLib.Bytes? bytes = load_emoji_bytes ();
        if (bytes != null) {
            var variant = new GLib.Variant.from_bytes (new GLib.VariantType ("a(aussasasu)"), bytes, true);
            if (variant.is_normal_form ()) {
                size_t count = variant.n_children ();
                var entries = new GLib.GenericArray<EmojiEntry> ((uint) count);

                for (size_t i = 0; i < count; i++) {
                    var item = variant.get_child_value (i);
                    uint32 group = item.get_child_value (5).get_uint32 ();
                    if (group == 2) {
                        continue;
                    }

                    var cps_var = item.get_child_value (0);
                    var emoji_sb = new StringBuilder ();
                    size_t cp_count = cps_var.n_children ();
                    for (size_t j = 0; j < cp_count; j++) {
                        uint32 cp = cps_var.get_child_value (j).get_uint32 ();
                        if (cp == 0) {
                            emoji_sb.append_unichar (0xFE0F);
                        } else if (cp == 0x1F3FB) {
                            continue;
                        } else if (((unichar) cp).validate ()) {
                            emoji_sb.append_unichar ((unichar) cp);
                        }
                    }

                    if (emoji_sb.len == 0) {
                        continue;
                    }

                    string en_name = item.get_child_value (1).get_string ();
                    string loc_name = item.get_child_value (2).get_string ();
                    string display_name = loc_name.length > 0 ? loc_name : en_name;

                    var search_sb = new StringBuilder ();
                    search_sb.append (display_name);
                    if (en_name.length > 0 && en_name != display_name) {
                        search_sb.append_c (' ');
                        search_sb.append (en_name);
                    }

                    var en_kw = item.get_child_value (3);
                    for (size_t k = 0; k < en_kw.n_children (); k++) {
                        search_sb.append_c (' ');
                        search_sb.append (en_kw.get_child_value (k).get_string ());
                    }

                    var loc_kw = item.get_child_value (4);
                    for (size_t k = 0; k < loc_kw.n_children (); k++) {
                        search_sb.append_c (' ');
                        search_sb.append (loc_kw.get_child_value (k).get_string ());
                    }

                    string normalized_search = search_sb.str.down ().replace ("ё", "е");
                    entries.add (new EmojiEntry (emoji_sb.str, display_name, normalized_search, group));
                }

                if (entries.length > 0) {
                    var arr = new GLib.Object[entries.length];
                    for (uint idx = 0; idx < entries.length; idx++) {
                        arr[idx] = entries[idx];
                    }
                    store.splice (0, 0, arr);
                }
            }
        }

        shared_store = store;
        return shared_store;
    }

    private static GLib.Bytes? load_emoji_bytes () {
        var search_dirs = new Gee.ArrayList<string> ();
        string? gtk_data_prefix = Environment.get_variable ("GTK_DATA_PREFIX");
        if (gtk_data_prefix != null && gtk_data_prefix.length > 0) {
            search_dirs.add (Path.build_filename (gtk_data_prefix, "share", "gtk-4.0", "emoji"));
        }

        foreach (unowned string dir in Environment.get_system_data_dirs ()) {
            var candidate = Path.build_filename (dir, "gtk-4.0", "emoji");
            if (!search_dirs.contains (candidate)) {
                search_dirs.add (candidate);
            }
        }

        var usr_fallback = "/usr/share/gtk-4.0/emoji";
        if (!search_dirs.contains (usr_fallback)) {
            search_dirs.add (usr_fallback);
        }

        unowned string[] langs = GLib.Intl.get_language_names ();
        foreach (unowned string lang in langs) {
            if (lang == "C" || lang == "POSIX" || lang.length == 0) {
                continue;
            }
            // Strip encoding/modifier if present (e.g. ru_RU.UTF-8 -> ru_RU)
            string clean_lang = lang;
            int dot_idx = clean_lang.index_of_char ('.');
            if (dot_idx > 0) {
                clean_lang = clean_lang.substring (0, dot_idx);
            }
            int at_idx = clean_lang.index_of_char ('@');
            if (at_idx > 0) {
                clean_lang = clean_lang.substring (0, at_idx);
            }

            if (clean_lang == "en" || clean_lang.has_prefix ("en_")) {
                break;
            }

            foreach (string dir in search_dirs) {
                string gres_path = Path.build_filename (dir, clean_lang + ".gresource");
                if (FileUtils.test (gres_path, FileTest.IS_REGULAR)) {
                    try {
                        var res = GLib.Resource.load (gres_path);
                        return res.lookup_data ("/org/gtk/libgtk/emoji/" + clean_lang + ".data", GLib.ResourceLookupFlags.NONE);
                    } catch (Error e) {
                        debug ("Failed to load emoji resource %s: %s", gres_path, e.message);
                    }
                }
            }
        }

        try {
            return GLib.resources_lookup_data ("/org/gtk/libgtk/emoji/en.data", GLib.ResourceLookupFlags.NONE);
        } catch (Error e) {
            warning ("Failed to load fallback emoji data: %s", e.message);
            return null;
        }
    }
}
