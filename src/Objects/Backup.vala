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

public class Objects.Backup : Object {
    public string version { get; set; default = ""; }
    public string date { get; set; default = new GLib.DateTime.now_local ().to_string (); }
    public bool is_archive { get; set; default = false; }
    public int bundled_attachments_count { get; set; default = 0; }

    public string local_inbox_project_id { get; set; default = ""; }
    public string dated_pages_project_id { get; set; default = ""; }

    public Gee.ArrayList<Objects.Project> projects { get; set; default = new Gee.ArrayList<Objects.Project> (); }
    public Gee.ArrayList<Objects.Section> sections { get; set; default = new Gee.ArrayList<Objects.Section> (); }
    public Gee.ArrayList<Objects.Item> items { get; set; default = new Gee.ArrayList<Objects.Item> (); }
    public Gee.ArrayList<Objects.Label> labels { get; set; default = new Gee.ArrayList<Objects.Label> (); }
    public Gee.ArrayList<Objects.Source> sources { get; set; default = new Gee.ArrayList<Objects.Source> (); }
    public Gee.ArrayList<Objects.Reminder> reminders { get; set; default = new Gee.ArrayList<Objects.Reminder> (); }
    public Gee.ArrayList<Objects.Attachment> attachments { get; set; default = new Gee.ArrayList<Objects.Attachment> (); }

    public string path { get; set; default = ""; }
    public string error { get; set; default = ""; }

    private bool _loaded = false;

    GLib.DateTime _datetime;
    public GLib.DateTime datetime {
        get {
            _datetime = new GLib.DateTime.from_iso8601 (date, new GLib.TimeZone.local ());
            if (_datetime == null) {
                _datetime = new GLib.DateTime.now_local ();
            }
            return _datetime;
        }
    }

    private string _title;
    public string title {
        get {
            _title = datetime.format ("%c");
            return _title;
        }
    }

    public signal void deleted ();

    public Backup.metadata_from_file (File file) {
        load_from_file_internal (file, false);
    }

    public Backup.from_file (File file) {
        load_from_file_internal (file, true);
    }

    private Json.Object? parse_root_object (string file_path) throws Error {
        var parser = new Json.Parser ();
        is_archive = file_path.down ().has_suffix (".zip") || Utils.ZipArchive.is_zip_file (file_path);

        if (is_archive) {
            var reader = new Utils.ZipArchive.Reader.from_file (file_path);
            string json_text = reader.read_entry_text ("backup.json");
            parser.load_from_data (json_text);
        } else {
            parser.load_from_file (file_path);
        }

        var root = parser.get_root ();
        if (root == null || root.get_node_type () != Json.NodeType.OBJECT) {
            return null;
        }
        return root.get_object ();
    }

    private void load_from_file_internal (File file, bool load_collections) {
        try {
            string? file_path = file.get_path ();
            if (file_path == null) {
                error = "Backup file has no local path";
                return;
            }
            path = file_path;

            var node = parse_root_object (file_path);
            if (node == null) {
                error = "Invalid backup JSON root";
                return;
            }

            if (node.has_member ("version") && !node.get_null_member ("version")) {
                version = node.get_string_member ("version");
            }
            if (node.has_member ("date") && !node.get_null_member ("date")) {
                date = node.get_string_member ("date");
            }

            if (load_collections) {
                parse_collections (node);
                _loaded = true;
            }
        } catch (Error e) {
            error = e.message;
        }
    }

    public bool load_full () {
        if (_loaded) {
            return valid ();
        }
        if (path == null || path == "") {
            return false;
        }

        try {
            var node = parse_root_object (path);
            if (node == null) {
                error = "Invalid backup JSON root";
                return false;
            }
            if (node.has_member ("version") && !node.get_null_member ("version")) {
                version = node.get_string_member ("version");
            }
            if (node.has_member ("date") && !node.get_null_member ("date")) {
                date = node.get_string_member ("date");
            }
            parse_collections (node);
            _loaded = true;
            return valid ();
        } catch (Error e) {
            error = e.message;
            return false;
        }
    }

    public void unload () {
        foreach (var project in projects) {
            project.disconnect_store_signals ();
        }
        foreach (var section in sections) {
            section.disconnect_store_signals ();
        }
        foreach (var label in labels) {
            label.disconnect_store_signals ();
        }

        sources.clear ();
        labels.clear ();
        projects.clear ();
        sections.clear ();
        items.clear ();
        reminders.clear ();
        attachments.clear ();
        bundled_attachments_count = 0;
        _loaded = false;
    }

    private void parse_collections (Json.Object node) {
        unload ();

        // Settings
        if (node.has_member ("settings") && !node.get_null_member ("settings")) {
            var settings = node.get_object_member ("settings");
            if (settings.has_member ("local-inbox-project-id") && !settings.get_null_member ("local-inbox-project-id")) {
                local_inbox_project_id = settings.get_string_member ("local-inbox-project-id");
            }
            if (settings.has_member ("dated-pages-project-id") && !settings.get_null_member ("dated-pages-project-id")) {
                dated_pages_project_id = settings.get_string_member ("dated-pages-project-id");
            }
        }

        // Sources (skip unsupported legacy Todoist sources from old Planify backups)
        var skipped_source_ids = new Gee.HashSet<string> ();
        if (node.has_member ("sources") && !node.get_null_member ("sources")) {
            unowned Json.Array _sources = node.get_array_member ("sources");
            foreach (unowned Json.Node entry in _sources.get_elements ()) {
                var _source = new Objects.Source.from_import_json (entry);
                if (_source.source_type == SourceType.TODOIST) {
                    if (_source.id != "") {
                        skipped_source_ids.add (_source.id);
                    }
                    continue;
                }
                sources.add (_source);
            }
        }

        // Labels
        if (node.has_member ("labels") && !node.get_null_member ("labels")) {
            unowned Json.Array _labels = node.get_array_member ("labels");
            foreach (unowned Json.Node entry in _labels.get_elements ()) {
                var _label = new Objects.Label.from_import_json (entry);
                _label.disconnect_store_signals ();
                if (_label.backend_type == SourceType.TODOIST || skipped_source_ids.contains (_label.source_id)) {
                    continue;
                }
                labels.add (_label);
            }
        }

        // Projects
        var skipped_project_ids = new Gee.HashSet<string> ();
        if (node.has_member ("projects") && !node.get_null_member ("projects")) {
            unowned Json.Array _projects = node.get_array_member ("projects");
            foreach (unowned Json.Node entry in _projects.get_elements ()) {
                var _project = new Objects.Project.from_import_json (entry);
                _project.disconnect_store_signals ();

                if (_project.backend_type == SourceType.TODOIST || skipped_source_ids.contains (_project.source_id)) {
                    if (_project.id != "") {
                        skipped_project_ids.add (_project.id);
                    }
                    continue;
                }

                if (version == "1.0") {
                    if (_project.source_id != SourceType.CALDAV.to_string ()) {
                        projects.add (_project);
                    }
                } else {
                    projects.add (_project);
                }
            }
        }

        // Sections
        if (node.has_member ("sections") && !node.get_null_member ("sections")) {
            unowned Json.Array _sections = node.get_array_member ("sections");
            foreach (unowned Json.Node entry in _sections.get_elements ()) {
                var _section = new Objects.Section.from_import_json (entry);
                _section.disconnect_store_signals ();
                if (skipped_project_ids.contains (_section.project_id)) {
                    continue;
                }
                sections.add (_section);
            }
        }

        // Items
        var kept_item_ids = new Gee.HashSet<string> ();
        if (node.has_member ("items") && !node.get_null_member ("items")) {
            unowned Json.Array _items = node.get_array_member ("items");
            foreach (unowned Json.Node entry in _items.get_elements ()) {
                var _item = new Objects.Item.from_import_json (entry);
                if (skipped_project_ids.contains (_item.project_id)) {
                    continue;
                }
                items.add (_item);
                if (_item.id != "") {
                    kept_item_ids.add (_item.id);
                }
            }
        }

        // Reminders (optional for backwards compatibility with older backups)
        if (node.has_member ("reminders") && !node.get_null_member ("reminders")) {
            unowned Json.Array _reminders = node.get_array_member ("reminders");
            foreach (unowned Json.Node entry in _reminders.get_elements ()) {
                var _reminder = new Objects.Reminder.from_import_json (entry);
                if (_reminder.is_deleted != 0) {
                    continue;
                }
                if (_reminder.item_id != "" && kept_item_ids.contains (_reminder.item_id)) {
                    reminders.add (_reminder);
                }
            }
        }

        // Attachments (optional for backwards compatibility with older backups)
        if (node.has_member ("attachments") && !node.get_null_member ("attachments")) {
            unowned Json.Array _attachments = node.get_array_member ("attachments");
            foreach (unowned Json.Node entry in _attachments.get_elements ()) {
                var _attachment = new Objects.Attachment.from_import_json (entry);
                if (_attachment.item_id != "" && kept_item_ids.contains (_attachment.item_id)) {
                    attachments.add (_attachment);
                    if (_attachment.archive_path != "") {
                        bundled_attachments_count++;
                    }
                }
            }
        }

        if (skipped_project_ids.contains (local_inbox_project_id)) {
            local_inbox_project_id = "";
        }
        if (skipped_project_ids.contains (dated_pages_project_id)) {
            dated_pages_project_id = "";
        }
    }

    public bool valid () {
        if (error != "") {
            return false;
        }
        return version != "";
    }
}
