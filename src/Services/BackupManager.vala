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

public class Services.BackupManager : Object {
    private string path;

    private static BackupManager ? _instance;
    public static BackupManager get_default () {
        if (_instance == null) {
            _instance = new BackupManager ();
        }

        return _instance;
    }

    Gee.ArrayList<Objects.Backup> _backups = null;
    public Gee.ArrayList<Objects.Backup> backups {
        get {
            if (_backups == null) {
                _backups = get_backups_collection ();
            }

            return _backups;
        }
    }

    public signal void backup_added (Objects.Backup backup);

    private bool auto_backup_initialized = false;

    public void init_auto_backup () {
        if (Services.Settings.get_default ().settings.get_boolean ("backup-automatic")) {
            _check_missed_backup ();
        }

        if (auto_backup_initialized) {
            return;
        }
        auto_backup_initialized = true;

        Services.EventBus.get_default ().day_changed.connect (() => {
            if (Services.Settings.get_default ().settings.get_boolean ("backup-automatic")) {
                Services.LogService.get_default ().info ("BackupManager", "Auto backup triggered by day change");
                create_and_distribute_backup ();
            } else {
                Services.LogService.get_default ().debug ("BackupManager", "Auto backup skipped — disabled in settings");
            }
        });
    }

    private void _check_missed_backup () {
        var last_date_str = Services.Settings.get_default ().settings.get_string ("backup-last-date");
        var today = new GLib.DateTime.now_local ();

        if (last_date_str == "") {
            Services.LogService.get_default ().info ("BackupManager", "No previous backup found, running initial backup");
            create_and_distribute_backup ();
            return;
        }

        var last_date = new GLib.DateTime.from_iso8601 (last_date_str, new GLib.TimeZone.local ());
        if (last_date == null) {
            create_and_distribute_backup ();
            return;
        }

        if (today.get_day_of_year () != last_date.get_day_of_year () || today.get_year () != last_date.get_year ()) {
            Services.LogService.get_default ().info ("BackupManager", "Missed backup detected (last: %s), running now".printf (last_date_str));
            create_and_distribute_backup ();
        }
    }

    construct {
        path = Environment.get_user_data_dir () + "/io.github.skyarse.Planlet/backups";
    }

    public Gee.ArrayList<Objects.Backup> get_backups_collection () {
        Gee.ArrayList<Objects.Backup> return_value = new Gee.ArrayList<Objects.Backup> ();

        File directory = File.new_for_path (path);
        if (!directory.query_exists ()) {
            return return_value;
        }

        try {
            var children = directory.enumerate_children ("standard::*," + FileAttribute.STANDARD_CONTENT_TYPE + "," + FileAttribute.STANDARD_IS_HIDDEN + "," + FileAttribute.STANDARD_IS_SYMLINK + "," + FileAttribute.STANDARD_SYMLINK_TARGET, GLib.FileQueryInfoFlags.NONE);
            FileInfo file_info = null;

            while ((file_info = children.next_file ()) != null) {
                if (file_info.get_is_hidden ()) {
                    continue;
                }

                if (file_info.get_is_symlink ()) {
                    continue;
                } else if (file_info.get_file_type () == FileType.DIRECTORY) {
                    continue;
                } else {
                    string mime_type = file_info.get_content_type () ?? "";
                    string name = file_info.get_name ();

                    if (is_backup_file (mime_type, name)) {
                        var file = File.new_for_path (Path.build_filename (path, name));
                        var backup = new Objects.Backup.metadata_from_file (file);
                        if (backup.valid ()) {
                            return_value.add (backup);
                        }
                    }
                }
            }

            children.close ();
        } catch (Error err) {
            warning ("%s\n", err.message);
        }

        return return_value;
    }

    public static bool is_backup_file (string mime_type, string filename = "") {
        string lower_name = filename.down ();
        if (lower_name.has_suffix (".json") || lower_name.has_suffix (".zip")) {
            return true;
        }
        return mime_type == "application/json" ||
               mime_type == "application/zip" ||
               mime_type == "application/x-zip-compressed";
    }

    public string export_to_json () {
        return Services.BackupExporter.get_default ().export_to_json ();
    }

    public void create_and_distribute_backup () {
        var backup_file = create_backup ();
        if (backup_file != null) {
            Services.LogService.get_default ().info ("BackupManager", "Backup created: %s".printf (backup_file.get_path ()));
            Services.Settings.get_default ().settings.set_string ("backup-last-date", new GLib.DateTime.now_local ().to_string ());
            copy_to_extra_folders (backup_file);
            prune_old_backups ();
            Util.trim_memory ();
        } else {
            Services.LogService.get_default ().warn ("BackupManager", "Backup failed — create_backup returned null");
            var toast = new Adw.Toast (_("Automatic backup failed")) {
                priority = Adw.ToastPriority.HIGH
            };
            Services.EventBus.get_default ().send_toast (toast);
        }
    }

    public GLib.File? create_backup () {
        DirUtils.create_with_parents (path, 0700);
        var datetime = new GLib.DateTime.now_local ();
        var file_name = "Planlet-backup-%s.json".printf (datetime.format ("%Y-%m-%d_%H-%M-%S"));
        var file_path = Path.build_filename (path, file_name);

        var file = File.new_for_path (file_path);

        try {
            var stream = file.create (FileCreateFlags.PRIVATE, null);
            size_t bytes_written;
            stream.write_all (export_to_json ().data, out bytes_written, null);
            stream.close (null);

            if (file.query_exists ()) {
                var backup = new Objects.Backup.metadata_from_file (file);
                if (_backups != null) {
                    _backups.add (backup);
                }
                backup_added (backup);
                return file;
            }
        } catch (Error e) {
            debug ("Error: %s\n", e.message);
        }

        return null;
    }

    public bool create_and_distribute_full_zip_backup (out int bundled_files) {
        var backup_file = create_full_zip_backup (out bundled_files);
        if (backup_file != null) {
            Services.LogService.get_default ().info (
                "BackupManager",
                "Full ZIP backup created: %s (%d attachment files)".printf (backup_file.get_path (), bundled_files)
            );
            copy_to_extra_folders (backup_file);
            prune_old_backups ();
            Util.trim_memory ();
            return true;
        }
        return false;
    }

    public GLib.File? create_full_zip_backup (out int bundled_files) {
        bundled_files = 0;
        DirUtils.create_with_parents (path, 0700);
        var datetime = new GLib.DateTime.now_local ();
        var file_name = "Planlet-full-backup-%s.zip".printf (datetime.format ("%Y-%m-%d_%H-%M-%S"));
        var file_path = Path.build_filename (path, file_name);

        if (!Services.BackupExporter.get_default ().export_to_zip (file_path, out bundled_files)) {
            return null;
        }

        var file = File.new_for_path (file_path);
        if (file.query_exists ()) {
            var backup = new Objects.Backup.metadata_from_file (file);
            if (_backups != null) {
                _backups.add (backup);
            }
            backup_added (backup);
            return file;
        }

        return null;
    }

    private void copy_to_extra_folders (GLib.File source_file) {
        var extra_folders = Services.Settings.get_default ().settings.get_strv ("backup-extra-folders");
        if (extra_folders.length == 0) {
            Services.LogService.get_default ().debug ("BackupManager", "No extra folders configured, skipping copy");
            return;
        }

        foreach (var folder_path in extra_folders) {
            var dest = File.new_for_path (folder_path + "/" + source_file.get_basename ());
            try {
                source_file.copy (dest, GLib.FileCopyFlags.OVERWRITE);
                Services.LogService.get_default ().info ("BackupManager", "Backup copied to: %s".printf (folder_path));
            } catch (Error e) {
                Services.LogService.get_default ().warn ("BackupManager", "Failed to copy backup to %s: %s".printf (folder_path, e.message));
                var toast = new Adw.Toast (_("Failed to copy backup to %s").printf (folder_path)) {
                    priority = Adw.ToastPriority.HIGH
                };
                Services.EventBus.get_default ().send_toast (toast);
            }
        }
    }

    public void add_extra_folder (string folder_path) {
        var folders = new Gee.ArrayList<string>.wrap (Services.Settings.get_default ().settings.get_strv ("backup-extra-folders"));
        if (!folders.contains (folder_path)) {
            folders.add (folder_path);
            Services.Settings.get_default ().settings.set_strv ("backup-extra-folders", folders.to_array ());
        }
    }

    public void remove_extra_folder (string folder_path) {
        var folders = new Gee.ArrayList<string>.wrap (Services.Settings.get_default ().settings.get_strv ("backup-extra-folders"));
        folders.remove (folder_path);
        Services.Settings.get_default ().settings.set_strv ("backup-extra-folders", folders.to_array ());
    }

    public void delete_backup (Objects.Backup backup) {
        var dialog = new Adw.AlertDialog (
            _("Delete Backup"),
            _("This can not be undone")
        );

        dialog.add_response ("cancel", _("Cancel"));
        dialog.add_response ("delete", _("Delete"));
        dialog.set_response_appearance ("delete", Adw.ResponseAppearance.DESTRUCTIVE);
        dialog.present ((Gtk.Window) Planify.instance.main_window);

        dialog.response.connect ((response) => {
            if (response == "delete") {
                delete_backup_file (backup);
            }
        });
    }

    // Delete a backup's file without a confirmation dialog. Used by both the
    // manual delete (after the user confirms) and automatic pruning.
    private bool delete_backup_file (Objects.Backup backup) {
        File db_file = File.new_for_path (backup.path);
        if (db_file.query_exists ()) {
            try {
                if (db_file.delete ()) {
                    backup.unload ();
                    backup.deleted ();
                    if (_backups != null) {
                        _backups.remove (backup);
                    }
                    return true;
                }
            } catch (Error err) {
                warning (err.message);
            }
        }

        return false;
    }

    // Enforce the "keep last N backups" retention setting. When
    // backup-max-count is greater than zero, the oldest backups beyond that
    // count are removed. Zero keeps everything (previous behaviour).
    public void prune_old_backups () {
        int max_count = Services.Settings.get_default ().settings.get_int ("backup-max-count");
        if (max_count <= 0) {
            return;
        }

        // Work on a sorted copy: newest first.
        var sorted = new Gee.ArrayList<Objects.Backup> ();
        sorted.add_all (backups);
        sorted.sort ((a, b) => {
            return b.datetime.compare (a.datetime);
        });

        if (sorted.size <= max_count) {
            return;
        }

        for (int i = max_count; i < sorted.size; i++) {
            var old_backup = sorted.get (i);
            if (delete_backup_file (old_backup)) {
                Services.LogService.get_default ().info (
                    "BackupManager", "Pruned old backup: %s".printf (old_backup.title));
            }
        }
    }

    public void save_file_as (Objects.Backup backup) {
        string ext = backup.is_archive ? ".zip" : ".json";
        var dialog = new Gtk.FileDialog ();
        dialog.initial_name = backup.is_archive
            ? "Planlet full backup %s.zip".printf (backup.title)
            : "Planlet backup %s.json".printf (backup.title);
        add_filters (dialog, backup.is_archive, !backup.is_archive);

        dialog.save.begin (Planify._instance.main_window, null, (obj, res) => {
            try {
                var file = dialog.save.end (res);
                if (file == null) {
                    return;
                }

                string? dest_path = file.get_path ();
                string? basename = file.get_basename ();
                if (dest_path != null && basename != null && !basename.down ().has_suffix (ext)) {
                    file = File.new_for_path (dest_path + ext);
                }

                var source_file = File.new_for_path (backup.path);
                if (source_file.query_exists ()) {
                    source_file.copy (file, GLib.FileCopyFlags.OVERWRITE);
                } else {
                    debug ("Error during save backup");
                }
            } catch (Error e) {
                debug ("Error during save backup: %s".printf (e.message));
            }
        });
    }

    public async GLib.File ? choose_backup_file () {
        var dialog = new Gtk.FileDialog ();
        add_filters (dialog, true, true);

        try {
            var file = yield dialog.open (Planify._instance.main_window, null);

            return file;
        } catch (Error e) {
            debug ("Error during import backup: %s".printf (e.message));
        }

        return null;
    }

    public void patch_backup (Objects.Backup backup) {
        if (!backup.load_full ()) {
            return;
        }

        Services.Settings.get_default ().reset_settings ();
        Services.Settings.get_default ().settings.set_string ("local-inbox-project-id", backup.local_inbox_project_id);
        Services.Settings.get_default ().settings.set_string ("dated-pages-project-id", backup.dated_pages_project_id);

        // Clear Database and in-memory store
        Services.Database.get_default ().clear_database ();
        Services.Store.instance ().reset_cache ();
        Services.Database.get_default ().init_database ();
        Util.get_default ().create_local_source ();

        // Create Sources
        foreach (Objects.Source source in backup.sources) {
            Services.Store.instance ().insert_source (source);
        }

        // Create Labels
        foreach (Objects.Label item in backup.labels) {
            Services.Store.instance ().insert_label (item);
        }

        // Create Projects (top-level first, then subprojects in parent-first passes)
        var pending_subprojects = new Gee.ArrayList<Objects.Project> ();
        foreach (Objects.Project item in backup.projects) {
            if (item.parent_id == "") {
                Services.Store.instance ().insert_project (item);
            } else {
                pending_subprojects.add (item);
            }
        }
        bool proj_progress = true;
        while (proj_progress && pending_subprojects.size > 0) {
            proj_progress = false;
            var remaining = new Gee.ArrayList<Objects.Project> ();
            foreach (Objects.Project item in pending_subprojects) {
                Objects.Project ? parent = Services.Store.instance ().get_project (item.parent_id);
                if (parent != null) {
                    parent.add_subproject_if_not_exists (item);
                    proj_progress = true;
                } else {
                    remaining.add (item);
                }
            }
            pending_subprojects = remaining;
        }
        foreach (Objects.Project orphan in pending_subprojects) {
            orphan.parent_id = "";
            Services.Store.instance ().insert_project (orphan);
        }

        // Create Sections
        foreach (Objects.Section item in backup.sections) {
            Objects.Project ? project = Services.Store.instance ().get_project (item.project_id);
            if (project != null) {
                project.add_section_if_not_exists (item);
            }
        }

        // Create Items (top-level first, then subtasks in parent-first passes)
        var pending_subitems = new Gee.ArrayList<Objects.Item> ();
        foreach (Objects.Item item in backup.items) {
            if (item.has_parent) {
                pending_subitems.add (item);
            } else if (item.section_id != "") {
                Objects.Section ? section = Services.Store.instance ().get_section (item.section_id);
                if (section != null) {
                    section.add_item_if_not_exists (item);
                } else {
                    Objects.Project ? project = Services.Store.instance ().get_project (item.project_id);
                    if (project != null) {
                        item.section_id = "";
                        project.add_item_if_not_exists (item);
                    }
                }
            } else {
                Objects.Project ? project = Services.Store.instance ().get_project (item.project_id);
                if (project != null) {
                    project.add_item_if_not_exists (item);
                }
            }
        }
        bool item_progress = true;
        while (item_progress && pending_subitems.size > 0) {
            item_progress = false;
            var remaining = new Gee.ArrayList<Objects.Item> ();
            foreach (Objects.Item item in pending_subitems) {
                Objects.Item ? parent = Services.Store.instance ().get_item (item.parent_id);
                if (parent != null) {
                    parent.add_item_if_not_exists (item);
                    item_progress = true;
                } else {
                    remaining.add (item);
                }
            }
            pending_subitems = remaining;
        }
        foreach (Objects.Item orphan in pending_subitems) {
            orphan.parent_id = "";
            Objects.Project ? project = Services.Store.instance ().get_project (orphan.project_id);
            if (project != null) {
                project.add_item_if_not_exists (orphan);
            }
        }

        // Restore Reminders
        foreach (Objects.Reminder reminder in backup.reminders) {
            if (Services.Store.instance ().get_item (reminder.item_id) != null) {
                Services.Store.instance ().insert_reminder (reminder);
            }
        }

        // Restore Attachments (extract bundled files when restoring a ZIP backup)
        Utils.ZipArchive.Reader? zip_reader = null;
        if (backup.is_archive && backup.path != "") {
            try {
                zip_reader = new Utils.ZipArchive.Reader.from_file (backup.path);
            } catch (Error e) {
                warning ("Failed to open ZIP backup for attachment extraction: %s", e.message);
            }
        }

        string attachments_root = Path.build_filename (
            Environment.get_user_data_dir (),
            "io.github.skyarse.Planlet",
            "attachments"
        );

        foreach (Objects.Attachment attachment in backup.attachments) {
            if (Services.Store.instance ().get_item (attachment.item_id) == null) {
                continue;
            }

            if (zip_reader != null && attachment.archive_path != "" && zip_reader.has_entry (attachment.archive_path)) {
                try {
                    string safe_id = Utils.ZipArchive.sanitize_filename (attachment.id);
                    string safe_name = Utils.ZipArchive.sanitize_filename (
                        attachment.file_name != "" ? attachment.file_name : "attachment"
                    );
                    string dest_path = Path.build_filename (attachments_root, safe_id, safe_name);
                    zip_reader.extract_entry_to_file (attachment.archive_path, dest_path);
                    attachment.file_path = File.new_for_path (dest_path).get_uri ();
                } catch (Error e) {
                    warning ("Failed to extract attachment '%s': %s", attachment.file_name, e.message);
                }
            }

            Services.Store.instance ().insert_attachment (attachment);
        }

        backup.unload ();
        Util.trim_memory ();
        show_message ();
    }

    private void show_message () {
        var dialog = new Adw.AlertDialog (
            _("Backup Successfully Imported"),
            _("Planlet will restart to apply the changes")
        );

        dialog.add_response ("ok", _("Restart Now"));
        dialog.present (Planify._instance.main_window);

        dialog.response.connect ((response) => {
            restart_application ();
        });
    }

    private void restart_application () {
        Planify._instance.recreate_main_window ();
    }

    private void add_filters (Gtk.FileDialog file_dialog, bool allow_zip = true, bool allow_json = true) {
        var filter = new Gtk.FileFilter ();
        filter.set_filter_name (_("Planlet Backup Files"));
        if (allow_json) {
            filter.add_pattern ("*.json");
        }
        if (allow_zip) {
            filter.add_pattern ("*.zip");
        }

        var filters = new ListStore (typeof (Gtk.FileFilter));
        filters.append (filter);
        file_dialog.filters = filters;
        file_dialog.default_filter = filter;
    }
}
