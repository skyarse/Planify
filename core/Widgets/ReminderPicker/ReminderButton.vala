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

public class Widgets.ReminderPicker.ReminderButton : Adw.Bin {
    public bool is_board { get; construct; }
    public bool is_creating { get; construct; }

    private Gtk.Revealer indicator_revealer;
    private Gtk.Label value_label;
    private Widgets.ReminderPicker.ReminderPicker? reminder_picker = null;
    private Gtk.MenuButton button;
    private Gee.ArrayList<Objects.Reminder> _reminders = new Gee.ArrayList<Objects.Reminder> ();

    public signal void reminder_added (Objects.Reminder reminder);
    public signal void picker_opened (bool active);

    private Utils.SignalMap signal_map = new Utils.SignalMap ();

    public ReminderButton (bool is_creating = false) {
        Object (
            is_board: false,
            is_creating: is_creating,
            valign: Gtk.Align.CENTER,
            halign: Gtk.Align.CENTER,
            tooltip_text: _("Add Reminders")
        );
    }

    public ReminderButton.for_board () {
        Object (
            is_board: true,
            is_creating: false,
            tooltip_text: _("Add Reminders")
        );
    }

    ~ReminderButton () {
        debug ("Destroying - Widgets.ReminderPicker.ReminderButton\n");
    }

    construct {
        if (is_board) {
            var title_label = new Gtk.Label (_("Reminders")) {
                halign = START,
                css_classes = { "title-4", "caption", "font-bold" }
            };

            value_label = new Gtk.Label (_("Add Reminders")) {
                xalign = 0,
                use_markup = true,
                halign = START,
                ellipsize = Pango.EllipsizeMode.END,
                css_classes = { "caption" }
            };

            var card_grid = new Gtk.Grid () {
                column_spacing = 12,
                margin_start = 12,
                margin_end = 6,
                margin_top = 6,
                margin_bottom = 6,
                vexpand = true,
                hexpand = true
            };
            card_grid.attach (new Gtk.Image.from_icon_name ("alarm-symbolic"), 0, 0, 1, 2);
            card_grid.attach (title_label, 1, 0, 1, 1);
            card_grid.attach (value_label, 1, 1, 1, 1);

            button = new Gtk.MenuButton () {
                child = card_grid,
                css_classes = { "flat", "card", "activatable", "menu-button-no-padding" },
                hexpand = true
            };

            child = button;
        } else {
            var indicator_grid = new Gtk.Grid () {
                width_request = 9,
                height_request = 9,
                margin_top = 3,
                margin_end = 3,
                css_classes = { "indicator" }
            };

            indicator_revealer = new Gtk.Revealer () {
                transition_type = Gtk.RevealerTransitionType.CROSSFADE,
                child = indicator_grid,
                halign = END,
                valign = START,
                sensitive = false,
            };

            button = new Gtk.MenuButton () {
                icon_name = "alarm-symbolic",
                css_classes = { "flat" }
            };

            var overlay = new Gtk.Overlay ();
            overlay.child = button;
            overlay.add_overlay (indicator_revealer);

            child = overlay;
        }

        button.set_create_popup_func ((btn) => {
            ensure_picker ();
        });
    }

    private void ensure_picker () {
        if (reminder_picker != null) {
            return;
        }

        reminder_picker = new Widgets.ReminderPicker.ReminderPicker (is_creating);
        reminder_picker.set_reminders (_reminders);

        signal_map[reminder_picker.reminder_added.connect ((reminder) => {
            reminder_added (reminder);

            if (is_creating) {
                reminder.id = Util.get_default ().generate_id (reminder);
                add_reminder (reminder, new Gee.ArrayList<Objects.Reminder> ());
            }
        })] = reminder_picker;

        signal_map[reminder_picker.reminder_deleted.connect (() => {
            _reminders.clear ();
            _reminders.add_all (reminder_picker.reminders ());
            if (indicator_revealer != null) {
                indicator_revealer.reveal_child = reminder_picker.has_reminders;
            }
        })] = reminder_picker;

        signal_map[reminder_picker.show.connect (() => {
            picker_opened (true);
        })] = reminder_picker;

        signal_map[reminder_picker.closed.connect (() => {
            picker_opened (false);
        })] = reminder_picker;

        button.popover = reminder_picker;
    }

    public void set_reminders (Gee.ArrayList<Objects.Reminder> reminders) {
        _reminders.clear ();
        _reminders.add_all (reminders);
        if (reminder_picker != null) {
            reminder_picker.set_reminders (reminders);
        }
        refresh_state (reminders);
    }

    public void add_reminder (Objects.Reminder reminder, Gee.ArrayList<Objects.Reminder> reminders) {
        if (!_reminders.contains (reminder)) {
            _reminders.add (reminder);
        }
        if (reminder_picker != null) {
            reminder_picker.add_reminder (reminder);
        }
        refresh_state (reminders);
    }

    public void delete_reminder (Objects.Reminder reminder, Gee.ArrayList<Objects.Reminder> reminders) {
        _reminders.remove (reminder);
        if (reminder_picker != null) {
            reminder_picker.delete_reminder (reminder);
        }
        refresh_state (reminders);
    }

    private void refresh_state (Gee.ArrayList<Objects.Reminder> reminders) {
        if (is_board) {
            if (reminders.size > 0) {
                build_value_label (reminders);
            } else {
                value_label.label = _("Add Reminders");
                value_label.tooltip_text = null;
            }
        }

        if (indicator_revealer != null) {
            indicator_revealer.reveal_child = reminder_picker != null
                ? reminder_picker.has_reminders
                : _reminders.size > 0;
        }
    }

    private void build_value_label (Gee.ArrayList<Objects.Reminder> reminders) {
        var parts = new Gee.ArrayList<string> ();
        foreach (Objects.Reminder reminder in reminders) {
            parts.add (reminder.relative_text);
        }

        value_label.label = string.joinv (", ", parts.to_array ());
        value_label.tooltip_text = value_label.label;
    }

    public Gee.ArrayList<Objects.Reminder> reminders () {
        if (reminder_picker != null) {
            return reminder_picker.reminders ();
        }
        var copy = new Gee.ArrayList<Objects.Reminder> ();
        copy.add_all (_reminders);
        return copy;
    }

    public void open_picker (bool suggestions_view = false) {
        ensure_picker ();
        reminder_picker.suggestions_view = suggestions_view;
        button.active = true;
    }

    public void clean_up () {
        if (button != null) {
            button.set_create_popup_func (null);
        }

        foreach (var entry in signal_map.entries) {
            entry.value.disconnect (entry.key);
        }

        signal_map.clear ();

        if (reminder_picker != null) {
            reminder_picker.clean_up ();
        }
    }
}
