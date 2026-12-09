/*
 * Copyright © 2026 Alain M. (https://github.com/alainm23/planify)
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

public class Services.BackupExporter : Object {

    private static BackupExporter? _instance;
    public static BackupExporter get_default () {
        if (_instance == null) {
            _instance = new BackupExporter ();
        }
        return _instance;
    }

    private string safe (string? val) {
        return val ?? "";
    }

    private string sanitize_source_data (string? raw_json) {
        if (raw_json == null || raw_json.length == 0) {
            return "";
        }

        try {
            var parser = new Json.Parser ();
            parser.load_from_data (raw_json, (ssize_t) raw_json.length);
            var root = parser.get_root ();
            if (root == null || root.get_node_type () != Json.NodeType.OBJECT) {
                return "";
            }

            var obj = root.get_object ();
            if (obj.has_member ("access_token")) {
                obj.set_string_member ("access_token", "");
            }
            if (obj.has_member ("password")) {
                obj.set_string_member ("password", "");
            }

            var gen = new Json.Generator ();
            gen.set_root (root);
            return gen.to_data (null);
        } catch (Error e) {
            return "";
        }
    }

    public string export_to_json (Gee.HashMap<string, string>? attachment_archive_paths = null) {
        var builder = new Json.Builder ();

        builder.begin_object ();

        builder.set_member_name ("version");
        builder.add_string_value (Constants.BACKUP_VERSION);

        builder.set_member_name ("date");
        builder.add_string_value (new GLib.DateTime.now_local ().to_string ());

        builder.set_member_name ("settings");
        builder.begin_object ();
        builder.set_member_name ("local-inbox-project-id");
        builder.add_string_value (Services.Settings.get_default ().settings.get_string ("local-inbox-project-id"));
        builder.set_member_name ("dated-pages-project-id");
        builder.add_string_value (Services.Settings.get_default ().settings.get_string ("dated-pages-project-id"));
        builder.end_object ();

        // Sources
        builder.set_member_name ("sources");
        builder.begin_array ();
        foreach (Objects.Source source in Services.Database.get_default ().get_sources_collection ()) {
            builder.begin_object ();
            builder.set_member_name ("id"); builder.add_string_value (safe (source.id));
            builder.set_member_name ("display_name"); builder.add_string_value (safe (source.display_name));
            builder.set_member_name ("source_type"); builder.add_string_value (source.source_type.to_string ());
            builder.set_member_name ("added_at"); builder.add_string_value (safe (source.added_at));
            builder.set_member_name ("updated_at"); builder.add_string_value (safe (source.updated_at));
            builder.set_member_name ("is_visible"); builder.add_boolean_value (source.is_visible);
            builder.set_member_name ("child_order"); builder.add_int_value (source.child_order);
            builder.set_member_name ("sync_server"); builder.add_boolean_value (source.sync_server);
            builder.set_member_name ("last_sync"); builder.add_string_value (safe (source.last_sync));
            if (source.data != null) {
                builder.set_member_name ("data"); builder.add_string_value (sanitize_source_data (source.data.to_json ()));
            }
            builder.end_object ();
        }
        builder.end_array ();

        // Labels
        builder.set_member_name ("labels");
        builder.begin_array ();
        foreach (Objects.Label label in Services.Database.get_default ().get_labels_collection ()) {
            label.disconnect_store_signals ();
            builder.begin_object ();
            builder.set_member_name ("id"); builder.add_string_value (safe (label.id));
            builder.set_member_name ("name"); builder.add_string_value (safe (label.name));
            builder.set_member_name ("color"); builder.add_string_value (safe (label.color));
            builder.set_member_name ("backend_type"); builder.add_string_value (label.backend_type.to_string ());
            builder.set_member_name ("is_deleted"); builder.add_boolean_value (label.is_deleted);
            builder.set_member_name ("is_favorite"); builder.add_boolean_value (label.is_favorite);
            builder.set_member_name ("source_id"); builder.add_string_value (safe (label.source_id));
            builder.end_object ();
        }
        builder.end_array ();

        // Projects
        builder.set_member_name ("projects");
        builder.begin_array ();
        foreach (Objects.Project project in Services.Database.get_default ().get_projects_collection ()) {
            project.disconnect_store_signals ();
            builder.begin_object ();
            builder.set_member_name ("id"); builder.add_string_value (safe (project.id));
            builder.set_member_name ("name"); builder.add_string_value (safe (project.name));
            builder.set_member_name ("color"); builder.add_string_value (safe (project.color));
            builder.set_member_name ("backend_type"); builder.add_string_value (project.backend_type.to_string ());
            builder.set_member_name ("inbox_project"); builder.add_boolean_value (project.inbox_project);
            builder.set_member_name ("team_inbox"); builder.add_boolean_value (project.team_inbox);
            builder.set_member_name ("child_order"); builder.add_int_value (project.child_order);
            builder.set_member_name ("is_deleted"); builder.add_boolean_value (project.is_deleted);
            builder.set_member_name ("is_archived"); builder.add_boolean_value (project.is_archived);
            builder.set_member_name ("is_favorite"); builder.add_boolean_value (project.is_favorite);
            builder.set_member_name ("shared"); builder.add_boolean_value (project.shared);
            builder.set_member_name ("view_style"); builder.add_string_value (project.view_style.to_string ());
            builder.set_member_name ("sort_order"); builder.add_int_value (project.sort_order);
            builder.set_member_name ("parent_id"); builder.add_string_value (safe (project.parent_id));
            builder.set_member_name ("collapsed"); builder.add_boolean_value (project.collapsed);
            builder.set_member_name ("icon_style"); builder.add_string_value (project.icon_style.to_string ());
            builder.set_member_name ("emoji"); builder.add_string_value (safe (project.emoji));
            builder.set_member_name ("show_completed"); builder.add_boolean_value (project.show_completed);
            builder.set_member_name ("description"); builder.add_string_value (safe (project.description));
            builder.set_member_name ("due_date"); builder.add_string_value (safe (project.due_date));
            builder.set_member_name ("sync_id"); builder.add_string_value (safe (project.sync_id));
            builder.set_member_name ("source_id"); builder.add_string_value (safe (project.source_id));
            builder.set_member_name ("calendar_url"); builder.add_string_value (safe (project.calendar_url));
            builder.set_member_name ("markdown_setting"); builder.add_string_value (project.markdown_setting.to_string ());
            builder.set_member_name ("extra_data"); builder.add_string_value (safe (project.extra_data));
            builder.end_object ();
        }
        builder.end_array ();

        // Sections
        builder.set_member_name ("sections");
        builder.begin_array ();
        foreach (Objects.Section section in Services.Database.get_default ().get_sections_collection ()) {
            section.disconnect_store_signals ();
            builder.begin_object ();
            builder.set_member_name ("id"); builder.add_string_value (safe (section.id));
            builder.set_member_name ("name"); builder.add_string_value (safe (section.name));
            builder.set_member_name ("archived_at"); builder.add_string_value (safe (section.archived_at));
            builder.set_member_name ("added_at"); builder.add_string_value (safe (section.added_at));
            builder.set_member_name ("project_id"); builder.add_string_value (safe (section.project_id));
            builder.set_member_name ("section_order"); builder.add_int_value (section.section_order);
            builder.set_member_name ("collapsed"); builder.add_boolean_value (section.collapsed);
            builder.set_member_name ("is_deleted"); builder.add_boolean_value (section.is_deleted);
            builder.set_member_name ("is_archived"); builder.add_boolean_value (section.is_archived);
            builder.set_member_name ("extra_data"); builder.add_string_value (safe (section.extra_data));
            builder.end_object ();
        }
        builder.end_array ();

        // Items
        builder.set_member_name ("items");
        builder.begin_array ();
        foreach (Objects.Item item in Services.Database.get_default ().get_items_collection ()) {
            builder.begin_object ();
            builder.set_member_name ("id"); builder.add_string_value (safe (item.id));
            builder.set_member_name ("content"); builder.add_string_value (safe (item.content));
            builder.set_member_name ("description"); builder.add_string_value (safe (item.description));
            builder.set_member_name ("due"); builder.add_string_value (safe (item.due.to_string ()));
            builder.set_member_name ("added_at"); builder.add_string_value (safe (item.added_at));
            builder.set_member_name ("completed_at"); builder.add_string_value (safe (item.completed_at));
            builder.set_member_name ("updated_at"); builder.add_string_value (safe (item.updated_at));
            builder.set_member_name ("section_id"); builder.add_string_value (safe (item.section_id));
            builder.set_member_name ("project_id"); builder.add_string_value (safe (item.project_id));
            builder.set_member_name ("parent_id"); builder.add_string_value (safe (item.parent_id));
            builder.set_member_name ("priority"); builder.add_int_value (item.priority);
            builder.set_member_name ("child_order"); builder.add_int_value (item.child_order);
            builder.set_member_name ("checked"); builder.add_boolean_value (item.checked);
            builder.set_member_name ("is_deleted"); builder.add_boolean_value (item.is_deleted);
            builder.set_member_name ("day_order"); builder.add_int_value (item.day_order);
            builder.set_member_name ("collapsed"); builder.add_boolean_value (item.collapsed);
            builder.set_member_name ("pinned"); builder.add_boolean_value (item.pinned);
            builder.set_member_name ("labels");
            builder.begin_array ();
            foreach (Objects.Label label in item.labels) {
                builder.add_string_value (safe (label.name));
            }
            builder.end_array ();
            builder.set_member_name ("extra_data"); builder.add_string_value (safe (item.extra_data));
            builder.set_member_name ("deadline_date"); builder.add_string_value (safe (item.deadline_date));
            builder.set_member_name ("item_type"); builder.add_string_value (item.item_type.to_string ());
            builder.end_object ();
        }
        builder.end_array ();

        // Reminders
        builder.set_member_name ("reminders");
        builder.begin_array ();
        foreach (Objects.Reminder reminder in Services.Database.get_default ().get_reminders_collection ()) {
            if (reminder.is_deleted != 0) {
                continue;
            }
            builder.begin_object ();
            builder.set_member_name ("id"); builder.add_string_value (safe (reminder.id));
            builder.set_member_name ("notify_uid"); builder.add_int_value (reminder.notify_uid);
            builder.set_member_name ("item_id"); builder.add_string_value (safe (reminder.item_id));
            builder.set_member_name ("service"); builder.add_string_value (safe (reminder.service));
            builder.set_member_name ("type"); builder.add_string_value (reminder.reminder_type.to_string ());
            builder.set_member_name ("due"); builder.add_string_value (safe (reminder.due.to_string ()));
            builder.set_member_name ("mm_offset"); builder.add_int_value (reminder.mm_offset);
            builder.set_member_name ("is_deleted"); builder.add_int_value (reminder.is_deleted);
            builder.end_object ();
        }
        builder.end_array ();

        // Attachments
        builder.set_member_name ("attachments");
        builder.begin_array ();
        foreach (Objects.Attachment attachment in Services.Database.get_default ().get_attachments_collection ()) {
            builder.begin_object ();
            builder.set_member_name ("id"); builder.add_string_value (safe (attachment.id));
            builder.set_member_name ("item_id"); builder.add_string_value (safe (attachment.item_id));
            builder.set_member_name ("file_type"); builder.add_string_value (safe (attachment.file_type));
            builder.set_member_name ("file_name"); builder.add_string_value (safe (attachment.file_name));
            builder.set_member_name ("file_size"); builder.add_string_value (safe (attachment.file_size));
            builder.set_member_name ("file_path"); builder.add_string_value (safe (attachment.file_path));
            if (attachment_archive_paths != null && attachment_archive_paths.has_key (attachment.id)) {
                builder.set_member_name ("archive_path");
                builder.add_string_value (attachment_archive_paths[attachment.id]);
            }
            builder.end_object ();
        }
        builder.end_array ();

        builder.end_object ();

        var generator = new Json.Generator () { pretty = true };
        generator.set_root (builder.get_root ());
        return generator.to_data (null);
    }

    public static GLib.File? resolve_attachment_file (string file_path) {
        if (file_path == null || file_path.strip () == "") {
            return null;
        }
        string trimmed = file_path.strip ();
        if (trimmed.contains ("://")) {
            return GLib.File.new_for_uri (trimmed);
        }
        return GLib.File.new_for_path (trimmed);
    }

    public bool export_to_zip (string dest_path, out int bundled_files) {
        bundled_files = 0;
        var writer = new Utils.ZipArchive.Writer ();
        var archive_paths = new Gee.HashMap<string, string> ();

        foreach (Objects.Attachment attachment in Services.Database.get_default ().get_attachments_collection ()) {
            GLib.File? src = resolve_attachment_file (attachment.file_path);
            if (src == null) {
                continue;
            }
            try {
                if (!src.query_exists ()) {
                    continue;
                }
                if (src.query_file_type (GLib.FileQueryInfoFlags.NONE) != GLib.FileType.REGULAR) {
                    continue;
                }

                string safe_id = Utils.ZipArchive.sanitize_filename (attachment.id);
                string raw_name = (attachment.file_name != null && attachment.file_name.strip () != "")
                    ? attachment.file_name
                    : (src.get_basename () ?? "attachment");
                string safe_name = Utils.ZipArchive.sanitize_filename (raw_name);
                string entry_name = "attachments/%s/%s".printf (safe_id, safe_name);

                writer.add_file (entry_name, src);
                archive_paths[attachment.id] = entry_name;
                bundled_files++;
            } catch (Error e) {
                warning ("Failed to bundle attachment '%s' into ZIP backup: %s", attachment.file_name, e.message);
            }
        }

        try {
            string json_data = export_to_json (archive_paths);
            writer.add_text ("backup.json", json_data);
            writer.write_to_file (dest_path);
            return true;
        } catch (Error e) {
            warning ("Failed to write ZIP backup '%s': %s", dest_path, e.message);
            return false;
        }
    }
}
