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

public class Layouts.HeaderBar : Adw.Bin {
    private Adw.HeaderBar headerbar;
    private Gtk.Label title_label;
    private Gtk.Label subtitle_label;
    private Gtk.Revealer subtitle_revealer;
    private Gtk.Revealer title_box_revealer;
    private Gtk.Revealer back_button_revealer;
    private Gtk.Button back_button;
    private Gtk.Button sidebar_button;
    private Gtk.Revealer offline_revealer;
    private Gtk.MenuButton offline_button;
    private Gtk.Image offline_icon;
    private Gtk.Label offline_label;
    private Gtk.Popover offline_popover;
    private Gtk.Label offline_status_title;
    private Gtk.Box offline_list_box;
    private Gtk.ScrolledWindow offline_scroll;
    private Gtk.Button offline_retry_button;

    private string _title;
    public string title {
        set {
            _title = value;
            title_label.label = _title;
        }

        get {
            return _title;
        }
    }

    private string _subtitle;
    public string subtitle {
        set {
            _subtitle = value;
            subtitle_label.label = _subtitle;
            bool has_subtitle = _subtitle != null && _subtitle.length > 0;
            subtitle_revealer.visible = has_subtitle;
            subtitle_revealer.reveal_child = has_subtitle;
        }

        get {
            return _subtitle;
        }
    }

    public bool back_revealer {
        set {
            back_button_revealer.reveal_child = value;
        }

        get {
            return back_button_revealer.reveal_child;
        }
    }

    public signal void back_activated ();

    private Utils.SignalMap signal_map = new Utils.SignalMap ();

    ~HeaderBar () {
        debug ("Destroying - Layouts.HeaderBar\n");
    }

    construct {
        sidebar_button = new Gtk.Button () {
            valign = Gtk.Align.CENTER,
            css_classes = { "flat" },
            tooltip_markup = Util.get_default ().markup_accel_tooltip (_("Open/Close Sidebar"), "M"),
        };

        update_sidebar_icon ();

        // Back Button
        back_button = new Gtk.Button.from_icon_name ("go-previous-symbolic") {
            valign = Gtk.Align.CENTER,
            css_classes = { "flat" },
            tooltip_text = _("Back")
        };

        back_button_revealer = new Gtk.Revealer () {
            transition_type = Gtk.RevealerTransitionType.SLIDE_LEFT,
            valign = Gtk.Align.CENTER,
            child = back_button,
            reveal_child = false
        };

        // Title
        title_label = new Gtk.Label (null) {
            css_classes = { "font-bold" },
            valign = CENTER,
            ellipsize = END
        };

        subtitle_label = new Gtk.Label (null) {
            css_classes = { "caption", "dimmed" },
            valign = CENTER,
            ellipsize = END
        };

        subtitle_revealer = new Gtk.Revealer () {
            transition_type = CROSSFADE,
            valign = CENTER,
            visible = false,
            reveal_child = false,
            child = subtitle_label
        };

        var title_box = new Gtk.Box (HORIZONTAL, 6) {
            valign = CENTER,
            halign = CENTER
        };

        title_box.append (title_label);
        title_box.append (subtitle_revealer);

        title_box_revealer = new Gtk.Revealer () {
            transition_type = CROSSFADE,
            valign = CENTER,
            child = title_box
        };

        // Offline indicator pill (shown only when offline or pending CalDAV queue > 0)
        offline_icon = new Gtk.Image.from_icon_name ("network-offline-symbolic") {
            pixel_size = 14
        };
        offline_label = new Gtk.Label (_("Offline")) {
            css_classes = { "caption", "font-bold" }
        };
        var offline_pill_box = new Gtk.Box (HORIZONTAL, 6) {
            valign = CENTER
        };
        offline_pill_box.append (offline_icon);
        offline_pill_box.append (offline_label);

        offline_status_title = new Gtk.Label (_("Offline mode")) {
            halign = START,
            css_classes = { "heading" }
        };
        var offline_subtitle = new Gtk.Label (_("Changes are saved locally and will sync automatically when the server is reachable.")) {
            halign = START,
            wrap = true,
            max_width_chars = 34,
            css_classes = { "caption", "dimmed" }
        };

        offline_list_box = new Gtk.Box (VERTICAL, 4);
        offline_scroll = new Gtk.ScrolledWindow () {
            hscrollbar_policy = NEVER,
            vscrollbar_policy = AUTOMATIC,
            propagate_natural_height = true,
            max_content_height = 220,
            child = offline_list_box,
            visible = false
        };

        offline_retry_button = new Gtk.Button.with_label (_("Retry now")) {
            css_classes = { "suggested-action" },
            hexpand = true
        };

        var popover_box = new Gtk.Box (VERTICAL, 8) {
            margin_top = 8,
            margin_bottom = 8,
            margin_start = 8,
            margin_end = 8
        };
        popover_box.append (offline_status_title);
        popover_box.append (offline_subtitle);
        popover_box.append (offline_scroll);
        popover_box.append (offline_retry_button);

        offline_popover = new Gtk.Popover () {
            child = popover_box
        };

        offline_button = new Gtk.MenuButton () {
            valign = Gtk.Align.CENTER,
            child = offline_pill_box,
            popover = offline_popover,
            css_classes = { "flat", "offline-pill" },
            tooltip_text = _("Offline mode")
        };

        offline_revealer = new Gtk.Revealer () {
            transition_type = Gtk.RevealerTransitionType.CROSSFADE,
            valign = Gtk.Align.CENTER,
            child = offline_button,
            visible = false,
            reveal_child = false
        };

        headerbar = new Adw.HeaderBar () {
            hexpand = true,
            title_widget = title_box_revealer,
        };

        headerbar.pack_start (sidebar_button);
        headerbar.pack_start (back_button_revealer);
        headerbar.pack_start (offline_revealer);

        child = headerbar;

        signal_map[sidebar_button.clicked.connect (() => {
            bool slim_mode = Services.Settings.get_default ().settings.get_boolean ("slim-mode");
            Services.Settings.get_default ().settings.set_boolean ("slim-mode", !slim_mode);
        })] = sidebar_button;

        signal_map[back_button.clicked.connect (() => {
            back_activated ();
        })] = back_button;

        signal_map[Services.Settings.get_default ().settings.changed["slim-mode"].connect (() => {
            update_sidebar_icon ();
        })] = Services.Settings.get_default ().settings;

        signal_map[offline_retry_button.clicked.connect (() => {
            offline_popover.popdown ();
            Services.CalDAV.OfflineQueue.get_default ().retry_now.begin ();
        })] = offline_retry_button;

        signal_map[offline_popover.notify["visible"].connect (() => {
            if (offline_popover.visible) {
                populate_offline_popover ();
            }
        })] = offline_popover;

        signal_map[Services.CalDAV.OfflineQueue.get_default ().status_changed.connect (() => {
            update_offline_indicator ();
        })] = Services.CalDAV.OfflineQueue.get_default ();

        update_offline_indicator ();
    }

    private void update_offline_indicator () {
        var queue = Services.CalDAV.OfflineQueue.get_default ();
        bool show = queue.is_offline || queue.pending_count > 0 || queue.is_flushing;
        offline_revealer.visible = show;
        offline_revealer.reveal_child = show;

        if (!show) {
            return;
        }

        if (queue.is_flushing) {
            offline_icon.icon_name = "emblem-synchronizing-symbolic";
            offline_label.label = queue.pending_count > 0
                ? _("Syncing · %d").printf (queue.pending_count)
                : _("Syncing…");
            offline_status_title.label = _("Syncing pending changes…");
            offline_retry_button.sensitive = false;
        } else if (queue.is_offline) {
            offline_icon.icon_name = "network-offline-symbolic";
            offline_label.label = queue.pending_count > 0
                ? _("Offline · %d").printf (queue.pending_count)
                : _("Offline");
            offline_status_title.label = _("Offline mode");
            offline_retry_button.sensitive = true;
        } else {
            offline_icon.icon_name = "emblem-synchronizing-symbolic";
            offline_label.label = _("Pending · %d").printf (queue.pending_count);
            offline_status_title.label = _("Pending changes");
            offline_retry_button.sensitive = true;
        }

        if (offline_popover.visible) {
            populate_offline_popover ();
        }
    }

    private void populate_offline_popover () {
        Gtk.Widget? child_w = offline_list_box.get_first_child ();
        while (child_w != null) {
            var next = child_w.get_next_sibling ();
            offline_list_box.remove (child_w);
            child_w = next;
        }

        var entries = Services.CalDAV.OfflineQueue.get_default ().get_pending_entries ();
        offline_scroll.visible = entries.size > 0;

        foreach (var entry in entries) {
            string op_label;
            switch (entry.op) {
                case "create": op_label = _("Created"); break;
                case "complete": op_label = _("Completed"); break;
                case "delete": op_label = _("Deleted"); break;
                case "move": op_label = _("Moved"); break;
                default: op_label = _("Updated"); break;
            }

            var row_box = new Gtk.Box (HORIZONTAL, 8) {
                margin_top = 2,
                margin_bottom = 2
            };
            var text_box = new Gtk.Box (VERTICAL, 2) {
                hexpand = true
            };
            var title_lbl = new Gtk.Label ("%s: %s".printf (op_label, entry.title)) {
                halign = START,
                ellipsize = END,
                max_width_chars = 30,
                css_classes = { "caption" }
            };
            text_box.append (title_lbl);

            if (entry.stuck_error != "") {
                var err_lbl = new Gtk.Label (entry.stuck_error) {
                    halign = START,
                    ellipsize = END,
                    max_width_chars = 30,
                    css_classes = { "caption", "error" }
                };
                text_box.append (err_lbl);
            }

            row_box.append (text_box);

            if (entry.stuck_error != "") {
                string entry_uuid = entry.uuid;
                var skip_btn = new Gtk.Button.with_label (_("Skip")) {
                    valign = CENTER,
                    css_classes = { "flat", "destructive-action", "caption" }
                };
                skip_btn.clicked.connect (() => {
                    Services.CalDAV.OfflineQueue.get_default ().skip_entry (entry_uuid);
                });
                row_box.append (skip_btn);
            }

            offline_list_box.append (row_box);
        }
    }

    private void update_sidebar_icon () {
        if (Services.Settings.get_default ().settings.get_boolean ("slim-mode")) {
            sidebar_button.icon_name = "dock-right-symbolic";
        } else {
            sidebar_button.icon_name = "dock-left-symbolic";
        }
    }

    public void pack_end (Gtk.Widget widget) {
        widget.valign = Gtk.Align.CENTER;
        headerbar.pack_end (widget);
    }

    public void revealer_title_box (bool reveal) {
        title_box_revealer.reveal_child = reveal;
    }

    public void update_title_box_visibility (bool visible) {
        title_box_revealer.reveal_child = visible;
    }

    public void clean_up () {
        signal_map.disconnect_all ();
    }

    public override void dispose () {
        clean_up ();
        base.dispose ();
    }
}
