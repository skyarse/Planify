/*
 * End-to-end CalDAV synchronization, round-trip, concurrency, and fault-injection test suite.
 */

static string mock_base_url;
static Objects.Source? active_source = null;
static Objects.Project? tasks_project = null;
static Objects.Project? second_project = null;

async Json.Object control_post (string endpoint, string json_body = "{}") throws GLib.Error {
    var session = new Soup.Session ();
    session.timeout = 10;
    var msg = new Soup.Message ("POST", "%s/__control/%s".printf (mock_base_url, endpoint));
    msg.set_request_body_from_bytes ("application/json", new GLib.Bytes (json_body.data));
    var bytes = yield session.send_and_read_async (msg, Priority.DEFAULT, null);
    assert_true (msg.status_code == 200);

    var parser = new Json.Parser ();
    parser.load_from_data ((string) bytes.get_data (), (ssize_t) bytes.get_size ());
    return parser.get_root ().get_object ();
}

/* 1. Well-known redirect, login, initial sync: VTIMEZONE before VTODO, labels, reminders, out-of-order section */
void test_initial_sync_and_vtodo_import () {
    var loop = new MainLoop ();
    test_initial_sync_async.begin ((obj, res) => {
        try {
            test_initial_sync_async.end (res);
        } catch (Error e) {
            error ("Initial sync test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_initial_sync_async () throws GLib.Error {
    yield control_post ("seed");
    var core = Services.CalDAV.Core.get_default ();
    core.clear ();
    var cancellable = new GLib.Cancellable ();

    var dav_endpoint = yield core.resolve_well_known_caldav (new Soup.Session (), mock_base_url);
    assert_true (dav_endpoint.has_suffix ("/dav/"));

    var calendar_home = yield core.resolve_calendar_home (CalDAVType.GENERIC, dav_endpoint, "testuser", "testpass", cancellable);
    assert_nonnull (calendar_home);
    assert_true (calendar_home.has_suffix ("/dav/calendars/testuser/"));

    HttpResponse login_res = yield core.login (CalDAVType.GENERIC, dav_endpoint, "testuser", "testpass", calendar_home, cancellable);
    assert_true (login_res.status);
    active_source = (Objects.Source) login_res.data_object.get_object ();
    assert_nonnull (active_source);

    HttpResponse add_res = yield core.add_caldav_account (active_source, cancellable);
    assert_true (add_res.status);

    var projects = Services.Store.instance ().get_projects_by_source (active_source.id);
    assert_cmpint (projects.size, CompareOperator.EQ, 2);
    foreach (var p in projects) {
        if (p.calendar_url.has_suffix ("/tasks/")) {
            tasks_project = p;
        } else if (p.calendar_url.has_suffix ("/archive/")) {
            second_project = p;
        }
    }
    assert_nonnull (tasks_project);
    assert_nonnull (second_project);

    // Rich task with VTIMEZONE before VTODO
    var rich = Services.Store.instance ().get_item ("rich-1");
    assert_nonnull (rich);
    assert_cmpstr (rich.content, CompareOperator.EQ, "Купить молоко и проверить CalDAV");
    assert_true ("кириллицей" in rich.description);
    assert_true (rich.has_due);
    assert_true (rich.due.is_recurring);
    assert_cmpstr (rich.due.recurrency_weeks, CompareOperator.EQ, "1,3,5");

    // Labels imported natively without Evolution
    assert_cmpint (rich.labels.size, CompareOperator.EQ, 2);
    bool found_work = false;
    bool found_urgent = false;
    foreach (var lbl in rich.labels) {
        if (lbl.name == "работа") found_work = true;
        if (lbl.name == "срочно") found_urgent = true;
    }
    assert_true (found_work);
    assert_true (found_urgent);

    // Both future absolute VALARM and relative -PT15M VALARM imported during batched initial sync
    assert_cmpint (rich.reminders.size, CompareOperator.EQ, 2);
    bool found_abs = false;
    bool found_rel15 = false;
    foreach (var rem in rich.reminders) {
        if (rem.reminder_type == ReminderType.ABSOLUTE) found_abs = true;
        if (rem.reminder_type == ReminderType.RELATIVE && rem.mm_offset == 15) found_rel15 = true;
    }
    assert_true (found_abs);
    assert_true (found_rel15);

    // Out-of-order section task promoted from parent_id to section_id
    var sec = Services.Store.instance ().get_section ("sec-1");
    assert_nonnull (sec);
    assert_cmpstr (sec.name, CompareOperator.EQ, "Секция 1");

    var sec_task = Services.Store.instance ().get_item ("sec-task-1");
    assert_nonnull (sec_task);
    assert_cmpstr (sec_task.section_id, CompareOperator.EQ, "sec-1");
    assert_cmpstr (sec_task.parent_id, CompareOperator.EQ, "");
}

/* 2. VTODO round-trip preserves third-party fields & escapes VALARM cleanly */
void test_vtodo_roundtrip_preservation () {
    var loop = new MainLoop ();
    test_vtodo_roundtrip_async.begin ((obj, res) => {
        try {
            test_vtodo_roundtrip_async.end (res);
        } catch (Error e) {
            error ("Round-trip test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_vtodo_roundtrip_async () throws GLib.Error {
    var rich = Services.Store.instance ().get_item ("rich-1");
    assert_nonnull (rich);
    rich.content = "Обновлённая задача, с запятой; и точкой с запятой";

    var client = Services.CalDAV.Core.get_default ().get_client (active_source);
    var res = yield client.add_item (rich, true);
    assert_true (res.status);
    assert_true (rich.etag != "");

    var snapshot = yield control_post ("inspect");
    string stored_ics = snapshot.get_object_member ("calendars")
                                .get_object_member ("tasks")
                                .get_object_member ("items")
                                .get_object_member ("rich-1.ics")
                                .get_string_member ("ics");

    // Verify third-party VCALENDAR/VTODO properties were preserved
    assert_true ("BEGIN:VTIMEZONE" in stored_ics);
    assert_true ("DTSTART:" in stored_ics);
    assert_true ("LOCATION:" in stored_ics);
    assert_true ("URL:https://example.com/spec/42" in stored_ics);
    assert_true ("X-CUSTOM-CLIENT:tasks-org" in stored_ics);
    assert_true ("TRIGGER:-PT15M" in stored_ics);
    assert_true ("CATEGORIES:" in stored_ics);
    assert_true ("работа" in stored_ics);
    assert_true ("срочно" in stored_ics);

    // Verify stored ICS parses back cleanly with libical
    var parsed = ICal.Parser.parse_string (stored_ics);
    assert_nonnull (parsed);
    var vtodo = parsed.get_first_component (ICal.ComponentKind.VTODO_COMPONENT);
    assert_nonnull (vtodo);
    assert_cmpstr (vtodo.get_summary (), CompareOperator.EQ, "Обновлённая задача, с запятой; и точкой с запятой");
}

/* 3. Concurrent PUT ETag isolation + 204-without-ETag HEAD fallback */
void test_concurrent_put_etag_isolation () {
    var loop = new MainLoop ();
    test_concurrent_put_async.begin ((obj, res) => {
        try {
            test_concurrent_put_async.end (res);
        } catch (Error e) {
            error ("Concurrent PUT ETag test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_concurrent_put_async () throws GLib.Error {
    yield control_post ("set-mode", """{"put_delay_ms": 40, "omit_put_etag": false}""");
    var client = Services.CalDAV.Core.get_default ().get_client (active_source);

    int remaining = 5;
    var items = new Gee.ArrayList<Objects.Item> ();
    for (int i = 0; i < 5; i++) {
        var it = Services.Store.instance ().get_item ("race-%d".printf (i));
        assert_nonnull (it);
        it.content = "Concurrent update %d".printf (i);
        items.add (it);
    }

    SourceFunc resume = test_concurrent_put_async.callback;
    foreach (var it in items) {
        client.add_item.begin (it, true, (obj, res) => {
            var r = client.add_item.end (res);
            assert_true (r.status);
            remaining--;
            if (remaining == 0) {
                resume ();
            }
        });
    }
    yield;

    yield control_post ("set-mode", """{"put_delay_ms": 0}""");
    var snapshot = yield control_post ("inspect");
    var server_items = snapshot.get_object_member ("calendars")
                               .get_object_member ("tasks")
                               .get_object_member ("items");

    // Verify each item recorded its OWN exact server ETag (no cross-contamination)
    foreach (var it in items) {
        string server_etag = server_items.get_object_member ("%s.ics".printf (it.id)).get_string_member ("etag");
        assert_cmpstr (it.etag, CompareOperator.EQ, server_etag);
    }

    // Immediate second round of conditional If-Match updates must succeed with zero 412s
    foreach (var it in items) {
        it.content = "Follow-up %s".printf (it.id);
        var r2 = yield client.add_item (it, true);
        assert_true (r2.status);
    }

    // Verify 204 without ETag falls back to HEAD and recovers exact ETag
    yield control_post ("set-mode", """{"omit_put_etag": true}""");
    var head_item = items[0];
    head_item.content = "Updated without PUT ETag header";
    var r_head = yield client.add_item (head_item, true);
    assert_true (r_head.status);

    var snap2 = yield control_post ("inspect");
    string expected_etag = snap2.get_object_member ("calendars")
                                .get_object_member ("tasks")
                                .get_object_member ("items")
                                .get_object_member ("race-0.ics")
                                .get_string_member ("etag");
    assert_cmpstr (head_item.etag, CompareOperator.EQ, expected_etag);
    yield control_post ("set-mode", """{"omit_put_etag": false}""");
}

/* 4. Concurrent Core.sync() guard + PROPFIND Depth: 0 check */
void test_concurrent_sync_guard_and_depth0 () {
    var loop = new MainLoop ();
    test_concurrent_sync_async.begin ((obj, res) => {
        try {
            test_concurrent_sync_async.end (res);
        } catch (Error e) {
            error ("Concurrent sync guard test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_concurrent_sync_async () throws GLib.Error {
    var before = yield control_post ("inspect");
    int64 home_before = before.get_object_member ("stats").get_int_member ("sync_home_calls");

    yield control_post ("set-mode", """{"sync_delay_ms": 150}""");
    var core = Services.CalDAV.Core.get_default ();

    int pending = 2;
    SourceFunc resume = test_concurrent_sync_async.callback;
    core.sync.begin (active_source, (o, r) => {
        core.sync.end (r);
        pending--;
        if (pending == 0) resume ();
    });
    core.sync.begin (active_source, (o, r) => {
        core.sync.end (r);
        pending--;
        if (pending == 0) resume ();
    });
    yield;

    yield control_post ("set-mode", """{"sync_delay_ms": 0}""");
    var after = yield control_post ("inspect");
    var stats = after.get_object_member ("stats");
    int64 home_after = stats.get_int_member ("sync_home_calls");
    int64 depth1_count = stats.get_int_member ("calendar_propfind_depth1");
    int64 depth0_count = stats.get_int_member ("calendar_propfind_depth0");

    assert_cmpint ((int) (home_after - home_before), CompareOperator.EQ, 1);
    assert_cmpint ((int) depth1_count, CompareOperator.EQ, 0);
    assert_true (depth0_count > 0);
}

/* 5. sync-collection delta sync, section deletion, sync_finished signal, and 412 -> ETag fallback */
void test_sync_collection_and_etag_fallback () {
    var loop = new MainLoop ();
    test_sync_collection_async.begin ((obj, res) => {
        try {
            test_sync_collection_async.end (res);
        } catch (Error e) {
            error ("sync-collection/ETag test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_sync_collection_async () throws GLib.Error {
    // Remotely edit race-1 and remotely delete race-4 and section sec-1
    string remote_ics =
        "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VTODO\r\nUID:race-1\r\n" +
        "SUMMARY:Edited remotely on phone\r\nCATEGORIES:телефон\r\nSTATUS:NEEDS-ACTION\r\n" +
        "END:VTODO\r\nEND:VCALENDAR\r\n";
    var builder = new Json.Builder ();
    builder.begin_object ();
    builder.set_member_name ("calendar"); builder.add_string_value ("tasks");
    builder.set_member_name ("filename"); builder.add_string_value ("race-1.ics");
    builder.set_member_name ("ics"); builder.add_string_value (remote_ics);
    builder.end_object ();
    var gen = new Json.Generator ();
    gen.set_root (builder.get_root ());
    yield control_post ("remote-edit", gen.to_data (null));

    yield control_post ("remote-delete", """{"calendar": "tasks", "filename": "race-4.ics"}""");
    yield control_post ("remote-delete", """{"calendar": "tasks", "filename": "sec-1.ics"}""");

    bool finished_fired = false;
    ulong sig_id = tasks_project.sync_finished.connect (() => {
        finished_fired = true;
    });

    var client = Services.CalDAV.Core.get_default ().get_client (active_source);
    yield client.sync_tasklist (tasks_project, new GLib.Cancellable ());
    tasks_project.disconnect (sig_id);

    assert_true (finished_fired);
    assert_false (tasks_project.loading);
    assert_false (tasks_project.freeze_update);

    var edited = Services.Store.instance ().get_item ("race-1");
    assert_nonnull (edited);
    assert_cmpstr (edited.content, CompareOperator.EQ, "Edited remotely on phone");
    assert_cmpint (edited.labels.size, CompareOperator.EQ, 1);
    assert_cmpstr (edited.labels[0].name, CompareOperator.EQ, "телефон");

    assert_null (Services.Store.instance ().get_item ("race-4"));
    assert_null (Services.Store.instance ().get_section ("sec-1"));

    // Force sync-collection 412 -> verify automatic ETag sync fallback skips unchanged items
    var before_etag = yield control_post ("inspect");
    var get_before = before_etag.get_object_member ("stats").get_object_member ("get_counts");
    int64 rich_gets_before = get_before.has_member ("rich-1.ics") ? get_before.get_int_member ("rich-1.ics") : 0;

    yield control_post ("set-mode", """{"sync_collection_fail_412": true}""");
    yield client.sync_tasklist (tasks_project, new GLib.Cancellable ());
    yield control_post ("set-mode", """{"sync_collection_fail_412": false}""");

    var after_etag = yield control_post ("inspect");
    var get_after = after_etag.get_object_member ("stats").get_object_member ("get_counts");
    int64 rich_gets_after = get_after.has_member ("rich-1.ics") ? get_after.get_int_member ("rich-1.ics") : 0;
    assert_cmpint ((int) rich_gets_after, CompareOperator.EQ, (int) rich_gets_before);
    assert_true (after_etag.get_object_member ("stats").get_int_member ("etag_report_calls") >= 1);
}

/* 6. Conflict 412, complete_item on 200 OK & 412 merge-retry, MOVE 405 fallback */
void test_conflicts_complete_and_move_fallback () {
    var loop = new MainLoop ();
    test_conflicts_async.begin ((obj, res) => {
        try {
            test_conflicts_async.end (res);
        } catch (Error e) {
            error ("Conflicts/move test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_conflicts_async () throws GLib.Error {
    var client = Services.CalDAV.Core.get_default ().get_client (active_source);
    var it = Services.Store.instance ().get_item ("race-2");
    assert_nonnull (it);

    // Remote device edits race-2
    string remote_ics =
        "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VTODO\r\nUID:race-2\r\n" +
        "SUMMARY:Remote title from phone\r\nSTATUS:NEEDS-ACTION\r\n" +
        "END:VTODO\r\nEND:VCALENDAR\r\n";
    var builder = new Json.Builder ();
    builder.begin_object ();
    builder.set_member_name ("calendar"); builder.add_string_value ("tasks");
    builder.set_member_name ("filename"); builder.add_string_value ("race-2.ics");
    builder.set_member_name ("ics"); builder.add_string_value (remote_ics);
    builder.end_object ();
    var gen = new Json.Generator ();
    gen.set_root (builder.get_root ());
    yield control_post ("remote-edit", gen.to_data (null));

    // add_item with stale ETag must report 412 conflict cleanly
    it.content = "Local stale edit";
    var conflict_res = yield client.add_item (it, true);
    assert_false (conflict_res.status);
    assert_cmpint (conflict_res.error_code, CompareOperator.EQ, 412);

    // complete_item with stale ETag + server returning 200 OK must merge remote title and mark completed!
    yield control_post ("set-mode", """{"put_status": 200}""");
    it.checked = true;
    var comp_res = yield client.complete_item (it);
    assert_true (comp_res.status);
    yield control_post ("set-mode", """{"put_status": 204}""");

    var snap = yield control_post ("inspect");
    string merged_ics = snap.get_object_member ("calendars")
                            .get_object_member ("tasks")
                            .get_object_member ("items")
                            .get_object_member ("race-2.ics")
                            .get_string_member ("ics");
    assert_true ("Remote title from phone" in merged_ics);
    assert_true ("STATUS:COMPLETED" in merged_ics);

    // MOVE returning 405 -> fallback PUT+DELETE must keep destination and delete source!
    var mov = Services.Store.instance ().get_item ("race-3");
    assert_nonnull (mov);
    yield control_post ("set-mode", """{"move_405": true}""");
    var move_res = yield client.move_item (mov, second_project);
    assert_true (move_res.status);
    yield control_post ("set-mode", """{"move_405": false}""");

    var snap_move = yield control_post ("inspect");
    var src_items = snap_move.get_object_member ("calendars").get_object_member ("tasks").get_object_member ("items");
    var dst_items = snap_move.get_object_member ("calendars").get_object_member ("archive").get_object_member ("items");
    assert_false (src_items.has_member ("race-3.ics"));
    assert_true (dst_items.has_member ("race-3.ics"));
}

/* 7. Fault injection: 401 auth expired, 429 rate limit, 500 server error spinner cleanup */
void test_fault_injection () {
    var loop = new MainLoop ();
    test_faults_async.begin ((obj, res) => {
        try {
            test_faults_async.end (res);
        } catch (Error e) {
            error ("Fault injection test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_faults_async () throws GLib.Error {
    var core = Services.CalDAV.Core.get_default ();

    // 401 -> AUTH_EXPIRED
    yield control_post ("set-mode", """{"force_401": true}""");
    yield core.sync (active_source);
    assert_nonnull (active_source.sync_status);
    assert_true (active_source.sync_status.error_type == SyncErrorType.AUTH_EXPIRED);
    yield control_post ("set-mode", """{"force_401": false}""");

    // 429 -> SERVER_ERROR
    yield control_post ("set-mode", """{"force_429": true}""");
    yield core.sync (active_source);
    assert_nonnull (active_source.sync_status);
    assert_true (active_source.sync_status.error_type == SyncErrorType.SERVER_ERROR);
    yield control_post ("set-mode", """{"force_429": false}""");

    // 500 -> sync_tasklist must not leave project.loading / freeze_update stuck true
    bool finished_on_error = false;
    ulong sig_id = tasks_project.sync_finished.connect (() => {
        finished_on_error = true;
    });
    yield control_post ("set-mode", """{"force_500": true}""");
    var client = core.get_client (active_source);
    bool threw = false;
    try {
        yield client.sync_tasklist (tasks_project, new GLib.Cancellable ());
    } catch (Error e) {
        threw = true;
    }
    tasks_project.disconnect (sig_id);
    yield control_post ("set-mode", """{"force_500": false}""");

    assert_true (threw);
    assert_true (finished_on_error);
    assert_false (tasks_project.loading);
    assert_false (tasks_project.freeze_update);
}

/* 8. Server quirks: weak ETags (W/"..."), URL canonicalization (%40/@), and 307 redirects */
void test_server_quirks () {
    var loop = new MainLoop ();
    test_server_quirks_async.begin ((obj, res) => {
        try {
            test_server_quirks_async.end (res);
        } catch (Error e) {
            error ("Server quirks test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_server_quirks_async () throws GLib.Error {
    assert_cmpstr (Services.CalDAV.WebDAVClient.normalize_etag ("W/\"abc-1\""), CompareOperator.EQ, "\"abc-1\"");
    assert_cmpstr (
        Services.CalDAV.WebDAVClient.canonicalize_url ("https://Host.Example/dav/user%40mail.com/tasks/", true),
        CompareOperator.EQ,
        "https://host.example/dav/user@mail.com/tasks"
    );

    yield control_post ("set-mode", """{"weak_etags": true, "redirect_307": true, "sync_collection_fail_412": true}""");
    var client = Services.CalDAV.Core.get_default ().get_client (active_source);
    var rich = Services.Store.instance ().get_item ("rich-1");
    assert_nonnull (rich);

    // PUT across 307 redirect receiving W/"..." weak ETag must succeed and normalize stored ETag
    rich.content = "Updated via 307 + weak ETag";
    var res = yield client.add_item (rich, true);
    assert_true (res.status);
    assert_false (rich.etag.has_prefix ("W/"));
    assert_true (rich.etag != "");

    // ETag sync across 307 + weak ETag must match normalized ETag and skip re-downloading rich-1
    var before = yield control_post ("inspect");
    var gets_before = before.get_object_member ("stats").get_object_member ("get_counts");
    int64 rich_before = gets_before.has_member ("rich-1.ics") ? gets_before.get_int_member ("rich-1.ics") : 0;

    yield client.sync_tasklist (tasks_project, new GLib.Cancellable ());

    var after = yield control_post ("inspect");
    var gets_after = after.get_object_member ("stats").get_object_member ("get_counts");
    int64 rich_after = gets_after.has_member ("rich-1.ics") ? gets_after.get_int_member ("rich-1.ics") : 0;
    assert_cmpint ((int) rich_after, CompareOperator.EQ, (int) rich_before);

    yield control_post ("set-mode", """{"weak_etags": false, "redirect_307": false, "sync_collection_fail_412": false}""");
}

/* 9. Offline queue, 3-way field-level merge, delete-vs-remote-edit restore, and 403 stuck skip */
void test_offline_queue_and_3way_merge () {
    var loop = new MainLoop ();
    test_offline_queue_async.begin ((obj, res) => {
        try {
            test_offline_queue_async.end (res);
        } catch (Error e) {
            error ("Offline queue / 3-way merge test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_offline_queue_async () throws GLib.Error {
    var oq = Services.CalDAV.OfflineQueue.get_default ();
    oq.auto_reconnect_enabled = false;
    oq.reset_for_tests ();

    // A) Offline create + offline edit deduplication, and offline create + delete cancellation
    oq.mark_offline ();
    assert_true (oq.is_offline);

    var new_item = new Objects.Item ();
    new_item.id = "offline-new-1";
    new_item.project_id = tasks_project.id;
    new_item.content = "Created offline";
    tasks_project.add_item_if_not_exists (new_item);
    oq.enqueue_create (new_item);
    new_item.content = "Created and edited offline";
    Services.Store.instance ().update_item (new_item);
    oq.enqueue_update (new_item, "", "", false);

    var temp_item = new Objects.Item ();
    temp_item.id = "offline-temp-2";
    temp_item.project_id = tasks_project.id;
    temp_item.content = "Temp offline task";
    tasks_project.add_item_if_not_exists (temp_item);
    oq.enqueue_create (temp_item);
    oq.enqueue_delete (temp_item, "", "");
    Services.Store.instance ().delete_item (temp_item);

    // B) 3-way field-level merge on rich-1:
    // PC offline changes title, changes description, adds label "пк" and removes "срочно"
    // Phone remotely changes description (conflicting!) and adds label "телефон"
    var rich = Services.Store.instance ().get_item ("rich-1");
    assert_nonnull (rich);
    string rich_base_vtodo = rich.calendar_data;
    string rich_base_etag = rich.etag;

    rich.content = "PC Offline Title";
    rich.description = "PC offline note";
    var pc_labels = new GLib.SList<string> ();
    pc_labels.append ("работа");
    pc_labels.append ("пк");
    rich.check_labels (rich.get_labels_maps_from_caldav (pc_labels));
    Services.Store.instance ().update_item (rich);
    oq.enqueue_update (rich, rich_base_vtodo, rich_base_etag, false);

    // Simulate phone editing rich-1 on server while PC is offline (earlier LAST-MODIFIED)
    string phone_rich_ics =
        "BEGIN:VCALENDAR\r\nVERSION:2.0\r\n" +
        "BEGIN:VTIMEZONE\r\nTZID:Europe/Moscow\r\nBEGIN:STANDARD\r\nDTSTART:19700101T000000\r\nTZOFFSETFROM:+0300\r\nTZOFFSETTO:+0300\r\nEND:STANDARD\r\nEND:VTIMEZONE\r\n" +
        "BEGIN:VTODO\r\nUID:rich-1\r\nDTSTAMP:20261208T100000Z\r\nLAST-MODIFIED:20261208T100000Z\r\n" +
        "DTSTART:20261209T090000Z\r\nLOCATION:Москва, офис\r\nURL:https://example.com/spec/42\r\nX-CUSTOM-CLIENT:tasks-org\r\n" +
        "SUMMARY:Updated via 307 + weak ETag\r\n" +
        "DESCRIPTION:Phone remote note\r\n" +
        "CATEGORIES:работа,срочно,телефон\r\n" +
        "PRIORITY:1\r\nSTATUS:NEEDS-ACTION\r\nEND:VTODO\r\nEND:VCALENDAR\r\n";
    var b1 = new Json.Builder ();
    b1.begin_object ();
    b1.set_member_name ("calendar"); b1.add_string_value ("tasks");
    b1.set_member_name ("filename"); b1.add_string_value ("rich-1.ics");
    b1.set_member_name ("ics"); b1.add_string_value (phone_rich_ics);
    b1.end_object ();
    var g1 = new Json.Generator ();
    g1.set_root (b1.get_root ());
    yield control_post ("remote-edit", g1.to_data (null));

    // C) Offline delete vs remote edit on race-0: remote edit must win & restore task!
    var r0 = Services.Store.instance ().get_item ("race-0");
    assert_nonnull (r0);
    oq.enqueue_delete (r0, r0.calendar_data, r0.etag);
    Services.Store.instance ().delete_item (r0);

    string phone_r0_ics =
        "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nBEGIN:VTODO\r\nUID:race-0\r\n" +
        "SUMMARY:Important phone edit\r\nSTATUS:NEEDS-ACTION\r\nEND:VTODO\r\nEND:VCALENDAR\r\n";
    var b2 = new Json.Builder ();
    b2.begin_object ();
    b2.set_member_name ("calendar"); b2.add_string_value ("tasks");
    b2.set_member_name ("filename"); b2.add_string_value ("race-0.ics");
    b2.set_member_name ("ics"); b2.add_string_value (phone_r0_ics);
    b2.end_object ();
    var g2 = new Json.Generator ();
    g2.set_root (b2.get_root ());
    yield control_post ("remote-edit", g2.to_data (null));

    // Pending count must be 3 (offline-new-1 create, rich-1 update, race-0 delete; offline-temp-2 cancelled)
    assert_cmpint (oq.pending_count, CompareOperator.EQ, 3);

    // Reconnect and flush!
    bool flushed = yield oq.flush_source (active_source);
    assert_true (flushed);
    assert_cmpint (oq.pending_count, CompareOperator.EQ, 0);

    var snap = yield control_post ("inspect");
    var srv_items = snap.get_object_member ("calendars").get_object_member ("tasks").get_object_member ("items");

    // Verify offline-new-1 uploaded and offline-temp-2 never touched server
    assert_true (srv_items.has_member ("offline-new-1.ics"));
    assert_true ("Created and edited offline" in srv_items.get_object_member ("offline-new-1.ics").get_string_member ("ics"));
    assert_false (srv_items.has_member ("offline-temp-2.ics"));

    // Verify 3-way merge result on rich-1: PC title + BOTH descriptions + merged labels (работа, пк, телефон; no срочно)
    string merged_rich = srv_items.get_object_member ("rich-1.ics").get_string_member ("ics");
    assert_true ("SUMMARY:PC Offline Title" in merged_rich);
    assert_true ("Phone remote note" in merged_rich);
    assert_true ("PC offline note" in merged_rich);
    assert_true ("работа" in merged_rich);
    assert_true ("пк" in merged_rich);
    assert_true ("телефон" in merged_rich);
    assert_false ("срочно" in merged_rich);
    assert_true ("X-CUSTOM-CLIENT:tasks-org" in merged_rich);

    // Verify race-0 was NOT deleted on server and was restored locally
    assert_true (srv_items.has_member ("race-0.ics"));
    var restored_r0 = Services.Store.instance ().get_item ("race-0");
    assert_nonnull (restored_r0);
    assert_cmpstr (restored_r0.content, CompareOperator.EQ, "Important phone edit");

    // D) Permanent 403 marks stuck without blocking subsequent entries + skip_entry clears it
    yield control_post ("set-mode", """{"force_403_files": ["race-1.ics"]}""");
    var r1 = Services.Store.instance ().get_item ("race-1");
    var r2 = Services.Store.instance ().get_item ("race-2");
    assert_nonnull (r1);
    assert_nonnull (r2);
    r1.content = "Forbidden edit";
    oq.enqueue_update (r1, r1.calendar_data, r1.etag, false);
    r2.content = "Allowed edit after 403";
    oq.enqueue_update (r2, r2.calendar_data, r2.etag, false);

    yield oq.flush_source (active_source);
    yield control_post ("set-mode", """{"force_403_files": []}""");

    var snap403 = yield control_post ("inspect");
    string r2_ics = snap403.get_object_member ("calendars").get_object_member ("tasks")
                           .get_object_member ("items").get_object_member ("race-2.ics").get_string_member ("ics");
    assert_true ("Allowed edit after 403" in r2_ics);

    var remaining = oq.get_pending_entries ();
    assert_cmpint (remaining.size, CompareOperator.EQ, 1);
    assert_cmpstr (remaining[0].object_id, CompareOperator.EQ, "race-1");
    assert_true (remaining[0].stuck_error != "");

    oq.skip_entry (remaining[0].uuid);
    assert_cmpint (oq.pending_count, CompareOperator.EQ, 0);
}

void test_subtask_cache_invalidation () {
    var store = Services.Store.instance ();
    var proj = new Objects.Project ();
    proj.id = "subtask-proj";
    proj.name = "Subtask Proj";
    proj.source_id = SourceType.LOCAL.to_string ();
    store.insert_project (proj);

    var parent1 = new Objects.Item ();
    parent1.id = "parent-1";
    parent1.project_id = proj.id;
    parent1.content = "Parent 1";
    store.insert_item (parent1);

    var parent2 = new Objects.Item ();
    parent2.id = "parent-2";
    parent2.project_id = proj.id;
    parent2.content = "Parent 2";
    store.insert_item (parent2);

    // Prime the cached empty subitems list, matching ItemRow construction before subtasks exist.
    assert_cmpint (parent1.items.size, CompareOperator.EQ, 0);
    assert_cmpint (parent2.items.size, CompareOperator.EQ, 0);

    var sub = new Objects.Item ();
    sub.id = "sub-1";
    sub.project_id = proj.id;
    sub.parent_id = parent1.id;
    sub.content = "Subtask 1";
    store.insert_item (sub);

    // Newly inserted subtask must be visible on subsequent Item.items lookups (e.g. after view eviction).
    assert_cmpint (parent1.items.size, CompareOperator.EQ, 1);
    assert_cmpstr (parent1.items[0].id, CompareOperator.EQ, "sub-1");
    assert_cmpint (parent1.items_uncomplete.size, CompareOperator.EQ, 1);

    // Completing subtask invalidates items_uncomplete on parent.
    sub.checked = true;
    store.complete_item (sub, false);
    assert_cmpint (parent1.items_uncomplete.size, CompareOperator.EQ, 0);

    // Moving subtask to another parent invalidates both old and new parent caches.
    sub.checked = false;
    store.complete_item (sub, true);
    sub.parent_id = parent2.id;
    store.move_item (sub, proj.id, "", parent1.id);
    assert_cmpint (parent1.items.size, CompareOperator.EQ, 0);
    assert_cmpint (parent2.items.size, CompareOperator.EQ, 1);
    assert_cmpstr (parent2.items[0].id, CompareOperator.EQ, "sub-1");
}

void test_project_emoji_and_description_sync () {
    var loop = new MainLoop ();
    test_project_emoji_and_description_sync_async.begin ((obj, res) => {
        try {
            test_project_emoji_and_description_sync_async.end (res);
        } catch (Error e) {
            error ("Project emoji & description sync test failed: %s", e.message);
        }
        loop.quit ();
    });
    loop.run ();
}

async void test_project_emoji_and_description_sync_async () throws GLib.Error {
    assert_nonnull (active_source);
    assert_nonnull (tasks_project);

    var client = Services.CalDAV.Core.get_default ().get_client (active_source);
    var proj = tasks_project;

    // 1. Bare emoji with empty description -> server stores only "🎬"
    proj.icon_style = ProjectIconStyle.EMOJI;
    proj.emoji = "🎬";
    proj.description = "";
    var res1 = yield client.update_project (proj);
    assert_true (res1.status);

    var snap1 = yield control_post ("inspect");
    string srv_desc1 = snap1.get_object_member ("calendars").get_object_member ("tasks").get_string_member ("description");
    assert_cmpstr (srv_desc1, CompareOperator.EQ, "🎬");

    // 2. Multi-codepoint emoji + description -> single line "🛠️ Home lab"
    proj.emoji = "🛠️";
    proj.description = "Home lab";
    var res2 = yield client.update_project (proj);
    assert_true (res2.status);

    var snap2 = yield control_post ("inspect");
    string srv_desc2 = snap2.get_object_member ("calendars").get_object_member ("tasks").get_string_member ("description");
    assert_cmpstr (srv_desc2, CompareOperator.EQ, "🛠️ Home lab");

    // 3. Re-sync populates emoji & clean description from server
    proj.icon_style = ProjectIconStyle.PROGRESS;
    proj.emoji = "";
    proj.description = "";
    yield client.sync (active_source, new GLib.Cancellable ());
    assert_true (proj.icon_style == ProjectIconStyle.EMOJI);
    assert_cmpstr (proj.emoji, CompareOperator.EQ, "🛠️");
    assert_cmpstr (proj.description, CompareOperator.EQ, "Home lab");

    // 4. Disabling emoji clears it on server and on subsequent sync
    proj.icon_style = ProjectIconStyle.PROGRESS;
    proj.description = "";
    var res3 = yield client.update_project (proj);
    assert_true (res3.status);

    var snap3 = yield control_post ("inspect");
    string srv_desc3 = snap3.get_object_member ("calendars").get_object_member ("tasks").get_string_member ("description");
    assert_cmpstr (srv_desc3, CompareOperator.EQ, "");

    yield client.sync (active_source, new GLib.Cancellable ());
    assert_true (proj.icon_style == ProjectIconStyle.PROGRESS);
    assert_cmpstr (proj.emoji, CompareOperator.EQ, "");
    assert_cmpstr (proj.description, CompareOperator.EQ, "");
}

int main (string[] args) {
    Test.init (ref args);

    string? url = Environment.get_variable ("MOCK_CALDAV_URL");
    if (url == null || url == "") {
        error ("MOCK_CALDAV_URL environment variable is required");
    }
    mock_base_url = url;

    Services.Database.get_default ().init_database ();

    Test.add_func ("/caldav/initial_sync_and_vtodo_import", test_initial_sync_and_vtodo_import);
    Test.add_func ("/caldav/vtodo_roundtrip_preservation", test_vtodo_roundtrip_preservation);
    Test.add_func ("/caldav/concurrent_put_etag_isolation", test_concurrent_put_etag_isolation);
    Test.add_func ("/caldav/concurrent_sync_guard_and_depth0", test_concurrent_sync_guard_and_depth0);
    Test.add_func ("/caldav/sync_collection_and_etag_fallback", test_sync_collection_and_etag_fallback);
    Test.add_func ("/caldav/conflicts_complete_and_move_fallback", test_conflicts_complete_and_move_fallback);
    Test.add_func ("/caldav/fault_injection", test_fault_injection);
    Test.add_func ("/caldav/server_quirks", test_server_quirks);
    Test.add_func ("/caldav/offline_queue_and_3way_merge", test_offline_queue_and_3way_merge);
    Test.add_func ("/caldav/subtask_cache_invalidation", test_subtask_cache_invalidation);
    Test.add_func ("/caldav/project_emoji_and_description_sync", test_project_emoji_and_description_sync);

    return Test.run ();
}
