/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Isolated SQLite Database & Store persistence tests (WAL, CRUD, cascades, search, trash, inbox fallback).
 */

static string test_tmp_root;

void test_integrity_and_persistence_roundtrip () {
    var db = Services.Database.get_default ();
    var store = Services.Store.instance ();

    assert_true (db.verify_integrity ());

    var project = new Objects.Project ();
    project.id = "proj-persist";
    project.name = "Work";
    project.description = "Daily tasks";
    project.icon_style = ProjectIconStyle.EMOJI;
    project.emoji = "🧪";
    project.source_id = SourceType.LOCAL.to_string ();
    store.insert_project (project);

    var section = new Objects.Section ();
    section.id = "sec-persist";
    section.project_id = project.id;
    section.name = "Backlog";
    store.insert_section (section);

    var label = new Objects.Label ();
    label.id = "lbl-persist";
    label.name = "urgent";
    label.source_id = SourceType.LOCAL.to_string ();
    store.insert_label (label);

    var item = new Objects.Item ();
    item.id = "item-persist";
    item.project_id = project.id;
    item.section_id = section.id;
    item.content = "Verify SQLite persistence";
    item.description = "Check reload after cache reset";
    item.priority = Constants.PRIORITY_1;
    item.pinned = true;
    store.insert_item (item);

    var reminder = new Objects.Reminder ();
    reminder.id = "rem-persist";
    reminder.item_id = item.id;
    reminder.reminder_type = ReminderType.RELATIVE;
    reminder.mm_offset = 30;
    store.insert_reminder (reminder);

    // Clear in-memory caches and verify everything reloads intact from SQLite.
    store.reset_cache ();

    var reloaded_proj = store.get_project (project.id);
    assert_nonnull (reloaded_proj);
    assert_cmpstr (reloaded_proj.name, CompareOperator.EQ, "Work");
    assert_cmpstr (reloaded_proj.emoji, CompareOperator.EQ, "🧪");
    assert_cmpstr (reloaded_proj.description, CompareOperator.EQ, "Daily tasks");

    var reloaded_sec = store.get_section (section.id);
    assert_nonnull (reloaded_sec);
    assert_cmpstr (reloaded_sec.name, CompareOperator.EQ, "Backlog");
    assert_cmpstr (reloaded_sec.project_id, CompareOperator.EQ, project.id);

    var reloaded_lbl = store.get_label (label.id);
    assert_nonnull (reloaded_lbl);
    assert_cmpstr (reloaded_lbl.name, CompareOperator.EQ, "urgent");

    var reloaded_item = store.get_item (item.id);
    assert_nonnull (reloaded_item);
    assert_cmpstr (reloaded_item.content, CompareOperator.EQ, "Verify SQLite persistence");
    assert_cmpstr (reloaded_item.section_id, CompareOperator.EQ, section.id);
    assert_cmpint (reloaded_item.priority, CompareOperator.EQ, Constants.PRIORITY_1);
    assert_true (reloaded_item.pinned);

    var reloaded_rems = store.get_reminders_by_item (reloaded_item);
    assert_cmpint (reloaded_rems.size, CompareOperator.EQ, 1);
    assert_cmpint (reloaded_rems[0].mm_offset, CompareOperator.EQ, 30);
    assert_true (reloaded_rems[0].reminder_type == ReminderType.RELATIVE);
}

void test_subtasks_move_and_cascade_delete () {
    var store = Services.Store.instance ();

    var proj_a = new Objects.Project ();
    proj_a.id = "proj-move-a";
    proj_a.name = "Alpha";
    proj_a.source_id = SourceType.LOCAL.to_string ();
    store.insert_project (proj_a);

    var proj_b = new Objects.Project ();
    proj_b.id = "proj-move-b";
    proj_b.name = "Beta";
    proj_b.source_id = SourceType.LOCAL.to_string ();
    store.insert_project (proj_b);

    var parent = new Objects.Item ();
    parent.id = "item-parent";
    parent.project_id = proj_a.id;
    parent.content = "Parent task";
    store.insert_item (parent);

    var child = new Objects.Item ();
    child.id = "item-child";
    child.project_id = proj_a.id;
    child.parent_id = parent.id;
    child.content = "Child task";
    store.insert_item (child);

    var rem = new Objects.Reminder ();
    rem.id = "rem-child";
    rem.item_id = child.id;
    rem.reminder_type = ReminderType.RELATIVE;
    rem.mm_offset = 10;
    store.insert_reminder (rem);

    assert_cmpint (store.get_subitems (parent).size, CompareOperator.EQ, 1);
    assert_cmpint (store.get_items_by_project (proj_a).size, CompareOperator.EQ, 2);

    // Moving parent to proj_b cascades to its subtasks and invalidates both project caches.
    parent.project_id = proj_b.id;
    store.move_item (parent, proj_a.id, "", "");
    assert_cmpint (store.get_items_by_project (proj_a).size, CompareOperator.EQ, 0);
    assert_cmpint (store.get_items_by_project (proj_b).size, CompareOperator.EQ, 2);
    assert_cmpstr (child.project_id, CompareOperator.EQ, proj_b.id);

    // Deleting parent cascades to child item and its reminder.
    store.delete_item (parent);
    assert_null (store.get_item (parent.id));
    assert_null (store.get_item (child.id));

    store.reset_cache ();
    assert_null (store.get_item (parent.id));
    assert_null (store.get_item (child.id));
    assert_null (store.get_reminder (rem.id));
}

void test_search_trash_and_inbox_fallback () {
    var store = Services.Store.instance ();
    var db = Services.Database.get_default ();

    var inbox1 = new Objects.Project ();
    inbox1.id = "inbox-primary";
    inbox1.name = "Inbox Primary";
    inbox1.inbox_project = true;
    inbox1.source_id = SourceType.LOCAL.to_string ();
    store.insert_project (inbox1);

    var inbox2 = new Objects.Project ();
    inbox2.id = "inbox-fallback";
    inbox2.name = "Inbox Fallback";
    inbox2.inbox_project = true;
    inbox2.source_id = SourceType.LOCAL.to_string ();
    store.insert_project (inbox2);

    var settings = Services.Settings.get_default ().settings;
    settings.set_string ("local-inbox-project-id", inbox1.id);

    var active = new Objects.Item ();
    active.id = "item-search-active";
    active.project_id = inbox1.id;
    active.content = "Buy Espresso Beans";
    active.description = "Medium roast";
    store.insert_item (active);

    var done = new Objects.Item ();
    done.id = "item-search-done";
    done.project_id = inbox1.id;
    done.content = "Buy Espresso Filter";
    done.checked = true;
    store.insert_item (done);

    // Search is case-insensitive, matches content and description, and skips completed items.
    var hits_content = store.get_all_items_by_search ("espresso");
    assert_cmpint (hits_content.size, CompareOperator.EQ, 1);
    assert_cmpstr (hits_content[0].id, CompareOperator.EQ, active.id);

    var hits_desc = store.get_all_items_by_search ("ROAST");
    assert_cmpint (hits_desc.size, CompareOperator.EQ, 1);
    assert_cmpstr (hits_desc[0].id, CompareOperator.EQ, active.id);

    // Trash flag persists to SQLite.
    store.set_item_trash (active, true);
    var trashed = db.get_items_in_trash ();
    bool found_trashed = false;
    foreach (var t in trashed) {
        if (t.id == active.id) {
            found_trashed = true;
        }
    }
    assert_true (found_trashed);

    // Deleting the active local Inbox project falls back to the remaining Inbox project.
    var loop = new MainLoop ();
    store.delete_project.begin (inbox1, (obj, res) => {
        store.delete_project.end (res);
        loop.quit ();
    });
    loop.run ();

    assert_null (store.get_project (inbox1.id));
    assert_null (store.get_item (active.id));
    assert_cmpstr (settings.get_string ("local-inbox-project-id"), CompareOperator.EQ, inbox2.id);
}

void test_backup_export_and_zip_roundtrip () {
    var store = Services.Store.instance ();
    var settings = Services.Settings.get_default ().settings;

    // Verify ZIP Slip path safety checks.
    assert_false (Utils.ZipArchive.is_safe_entry_name ("../escape.txt"));
    assert_false (Utils.ZipArchive.is_safe_entry_name ("/etc/passwd"));
    assert_false (Utils.ZipArchive.is_safe_entry_name ("a/../../b"));
    assert_true (Utils.ZipArchive.is_safe_entry_name ("attachments/att-1/отчёт.txt"));

    var proj = new Objects.Project ();
    proj.id = "proj-backup-rt";
    proj.name = "Backup Project";
    proj.source_id = SourceType.LOCAL.to_string ();
    store.insert_project (proj);
    settings.set_string ("dated-pages-project-id", proj.id);

    var item = new Objects.Item ();
    item.id = "item-backup-rt";
    item.project_id = proj.id;
    item.content = "Task with reminders and file";
    store.insert_item (item);

    var rem_rel = new Objects.Reminder ();
    rem_rel.id = "rem-backup-rel";
    rem_rel.item_id = item.id;
    rem_rel.reminder_type = ReminderType.RELATIVE;
    rem_rel.mm_offset = 45;
    store.insert_reminder (rem_rel);

    var rem_abs = new Objects.Reminder ();
    rem_abs.id = "rem-backup-abs";
    rem_abs.item_id = item.id;
    rem_abs.reminder_type = ReminderType.ABSOLUTE;
    rem_abs.due.date = "2026-12-15T14:30:00";
    store.insert_reminder (rem_abs);

    // Verify Reminder.duplicate () preserves reminder_type.
    var dup_rel = rem_rel.duplicate ();
    assert_true (dup_rel.reminder_type == ReminderType.RELATIVE);
    assert_cmpint (dup_rel.mm_offset, CompareOperator.EQ, 45);
    var dup_abs = rem_abs.duplicate ();
    assert_true (dup_abs.reminder_type == ReminderType.ABSOLUTE);

    // Create a real file with UTF-8 filename and attach it to the task.
    string payload = "Planlet ZIP backup payload — проверка UTF-8 и CRC32!";
    string sample_path = Path.build_filename (test_tmp_root, "отчёт_июль.txt");
    try {
        FileUtils.set_contents (sample_path, payload);
    } catch (FileError e) {
        assert_not_reached ();
    }

    var att = new Objects.Attachment ();
    att.id = "att-backup-1";
    att.item_id = item.id;
    att.file_name = "отчёт_июль.txt";
    att.file_type = "text/plain";
    att.file_size = payload.data.length.to_string ();
    att.file_path = GLib.File.new_for_path (sample_path).get_uri ();
    store.insert_attachment (att);

    // 1. JSON export round-trip check
    string json_text = Services.BackupExporter.get_default ().export_to_json ();
    var parser = new Json.Parser ();
    try {
        parser.load_from_data (json_text);
    } catch (Error e) {
        assert_not_reached ();
    }
    var root = parser.get_root ().get_object ();
    var exp_settings = root.get_object_member ("settings");
    assert_cmpstr (exp_settings.get_string_member ("dated-pages-project-id"), CompareOperator.EQ, proj.id);

    bool found_rel = false;
    bool found_abs = false;
    foreach (unowned Json.Node n in root.get_array_member ("reminders").get_elements ()) {
        var r = new Objects.Reminder.from_import_json (n);
        if (r.id == rem_rel.id) {
            assert_true (r.reminder_type == ReminderType.RELATIVE);
            assert_cmpint (r.mm_offset, CompareOperator.EQ, 45);
            found_rel = true;
        } else if (r.id == rem_abs.id) {
            assert_true (r.reminder_type == ReminderType.ABSOLUTE);
            assert_cmpstr (r.due.date, CompareOperator.EQ, "2026-12-15T14:30:00");
            found_abs = true;
        }
    }
    assert_true (found_rel);
    assert_true (found_abs);

    bool found_att = false;
    foreach (unowned Json.Node n in root.get_array_member ("attachments").get_elements ()) {
        var a = new Objects.Attachment.from_import_json (n);
        if (a.id == att.id) {
            assert_cmpstr (a.file_name, CompareOperator.EQ, "отчёт_июль.txt");
            assert_cmpstr (a.item_id, CompareOperator.EQ, item.id);
            found_att = true;
        }
    }
    assert_true (found_att);

    // 2. Full ZIP export + extraction round-trip check
    string zip_path = Path.build_filename (test_tmp_root, "planlet-full-test.zip");
    int bundled = 0;
    assert_true (Services.BackupExporter.get_default ().export_to_zip (zip_path, out bundled));
    assert_cmpint (bundled, CompareOperator.EQ, 1);
    assert_true (Utils.ZipArchive.is_zip_file (zip_path));

    try {
        var reader = new Utils.ZipArchive.Reader.from_file (zip_path);
        assert_true (reader.has_entry ("backup.json"));
        string zip_json = reader.read_entry_text ("backup.json");

        var zip_parser = new Json.Parser ();
        zip_parser.load_from_data (zip_json);
        var zip_root = zip_parser.get_root ().get_object ();

        string archive_entry = "";
        foreach (unowned Json.Node n in zip_root.get_array_member ("attachments").get_elements ()) {
            var a = new Objects.Attachment.from_import_json (n);
            if (a.id == att.id) {
                archive_entry = a.archive_path;
            }
        }
        assert_true (archive_entry != "");
        assert_true (reader.has_entry (archive_entry));

        string extracted_path = Path.build_filename (test_tmp_root, "extracted", "отчёт_июль.txt");
        reader.extract_entry_to_file (archive_entry, extracted_path);

        string extracted_content;
        FileUtils.get_contents (extracted_path, out extracted_content);
        assert_cmpstr (extracted_content, CompareOperator.EQ, payload);
    } catch (Error e) {
        assert_not_reached ();
    }
}

void test_dated_pages_project_fallback () {
    var store = Services.Store.instance ();
    var settings = Services.Settings.get_default ().settings;
    var util = Util.get_default ();

    var inbox = new Objects.Project ();
    inbox.id = "proj-dated-inbox";
    inbox.name = "Inbox";
    inbox.inbox_project = true;
    inbox.source_id = SourceType.LOCAL.to_string ();
    store.insert_project (inbox);
    settings.set_string ("local-inbox-project-id", inbox.id);

    var dated = new Objects.Project ();
    dated.id = "proj-dated-target";
    dated.name = "Дата: По дате";
    dated.source_id = SourceType.LOCAL.to_string ();
    store.insert_project (dated);

    // Unset -> configured is null, resolved falls back to Inbox.
    settings.set_string ("dated-pages-project-id", "");
    assert_null (util.get_configured_dated_pages_project ());
    var fallback_proj = util.get_dated_pages_project ();
    assert_nonnull (fallback_proj);
    assert_cmpstr (fallback_proj.id, CompareOperator.EQ, inbox.id);

    // Configured -> both return the dated project.
    settings.set_string ("dated-pages-project-id", dated.id);
    var configured = util.get_configured_dated_pages_project ();
    assert_nonnull (configured);
    assert_cmpstr (configured.id, CompareOperator.EQ, dated.id);
    assert_cmpstr (util.get_dated_pages_project ().id, CompareOperator.EQ, dated.id);

    // Archiving the dated project resets dated-pages-project-id back to "".
    dated.is_archived = true;
    store.archive_project (dated);
    assert_cmpstr (settings.get_string ("dated-pages-project-id"), CompareOperator.EQ, "");
    assert_cmpstr (util.get_dated_pages_project ().id, CompareOperator.EQ, inbox.id);

    // Unarchive, re-select, then delete -> also resets dated-pages-project-id to "".
    dated.is_archived = false;
    store.archive_project (dated);
    settings.set_string ("dated-pages-project-id", dated.id);
    var loop = new MainLoop ();
    store.delete_project.begin (dated, (obj, res) => {
        store.delete_project.end (res);
        loop.quit ();
    });
    loop.run ();
    assert_cmpstr (settings.get_string ("dated-pages-project-id"), CompareOperator.EQ, "");
    assert_cmpstr (util.get_dated_pages_project ().id, CompareOperator.EQ, inbox.id);

    // Overdue Tasks Indicator defaults to true and toggles cleanly in GSettings.
    assert_true (settings.get_boolean ("show-overdue-indicator"));
    settings.set_boolean ("show-overdue-indicator", false);
    assert_false (settings.get_boolean ("show-overdue-indicator"));
    settings.set_boolean ("show-overdue-indicator", true);
    assert_true (settings.get_boolean ("show-overdue-indicator"));
}

int main (string[] args) {
    try {
        test_tmp_root = DirUtils.make_tmp ("planlet-db-test-XXXXXX");
    } catch (FileError e) {
        error ("Failed to create temporary test directory: %s", e.message);
    }

    Environment.set_variable ("XDG_DATA_HOME", Path.build_filename (test_tmp_root, "data"), true);
    Environment.set_variable ("XDG_CONFIG_HOME", Path.build_filename (test_tmp_root, "config"), true);

    Test.init (ref args);

    Services.Database.get_default ().init_database ();

    Test.add_func ("/core/db/integrity_and_persistence", test_integrity_and_persistence_roundtrip);
    Test.add_func ("/core/db/subtasks_move_and_cascade", test_subtasks_move_and_cascade_delete);
    Test.add_func ("/core/db/search_trash_and_inbox_fallback", test_search_trash_and_inbox_fallback);
    Test.add_func ("/core/db/backup_export_and_zip_roundtrip", test_backup_export_and_zip_roundtrip);
    Test.add_func ("/core/db/dated_pages_project_fallback", test_dated_pages_project_fallback);

    return Test.run ();
}
