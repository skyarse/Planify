/*
 * Persistent CalDAV offline write queue, NetworkMonitor + exponential backoff,
 * and 3-way field-level VTODO conflict merge.
 */

public class Services.CalDAV.QueueEntryInfo : GLib.Object {
    public string uuid { get; construct; }
    public string object_id { get; construct; }
    public string op { get; construct; }
    public string title { get; construct; }
    public string source_id { get; construct; }
    public string stuck_error { get; construct; }

    public QueueEntryInfo (string uuid, string object_id, string op, string title, string source_id, string stuck_error) {
        Object (uuid: uuid, object_id: object_id, op: op, title: title, source_id: source_id, stuck_error: stuck_error);
    }
}

public class Services.CalDAV.OfflineQueue : GLib.Object {
    private static OfflineQueue? _instance;
    public static OfflineQueue get_default () {
        if (_instance == null) {
            _instance = new OfflineQueue ();
        }
        return _instance;
    }

    private const uint[] BACKOFF_SECONDS = { 15, 30, 60, 120, 300 };

    public bool is_offline { get; private set; default = false; }
    public bool is_flushing { get; private set; default = false; }
    public int pending_count { get; private set; default = 0; }
    public bool auto_reconnect_enabled { get; set; default = true; }

    public signal void status_changed ();

    private uint backoff_timeout_id = 0;
    private uint network_grace_timeout_id = 0;
    private int backoff_index = 0;
    private ulong network_signal_id = 0;

    construct {
        var monitor = GLib.NetworkMonitor.get_default ();
        network_signal_id = monitor.network_changed.connect ((available) => {
            if (!auto_reconnect_enabled || !has_caldav_sources ()) {
                return;
            }
            if (!available) {
                mark_offline ();
            } else if (is_offline || pending_count > 0) {
                if (network_grace_timeout_id != 0) {
                    GLib.Source.remove (network_grace_timeout_id);
                }
                // Brief grace period after link-up so DNS/VPN routes settle before probing.
                network_grace_timeout_id = Timeout.add_seconds (2, () => {
                    network_grace_timeout_id = 0;
                    probe_and_flush.begin ();
                    return GLib.Source.REMOVE;
                });
            }
        });
    }

    public void initialize () {
        refresh_pending_count ();
        var monitor = GLib.NetworkMonitor.get_default ();
        if (has_caldav_sources () && !monitor.get_network_available ()) {
            is_offline = true;
            status_changed ();
        } else if (pending_count > 0 && auto_reconnect_enabled) {
            schedule_backoff ();
        }
    }

    public void reset_for_tests () {
        cancel_timers ();
        is_offline = false;
        is_flushing = false;
        backoff_index = 0;
        refresh_pending_count ();
        status_changed ();
    }

    private void cancel_timers () {
        if (backoff_timeout_id != 0) {
            GLib.Source.remove (backoff_timeout_id);
            backoff_timeout_id = 0;
        }
        if (network_grace_timeout_id != 0) {
            GLib.Source.remove (network_grace_timeout_id);
            network_grace_timeout_id = 0;
        }
    }

    private bool has_caldav_sources () {
        if (!Services.Database.get_default ().is_opened) {
            return false;
        }
        foreach (var src in Services.Store.instance ().sources) {
            if (src.source_type == SourceType.CALDAV) {
                return true;
            }
        }
        return false;
    }

    public static bool is_network_error (int error_code, string? error_message) {
        if (error_code == 400 || error_code == 401 || error_code == 403 ||
            error_code == 404 || error_code == 405 || error_code == 409 ||
            error_code == 412 || error_code == 429) {
            return false;
        }
        string msg = (error_message ?? "").down ();
        if ("http 400" in msg || "http 401" in msg || "http 403" in msg ||
            "http 404" in msg || "http 405" in msg || "http 409" in msg ||
            "http 412" in msg || "http 429" in msg) {
            return false;
        }
        if ("http 500" in msg || "http 502" in msg || "http 503" in msg || "http 504" in msg ||
            "request failed" in msg || "could not connect" in msg || "connection refused" in msg ||
            "timed out" in msg || "timeout" in msg || "unreachable" in msg ||
            "name or service not known" in msg || "temporary failure" in msg ||
            "network" in msg || "socket" in msg || "broken pipe" in msg) {
            return true;
        }
        return false;
    }

    public void mark_offline () {
        bool changed = !is_offline;
        is_offline = true;
        if (auto_reconnect_enabled) {
            schedule_backoff ();
        }
        if (changed) {
            status_changed ();
        }
    }

    public void mark_online () {
        backoff_index = 0;
        if (backoff_timeout_id != 0 && pending_count == 0) {
            GLib.Source.remove (backoff_timeout_id);
            backoff_timeout_id = 0;
        }
        if (is_offline) {
            is_offline = false;
            status_changed ();
        }
    }

    private void schedule_backoff () {
        if (backoff_timeout_id != 0) {
            return;
        }
        int idx = int.min (backoff_index, BACKOFF_SECONDS.length - 1);
        uint delay = BACKOFF_SECONDS[idx];
        backoff_timeout_id = Timeout.add_seconds (delay, () => {
            backoff_timeout_id = 0;
            if (backoff_index < BACKOFF_SECONDS.length - 1) {
                backoff_index++;
            }
            probe_and_flush.begin ();
            return GLib.Source.REMOVE;
        });
    }

    public void refresh_pending_count () {
        if (!Services.Database.get_default ().is_opened) {
            pending_count = 0;
            return;
        }
        int count = 0;
        foreach (var q in Services.Database.get_default ().get_all_queue ()) {
            if (q.query.has_prefix ("caldav:")) {
                count++;
            }
        }
        pending_count = count;
    }

    public Gee.ArrayList<QueueEntryInfo> get_pending_entries () {
        var list = new Gee.ArrayList<QueueEntryInfo> ();
        if (!Services.Database.get_default ().is_opened) {
            return list;
        }
        foreach (var q in Services.Database.get_default ().get_all_queue ()) {
            if (!q.query.has_prefix ("caldav:")) {
                continue;
            }
            var obj = parse_args (q.args);
            string op = q.query.substring (7);
            string title = (obj != null && obj.has_member ("title")) ? obj.get_string_member ("title") : q.object_id;
            string stuck = (obj != null && obj.has_member ("stuck_error")) ? obj.get_string_member ("stuck_error") : "";
            list.add (new QueueEntryInfo (q.uuid, q.object_id, op, title, q.source_id, stuck));
        }
        return list;
    }

    public void skip_entry (string uuid) {
        Services.Database.get_default ().remove_queue (uuid);
        refresh_pending_count ();
        status_changed ();
    }

    private Objects.Queue? find_existing_for_item (string item_id) {
        foreach (var q in Services.Database.get_default ().get_all_queue ()) {
            if (q.query.has_prefix ("caldav:") && q.object_id == item_id) {
                return q;
            }
        }
        return null;
    }

    private static string build_args_json (string title, string base_vtodo, string base_etag, string ical_url,
                                           string project_id, string dest_project_id, int64 timestamp_utc,
                                           string stuck_error = "") {
        var b = new Json.Builder ();
        b.begin_object ();
        b.set_member_name ("title"); b.add_string_value (title);
        b.set_member_name ("base_vtodo"); b.add_string_value (base_vtodo);
        b.set_member_name ("base_etag"); b.add_string_value (base_etag);
        b.set_member_name ("ical_url"); b.add_string_value (ical_url);
        b.set_member_name ("project_id"); b.add_string_value (project_id);
        b.set_member_name ("dest_project_id"); b.add_string_value (dest_project_id);
        b.set_member_name ("timestamp_utc"); b.add_int_value (timestamp_utc);
        b.set_member_name ("stuck_error"); b.add_string_value (stuck_error);
        b.end_object ();
        var g = new Json.Generator ();
        g.set_root (b.get_root ());
        return g.to_data (null);
    }

    private static Json.Object? parse_args (string args) {
        if (args == null || args == "") {
            return null;
        }
        try {
            var p = new Json.Parser ();
            p.load_from_data (args, -1);
            var root = p.get_root ();
            if (root != null && root.get_node_type () == Json.NodeType.OBJECT) {
                return root.get_object ();
            }
        } catch (Error e) {
            return null;
        }
        return null;
    }

    public void enqueue_create (Objects.Item item) {
        if (item.project == null) return;
        var q = find_existing_for_item (item.id) ?? new Objects.Queue ();
        if (q.uuid == "") {
            q.uuid = Util.get_default ().generate_id ();
            q.date_added = new GLib.DateTime.now_utc ().format_iso8601 ();
        }
        q.object_id = item.id;
        q.query = "caldav:create";
        q.source_id = item.project.source_id;
        q.args = build_args_json (
            item.content ?? "", "", "", "", item.project_id, "",
            new GLib.DateTime.now_utc ().to_unix ()
        );
        Services.Database.get_default ().insert_queue (q);
        refresh_pending_count ();
        status_changed ();
    }

    public void enqueue_update (Objects.Item item, string base_vtodo, string base_etag, bool is_complete = false) {
        if (item.project == null) return;
        var existing = find_existing_for_item (item.id);
        string kept_base = base_vtodo;
        string kept_etag = base_etag;
        string kept_url = item.ical_url;
        string target_query = is_complete ? "caldav:complete" : "caldav:update";

        if (existing != null) {
            var prev = parse_args (existing.args);
            if (existing.query == "caldav:create") {
                target_query = "caldav:create";
                kept_base = "";
                kept_etag = "";
                kept_url = "";
            } else if (prev != null) {
                // Keep the original pre-offline base VTODO & ETag for accurate 3-way merge
                if (prev.has_member ("base_vtodo") && prev.get_string_member ("base_vtodo") != "") {
                    kept_base = prev.get_string_member ("base_vtodo");
                }
                if (prev.has_member ("base_etag") && prev.get_string_member ("base_etag") != "") {
                    kept_etag = prev.get_string_member ("base_etag");
                }
                if (prev.has_member ("ical_url") && prev.get_string_member ("ical_url") != "") {
                    kept_url = prev.get_string_member ("ical_url");
                }
                if (existing.query == "caldav:update") {
                    target_query = "caldav:update";
                }
            }
        }

        var q = existing ?? new Objects.Queue ();
        if (q.uuid == "") {
            q.uuid = Util.get_default ().generate_id ();
            q.date_added = new GLib.DateTime.now_utc ().format_iso8601 ();
        }
        q.object_id = item.id;
        q.query = target_query;
        q.source_id = item.project.source_id;
        q.args = build_args_json (
            item.content ?? "", kept_base, kept_etag, kept_url, item.project_id, "",
            new GLib.DateTime.now_utc ().to_unix ()
        );
        Services.Database.get_default ().insert_queue (q);
        refresh_pending_count ();
        status_changed ();
    }

    public void enqueue_delete (Objects.Item item, string base_vtodo, string base_etag) {
        if (item.project == null) return;
        var existing = find_existing_for_item (item.id);
        if (existing != null && existing.query == "caldav:create") {
            // Item was created offline and never uploaded; dropping the queued create is sufficient.
            Services.Database.get_default ().remove_queue (existing.uuid);
            refresh_pending_count ();
            status_changed ();
            return;
        }

        string kept_base = base_vtodo;
        string kept_etag = base_etag;
        string kept_url = item.ical_url;
        if (existing != null) {
            var prev = parse_args (existing.args);
            if (prev != null) {
                if (prev.has_member ("base_vtodo") && prev.get_string_member ("base_vtodo") != "") {
                    kept_base = prev.get_string_member ("base_vtodo");
                }
                if (prev.has_member ("base_etag") && prev.get_string_member ("base_etag") != "") {
                    kept_etag = prev.get_string_member ("base_etag");
                }
                if (prev.has_member ("ical_url") && prev.get_string_member ("ical_url") != "") {
                    kept_url = prev.get_string_member ("ical_url");
                }
            }
        }

        var q = existing ?? new Objects.Queue ();
        if (q.uuid == "") {
            q.uuid = Util.get_default ().generate_id ();
            q.date_added = new GLib.DateTime.now_utc ().format_iso8601 ();
        }
        q.object_id = item.id;
        q.query = "caldav:delete";
        q.source_id = item.project.source_id;
        q.args = build_args_json (
            item.content ?? "", kept_base, kept_etag, kept_url, item.project_id, "",
            new GLib.DateTime.now_utc ().to_unix ()
        );
        Services.Database.get_default ().insert_queue (q);
        refresh_pending_count ();
        status_changed ();
    }

    public void enqueue_move (Objects.Item item, string dest_project_id, string base_vtodo, string base_etag) {
        if (item.project == null) return;
        var existing = find_existing_for_item (item.id);
        if (existing != null && existing.query == "caldav:create") {
            enqueue_create (item);
            return;
        }

        string kept_base = base_vtodo;
        string kept_etag = base_etag;
        string kept_url = item.ical_url;
        if (existing != null) {
            var prev = parse_args (existing.args);
            if (prev != null) {
                if (prev.has_member ("base_vtodo") && prev.get_string_member ("base_vtodo") != "") {
                    kept_base = prev.get_string_member ("base_vtodo");
                }
                if (prev.has_member ("base_etag") && prev.get_string_member ("base_etag") != "") {
                    kept_etag = prev.get_string_member ("base_etag");
                }
                if (prev.has_member ("ical_url") && prev.get_string_member ("ical_url") != "") {
                    kept_url = prev.get_string_member ("ical_url");
                }
            }
        }

        var q = existing ?? new Objects.Queue ();
        if (q.uuid == "") {
            q.uuid = Util.get_default ().generate_id ();
            q.date_added = new GLib.DateTime.now_utc ().format_iso8601 ();
        }
        q.object_id = item.id;
        q.query = "caldav:move";
        q.source_id = item.project.source_id;
        q.args = build_args_json (
            item.content ?? "", kept_base, kept_etag, kept_url, item.project_id, dest_project_id,
            new GLib.DateTime.now_utc ().to_unix ()
        );
        Services.Database.get_default ().insert_queue (q);
        refresh_pending_count ();
        status_changed ();
    }

    public async void retry_now () {
        backoff_index = 0;
        cancel_timers ();
        yield probe_and_flush ();
    }

    public async bool probe_and_flush () {
        if (is_flushing) {
            return false;
        }
        var caldav_sources = new Gee.ArrayList<Objects.Source> ();
        foreach (var src in Services.Store.instance ().sources) {
            if (src.source_type == SourceType.CALDAV) {
                caldav_sources.add (src);
            }
        }
        if (caldav_sources.size == 0) {
            mark_online ();
            return true;
        }

        bool any_reachable = false;
        bool any_unreachable = false;
        foreach (var src in caldav_sources) {
            var client = Services.CalDAV.Core.get_default ().get_client (src);
            bool ok = yield client.probe_connection (src.caldav_data.calendar_home_url);
            if (ok) {
                any_reachable = true;
                yield flush_source (src);
            } else {
                any_unreachable = true;
            }
        }

        if (any_unreachable && !any_reachable) {
            mark_offline ();
            return false;
        }

        if (!any_unreachable) {
            mark_online ();
            foreach (var src in caldav_sources) {
                yield Services.CalDAV.Core.get_default ().sync (src);
            }
        }
        return any_reachable;
    }

    public async bool flush_source (Objects.Source source) {
        if (is_flushing) {
            return false;
        }
        var entries = new Gee.ArrayList<Objects.Queue> ();
        foreach (var q in Services.Database.get_default ().get_all_queue (source.id)) {
            if (q.query.has_prefix ("caldav:")) {
                entries.add (q);
            }
        }
        if (entries.size == 0) {
            return true;
        }

        is_flushing = true;
        status_changed ();
        bool all_ok = true;

        try {
            var client = Services.CalDAV.Core.get_default ().get_client (source);
            foreach (var q in entries) {
                var args = parse_args (q.args);
                if (args == null) {
                    Services.Database.get_default ().remove_queue (q.uuid);
                    continue;
                }
                string stuck = args.has_member ("stuck_error") ? args.get_string_member ("stuck_error") : "";
                if (stuck != "") {
                    continue;
                }

                string op = q.query.substring (7);
                string base_vtodo = args.has_member ("base_vtodo") ? args.get_string_member ("base_vtodo") : "";
                string base_etag = args.has_member ("base_etag") ? args.get_string_member ("base_etag") : "";
                string ical_url = args.has_member ("ical_url") ? args.get_string_member ("ical_url") : "";
                string project_id = args.has_member ("project_id") ? args.get_string_member ("project_id") : "";
                string dest_project_id = args.has_member ("dest_project_id") ? args.get_string_member ("dest_project_id") : "";
                int64 local_ts = args.has_member ("timestamp_utc") ? args.get_int_member ("timestamp_utc") : 0;
                string title = args.has_member ("title") ? args.get_string_member ("title") : q.object_id;

                HttpResponse res = new HttpResponse ();
                if (op == "create") {
                    var item = Services.Store.instance ().get_item (q.object_id);
                    if (item == null || item.project == null) {
                        Services.Database.get_default ().remove_queue (q.uuid);
                        continue;
                    }
                    res = yield client.add_item (item, false);
                    if (res.status) {
                        Services.Store.instance ().update_item (item);
                    }
                } else if (op == "update" || op == "complete") {
                    var item = Services.Store.instance ().get_item (q.object_id);
                    if (item == null || item.project == null) {
                        Services.Database.get_default ().remove_queue (q.uuid);
                        continue;
                    }
                    string target_url = item.ical_url != "" ? item.ical_url : ical_url;
                    if (target_url == "") {
                        res = yield client.add_item (item, false);
                    } else {
                        res = yield client.put_vtodo_with_etag (target_url, item.to_vtodo (), base_etag);
                        if (res.status) {
                            item.extra_data = Util.generate_extra_data (target_url, res.data ?? "", item.to_vtodo ());
                            Services.Store.instance ().update_item (item);
                        } else if (res.error_code == 412) {
                            res = yield resolve_conflict_three_way (client, item, target_url, base_vtodo, local_ts);
                        }
                    }
                } else if (op == "delete") {
                    if (ical_url == "") {
                        Services.Database.get_default ().remove_queue (q.uuid);
                        continue;
                    }
                    res = yield client.delete_url_if_match (ical_url, base_etag);
                    if (!res.status && res.error_code == 412) {
                        // Another device edited this task while we were offline: restore it instead of deleting.
                        try {
                            var remote = yield client.fetch_vtodo_ex (ical_url);
                            var proj = Services.Store.instance ().get_project (project_id);
                            if (remote != null && proj != null) {
                                string fresh_etag = WebDAVClient.normalize_etag (remote.etag);
                                var restored = new Objects.Item.from_vtodo (remote.body, ical_url, proj.id);
                                restored.extra_data = Util.generate_extra_data (ical_url, fresh_etag, remote.body);
                                proj.add_item_if_not_exists (restored);
                                restored.sync_reminders_from_calendar_data ();
                                Services.EventBus.get_default ().send_toast (
                                    Util.get_default ().create_toast (_("Task \"%s\" was edited on another device and restored").printf (restored.content))
                                );
                            }
                            res.status = true;
                        } catch (Error e) {
                            res.error = e.message;
                        }
                    }
                } else if (op == "move") {
                    var item = Services.Store.instance ().get_item (q.object_id);
                    var dest_proj = Services.Store.instance ().get_project (dest_project_id);
                    if (item == null || dest_proj == null) {
                        Services.Database.get_default ().remove_queue (q.uuid);
                        continue;
                    }
                    res = yield client.move_item (item, dest_proj);
                    if (res.status) {
                        Services.Store.instance ().update_item (item);
                    }
                }

                if (res.status) {
                    Services.Database.get_default ().remove_queue (q.uuid);
                } else if (is_network_error (res.error_code, res.error)) {
                    mark_offline ();
                    all_ok = false;
                    break;
                } else if (res.error_code == 400 || res.error_code == 403) {
                    // Mark permanently rejected entry as stuck so remaining entries still flush.
                    q.args = build_args_json (title, base_vtodo, base_etag, ical_url, project_id, dest_project_id, local_ts, res.error ?? "HTTP %d".printf (res.error_code));
                    Services.Database.get_default ().insert_queue (q);
                    all_ok = false;
                } else {
                    all_ok = false;
                }
            }
        } finally {
            is_flushing = false;
            refresh_pending_count ();
            status_changed ();
        }

        return all_ok;
    }

    private struct VTodoSnapshot {
        public string content;
        public string description;
        public string due_sig;
        public int priority;
        public bool checked;
        public string completed_at;
        public bool pinned;
        public string section_id;
        public string parent_id;
        public Gee.HashSet<string> labels;
        public int64 modified_utc;
    }

    private static VTodoSnapshot extract_snapshot (string? ics, string? http_last_modified = null) {
        var snap = VTodoSnapshot ();
        snap.content = "";
        snap.description = "";
        snap.due_sig = "";
        snap.priority = Constants.PRIORITY_4;
        snap.checked = false;
        snap.completed_at = "";
        snap.pinned = false;
        snap.section_id = "";
        snap.parent_id = "";
        snap.labels = new Gee.HashSet<string> ();
        snap.modified_utc = 0;

        if (ics == null || ics == "") {
            return snap;
        }
        ICal.Component? cal = ICal.Parser.parse_string (ics);
        if (cal == null) return snap;
        ICal.Component? vtodo = cal.get_first_component (ICal.ComponentKind.VTODO_COMPONENT);
        if (vtodo == null) return snap;

        snap.content = vtodo.get_summary () ?? "";
        snap.description = vtodo.get_description () ?? "";

        var prio_prop = vtodo.get_first_property (ICal.PropertyKind.PRIORITY_PROPERTY);
        if (prio_prop != null) {
            int p = prio_prop.get_priority ();
            if (p >= 1 && p <= 4) snap.priority = Constants.PRIORITY_1;
            else if (p == 5) snap.priority = Constants.PRIORITY_2;
            else if (p > 5 && p <= 9) snap.priority = Constants.PRIORITY_3;
        }

        var due_prop = vtodo.get_first_property (ICal.PropertyKind.DUE_PROPERTY);
        var rrule_prop = vtodo.get_first_property (ICal.PropertyKind.RRULE_PROPERTY);
        string due_str = due_prop != null ? (due_prop.get_value_as_string () ?? "") : "";
        string rrule_str = rrule_prop != null ? (rrule_prop.get_value_as_string () ?? "") : "";
        snap.due_sig = "%s|%s".printf (due_str, rrule_str);

        var pct = vtodo.get_first_property (ICal.PropertyKind.PERCENTCOMPLETE_PROPERTY);
        snap.checked = (vtodo.get_status () == ICal.PropertyStatus.COMPLETED) || (pct != null && pct.get_percentcomplete () == 100);

        ICal.Property? xp = vtodo.get_first_property (ICal.PropertyKind.X_PROPERTY);
        while (xp != null) {
            if (xp.get_x_name () == "X-PINNED" && xp.get_value_as_string () != null) {
                snap.pinned = bool.parse (xp.get_value_as_string ());
                break;
            }
            xp = vtodo.get_next_property (ICal.PropertyKind.X_PROPERTY);
        }

        var rel = vtodo.get_first_property (ICal.PropertyKind.RELATEDTO_PROPERTY);
        if (rel != null) {
            string rid = rel.get_relatedto () ?? "";
            if (Services.Store.instance ().get_section (rid) != null) {
                snap.section_id = rid;
            } else {
                snap.parent_id = rid;
            }
        }

        ICal.Property? cat = vtodo.get_first_property (ICal.PropertyKind.CATEGORIES_PROPERTY);
        while (cat != null) {
            string? raw = cat.get_categories ();
            if (raw != null && raw.strip () != "") {
                foreach (var part in raw.split (",")) {
                    string c = part.strip ();
                    if (c != "") snap.labels.add (c);
                }
            }
            cat = vtodo.get_next_property (ICal.PropertyKind.CATEGORIES_PROPERTY);
        }

        // Determine remote modification timestamp: LAST-MODIFIED -> HTTP Last-Modified -> DTSTAMP
        var lm_prop = vtodo.get_first_property (ICal.PropertyKind.LASTMODIFIED_PROPERTY);
        if (lm_prop != null && !lm_prop.get_lastmodified ().is_null_time ()) {
            snap.modified_utc = (int64) lm_prop.get_lastmodified ().as_timet ();
        }
        if (snap.modified_utc <= 0 && http_last_modified != null && http_last_modified.strip () != "") {
            var dt = Soup.date_time_new_from_http_string (http_last_modified);
            if (dt != null) {
                snap.modified_utc = dt.to_unix ();
            }
        }
        if (snap.modified_utc <= 0) {
            var dtstamp = vtodo.get_dtstamp ();
            if (!dtstamp.is_null_time ()) {
                snap.modified_utc = (int64) dtstamp.as_timet ();
            }
        }

        return snap;
    }

    private async HttpResponse resolve_conflict_three_way (CalDAVClient client, Objects.Item local_item,
                                                           string url, string base_vtodo, int64 local_ts) {
        HttpResponse response = new HttpResponse ();
        try {
            var remote_res = yield client.fetch_vtodo_ex (url);
            if (remote_res == null) {
                response.error_code = 412;
                response.error = "Failed to fetch remote VTODO during 412 merge";
                return response;
            }
            string fresh_etag = WebDAVClient.normalize_etag (remote_res.etag);
            string local_vtodo = local_item.to_vtodo ();

            var base_snap = extract_snapshot (base_vtodo);
            var local_snap = extract_snapshot (local_vtodo);
            var remote_snap = extract_snapshot (remote_res.body, remote_res.last_modified);
            bool local_newer = (local_ts >= remote_snap.modified_utc);

            // Capture local values before loading remote into local_item
            string local_content = local_item.content ?? "";
            string local_desc = local_item.description ?? "";
            int local_prio = local_item.priority;
            bool local_checked = local_item.checked;
            string local_completed_at = local_item.completed_at ?? "";
            bool local_pinned = local_item.pinned;
            string local_section = local_item.section_id ?? "";
            string local_parent = local_item.parent_id ?? "";
            var local_due = local_item.due.duplicate ();

            // Start from remote VTODO (preserves third-party properties, VTIMEZONE, remote fields)
            local_item.update_from_vtodo (remote_res.body, url);
            local_item.extra_data = Util.generate_extra_data (url, fresh_etag, remote_res.body);

            // 1. Title (3-way + LWW)
            bool title_local_chg = (local_snap.content != base_snap.content);
            bool title_remote_chg = (remote_snap.content != base_snap.content);
            if (title_local_chg && !title_remote_chg) {
                local_item.content = local_content;
            } else if (title_local_chg && title_remote_chg && local_snap.content != remote_snap.content && local_newer) {
                local_item.content = local_content;
            }

            // 2. Description (3-way + non-destructive concatenation on true conflict)
            bool desc_local_chg = (local_snap.description != base_snap.description);
            bool desc_remote_chg = (remote_snap.description != base_snap.description);
            if (desc_local_chg && !desc_remote_chg) {
                local_item.description = local_desc;
            } else if (desc_local_chg && desc_remote_chg && local_snap.description != remote_snap.description) {
                if (remote_snap.description != "" && local_desc != "") {
                    local_item.description = "%s\n\n---\n%s".printf (remote_snap.description, local_desc);
                } else if (local_desc != "") {
                    local_item.description = local_desc;
                }
            }

            // 3. Due date & RRULE (3-way + LWW)
            bool due_local_chg = (local_snap.due_sig != base_snap.due_sig);
            bool due_remote_chg = (remote_snap.due_sig != base_snap.due_sig);
            if ((due_local_chg && !due_remote_chg) ||
                (due_local_chg && due_remote_chg && local_snap.due_sig != remote_snap.due_sig && local_newer)) {
                local_item.due = local_due;
            }

            // 4. Priority (3-way + LWW)
            bool prio_local_chg = (local_snap.priority != base_snap.priority);
            bool prio_remote_chg = (remote_snap.priority != base_snap.priority);
            if ((prio_local_chg && !prio_remote_chg) ||
                (prio_local_chg && prio_remote_chg && local_snap.priority != remote_snap.priority && local_newer)) {
                local_item.priority = local_prio;
            }

            // 5. Checked / completed (3-way + LWW)
            bool chk_local_chg = (local_snap.checked != base_snap.checked);
            bool chk_remote_chg = (remote_snap.checked != base_snap.checked);
            if ((chk_local_chg && !chk_remote_chg) ||
                (chk_local_chg && chk_remote_chg && local_snap.checked != remote_snap.checked && local_newer)) {
                local_item.checked = local_checked;
                local_item.completed_at = local_completed_at;
            }

            // 6. Pinned (3-way + LWW)
            bool pin_local_chg = (local_snap.pinned != base_snap.pinned);
            bool pin_remote_chg = (remote_snap.pinned != base_snap.pinned);
            if ((pin_local_chg && !pin_remote_chg) ||
                (pin_local_chg && pin_remote_chg && local_snap.pinned != remote_snap.pinned && local_newer)) {
                local_item.pinned = local_pinned;
            }

            // 7. Section / Parent (3-way + LWW)
            bool rel_local_chg = (local_snap.section_id != base_snap.section_id || local_snap.parent_id != base_snap.parent_id);
            bool rel_remote_chg = (remote_snap.section_id != base_snap.section_id || remote_snap.parent_id != base_snap.parent_id);
            if ((rel_local_chg && !rel_remote_chg) || (rel_local_chg && rel_remote_chg && local_newer)) {
                local_item.section_id = local_section;
                local_item.parent_id = local_parent;
            }

            // 8. Labels (3-way set merge: keep additions from both sides, honor explicit removals)
            var merged_label_names = new GLib.SList<string> ();
            var all_names = new Gee.HashSet<string> ();
            foreach (var n in base_snap.labels) all_names.add (n);
            foreach (var n in local_snap.labels) all_names.add (n);
            foreach (var n in remote_snap.labels) all_names.add (n);

            foreach (var name in all_names) {
                bool in_base = base_snap.labels.contains (name);
                bool in_local = local_snap.labels.contains (name);
                bool in_remote = remote_snap.labels.contains (name);
                bool keep = false;
                if (in_base) {
                    keep = in_local && in_remote;
                } else {
                    keep = in_local || in_remote;
                }
                if (keep) {
                    merged_label_names.append (name);
                }
            }
            local_item.check_labels (local_item.get_labels_maps_from_caldav (merged_label_names));

            // Push merged VTODO with fresh ETag
            string merged_body = local_item.to_vtodo ();
            var put_res = yield client.put_vtodo_with_etag (url, merged_body, fresh_etag);
            if (put_res.status) {
                local_item.extra_data = Util.generate_extra_data (url, put_res.data ?? fresh_etag, merged_body);
                Services.Store.instance ().update_item (local_item);
                response.status = true;
            } else {
                response = put_res;
            }
        } catch (Error e) {
            response.error_code = e.code;
            response.error = e.message;
        }
        return response;
    }
}
