/*
 * Copyright © 2025 Alain M. (https://github.com/alainm23/planify)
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

public class Dialogs.Preferences.Pages.InboxPage : Dialogs.Preferences.Pages.BasePage {
    public string settings_key { get; construct; default = "local-inbox-project-id"; }
    public string description_text { get; construct; default = ""; }
    public bool allow_inbox_fallback { get; construct; default = false; }

    private Gtk.Box group_box;

    public InboxPage (Adw.PreferencesDialog preferences_dialog) {
        Object (
            preferences_dialog: preferences_dialog,
            title: _("Inbox Project"),
            settings_key: "local-inbox-project-id",
            description_text: _("New tasks are saved to this project by default."),
            allow_inbox_fallback: false
        );
    }

    public InboxPage.for_dated_pages (Adw.PreferencesDialog preferences_dialog) {
        Object (
            preferences_dialog: preferences_dialog,
            title: _("Dated Pages"),
            settings_key: "dated-pages-project-id",
            description_text: _("Tasks created in Today, Tomorrow, and Scheduled are saved to this project by default."),
            allow_inbox_fallback: true
        );
    }

    ~InboxPage () {
        debug ("Destroying Dialogs.Preferences.Pages.InboxPage\n");
    }

    construct {
        var description_label = new Gtk.Label (description_text) {
            wrap = true,
            xalign = 0,
            margin_bottom = 6,
            margin_start = 3,
            margin_end = 3
        };

        group_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 12);
        group_box.append (description_label);

        var content_box = new Gtk.Box (VERTICAL, 0) {
            margin_start = 12,
            margin_end = 12,
            margin_bottom = 24
        };
        content_box.append (group_box);

        var scrolled_window = new Gtk.ScrolledWindow () {
            hscrollbar_policy = Gtk.PolicyType.NEVER,
            hexpand = true,
            vexpand = true,
            child = content_box
        };

        var toolbar_view = new Adw.ToolbarView () {
            content = scrolled_window
        };
        toolbar_view.add_top_bar (new Adw.HeaderBar ());

        child = toolbar_view;
        add_projects ();

        destroy.connect (() => {
            clean_up ();
        });
    }

    public override void clean_up () {
        foreach (var entry in signal_map.entries) {
            if (entry.value != null && GLib.SignalHandler.is_connected (entry.value, entry.key)) {
                entry.value.disconnect (entry.key);
            }
        }
        signal_map.clear ();
    }

    private void add_projects () {
        var fake_radio = new Gtk.CheckButton ();
        string selected_id = Services.Settings.get_default ().settings.get_string (settings_key);

        if (allow_inbox_fallback) {
            var configured = Util.get_default ().get_configured_dated_pages_project ();
            bool fallback_active = configured == null;

            var fallback_radio = new Gtk.CheckButton () {
                active = fallback_active,
                group = fake_radio
            };

            var fallback_row = new Adw.ActionRow () {
                title = _("Same as Inbox"),
                activatable = true
            };
            fallback_row.add_prefix (new Gtk.Image.from_icon_name ("mailbox-symbolic"));
            fallback_row.add_suffix (fallback_radio);
            fallback_row.activatable_widget = fallback_radio;

            signal_map[fallback_radio.toggled.connect (() => {
                if (fallback_radio.active) {
                    Services.Settings.get_default ().settings.set_string (settings_key, "");
                }
            })] = fallback_radio;

            var fallback_group = new Adw.PreferencesGroup ();
            fallback_group.add (fallback_row);
            group_box.append (fallback_group);
        }

        foreach (Objects.Source source in Services.Store.instance ().sources) {
            var source_group = new Layouts.HeaderItem (source.display_name) {
                card = true,
                reveal = source.is_visible
            };

            foreach (Objects.Project project in Services.Store.instance ().get_projects_by_source (source.id)) {
                if (project.is_archived) {
                    continue;
                }

                bool is_active = allow_inbox_fallback
                    ? (selected_id != "" && project.id == selected_id)
                    : project.is_inbox_project;

                var row = new ProjectRow (project) {
                    active = is_active,
                    group = fake_radio
                };

                signal_map[row.toggled.connect (() => {
                    if (row.active) {
                        Services.Settings.get_default ().settings.set_string (settings_key, project.id);
                    }
                })] = row;

                source_group.add_child (row);
            }

            group_box.append (source_group);
        }
    }


    public class ProjectRow : Gtk.ListBoxRow {
        public Objects.Project project { get; construct; }

        public Gtk.CheckButton radio_button; 

        public Gtk.CheckButton group {
            set {
                radio_button.group = value;
            }
        }

        public bool active {
            set {
                radio_button.active = value;
            }

            get {
                return radio_button.active;
            }
        }

        public signal void toggled ();

        public ProjectRow (Objects.Project project) {
            Object (
                project: project
            );
        }

        ~ProjectRow () {
            debug ("Destroying - ProjectRow\n");
        }

        construct {
            add_css_class ("sidebar-row");
            add_css_class ("transition");
            add_css_class ("no-padding");
            
            radio_button = new Gtk.CheckButton ();

            var action_row = new Adw.ActionRow () {
                title = project.name,
                activatable = true
            };

            action_row.add_prefix (new Widgets.IconColorProject (20) {
                project = project
            });

            action_row.add_suffix (radio_button);

            child = action_row;

            var select_gesture = new Gtk.GestureClick ();
            action_row.add_controller (select_gesture);
            select_gesture.released.connect (() => {
                if (!radio_button.active) {
                    radio_button.active = true;
                    toggled ();
                }
            });

            radio_button.toggled.connect (() => {
                if (radio_button.active) {
                    toggled ();
                }
            });
        }
    }
}
