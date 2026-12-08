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

    // Future absolute VALARM imported during batched initial sync
    assert_cmpint (rich.reminders.size, CompareOperator.EQ, 1);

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

    return Test.run ();
}
