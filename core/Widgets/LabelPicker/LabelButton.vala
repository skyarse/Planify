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

public class Widgets.LabelPicker.LabelButton : Adw.Bin {
    public bool is_board { get; construct; }

    private Gtk.MenuButton button;
    private Widgets.LabelPicker.LabelPicker? labels_picker = null;
    private Gtk.Label labels_label;
    private Gee.ArrayList<Objects.Label> _labels = new Gee.ArrayList<Objects.Label> ();

    public Gee.ArrayList<Objects.Label> labels {
        set {
            _labels.clear ();
            if (value != null) {
                _labels.add_all (value);
            }
            if (labels_picker != null) {
                labels_picker.labels = value;
            }
        }
    }

    Objects.Source? _source = null;
    public Objects.Source source {
        set {
            _source = value;
            if (labels_picker != null) {
                labels_picker.source = _source;
            }
        }

        get {
            return _source;
        }
    }

    public signal void labels_changed (Gee.HashMap<string, Objects.Label> labels);
    public signal void picker_opened (bool active);

    private Utils.SignalMap signal_map = new Utils.SignalMap ();

    public LabelButton () {
        Object (
            is_board: false,
            valign: Gtk.Align.CENTER,
            halign: Gtk.Align.CENTER,
            tooltip_text: _("Add Labels")
        );
    }

    public LabelButton.for_board () {
        Object (
            is_board: true,
            tooltip_text: _("Add Labels")
        );
    }

    ~LabelButton () {
        debug ("Destroying - Widgets.LabelPicker.LabelButton\n");
    }

    construct {
        if (is_board) {
            var title_label = new Gtk.Label (_("Labels")) {
                halign = START,
                css_classes = { "title-4", "caption", "font-bold" }
            };

            labels_label = new Gtk.Label (_("Select Labels")) {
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
            card_grid.attach (new Gtk.Image.from_icon_name ("tag-outline-symbolic"), 0, 0, 1, 2);
            card_grid.attach (title_label, 1, 0, 1, 1);
            card_grid.attach (labels_label, 1, 1, 1, 1);

            button = new Gtk.MenuButton () {
                child = card_grid,
                css_classes = { "flat", "card", "activatable", "menu-button-no-padding" },
                hexpand = true
            };

            child = button;
        } else {
            button = new Gtk.MenuButton () {
                icon_name = "tag-outline-symbolic",
                css_classes = { "flat" }
            };

            child = button;
        }

        button.set_create_popup_func ((btn) => {
            ensure_picker ();
        });
    }

    private void ensure_picker () {
        if (labels_picker != null) {
            return;
        }

        labels_picker = new Widgets.LabelPicker.LabelPicker ();
        if (_source != null) {
            labels_picker.source = _source;
        }
        labels_picker.labels = _labels;

        signal_map[labels_picker.closed.connect (() => {
            labels_changed (labels_picker.picked);
            picker_opened (false);
        })] = labels_picker;

        signal_map[labels_picker.show.connect (() => {
            picker_opened (true);
        })] = labels_picker;

        button.popover = labels_picker;
    }

    public void reset () {
        _labels.clear ();
        if (labels_picker != null) {
            labels_picker.reset ();
        }
    }

    public void update_tooltip_from_item (Objects.Item item) {
        labels_label.label = _("Select Labels");
        labels_label.tooltip_text = null;

        if (item.labels.size > 0) {
            labels_label.label = "";
            for (int index = 0; index < item.labels.size; index++) {
                if (index < item.labels.size - 1) {
                    labels_label.label += item.labels[index].name + ", ";
                } else {
                    labels_label.label += item.labels[index].name;
                }
            }

            labels_label.tooltip_text = labels_label.label;
        }
    }

    public void open_picker () {
        ensure_picker ();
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

        if (labels_picker != null) {
            labels_picker.clean_up ();
        }
    }
}
