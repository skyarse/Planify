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

    return Test.run ();
}
