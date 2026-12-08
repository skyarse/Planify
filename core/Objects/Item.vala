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

public class Objects.Item : Objects.BaseObject {
    public string content { get; set; default = ""; }
    public string description { get; set; default = ""; }
    public string added_at { get; set; default = new GLib.DateTime.now_local ().to_string (); }
    public string completed_at { get; set; default = ""; }
    public string updated_at { get; set; default = ""; }
    public string calendar_event_uid { get; set; default = ""; }
    public string deadline_date { get; set; default = ""; }

    string _section_id = "";
    public string section_id {
        get { return _section_id; }
        set {
            _section_id = value;
            _section = null;
        }
    }

    string _project_id = "";
    public string project_id {
        get { return _project_id; }
        set {
            _project_id = value;
            _project = null;
        }
    }

    string _parent_id = "";
    public string parent_id {
        get { return _parent_id; }
        set {
            _parent_id = value;
            _parent = null;
        }
    }
    public string extra_data { get; set; default = ""; }
    public ItemType item_type { get; set; default = ItemType.TASK; }
    public string responsible_uid { get; set; default = ""; }

    public Objects.DueDate due { get; set; default = new Objects.DueDate (); }
    public Gee.ArrayList<Objects.Label> labels { get; set; default = new Gee.ArrayList<Objects.Label> (); }

    public Gee.ArrayList<Objects.Label> get_labels_list () {
        Gee.ArrayList<Objects.Label> return_value = new Gee.ArrayList<Objects.Label> ();

        foreach (Objects.Label label in labels) {
            return_value.add (label);
        }

        return return_value;
    }

    public int priority { get; set; default = Constants.PRIORITY_4; }

    public bool activate_name_editable { get; set; default = false; }

    string _short_content;
    public string short_content {
        get {
            _short_content = Util.get_default ().get_short_name (content);
            return _short_content;
        }
    }

    public string priority_icon {
        get {
            if (priority == Constants.PRIORITY_1) {
                return "planner-priority-1";
            } else if (priority == Constants.PRIORITY_2) {
                return "planner-priority-2";
            } else if (priority == Constants.PRIORITY_3) {
                return "planner-priority-3";
            } else {
                return "planner-flag";
            }
        }
    }

    public string priority_color {
        get {
            if (priority == Constants.PRIORITY_1) {
                return "#ff7066";
            } else if (priority == Constants.PRIORITY_2) {
                return "#ff9914";
            } else if (priority == Constants.PRIORITY_3) {
                return "#5297ff";
            } else {
                return "@text_color";
            }
        }
    }

    public string priority_text {
        get {
            if (priority == Constants.PRIORITY_1) {
                return _("Priority 1: high");
            } else if (priority == Constants.PRIORITY_2) {
                return _("Priority 2: medium");
            } else if (priority == Constants.PRIORITY_3) {
                return _("Priority 3: low");
            } else {
                return _("Priority 4: none");
            }
        }
    }

    public int child_order { get; set; default = 0; }
    public int day_order { get; set; default = 0; }
    public bool checked { get; set; default = false; }
    public bool is_deleted { get; set; default = false; }
    public bool is_trash { get; set; default = false; }

    private bool _collapsed = false;
    public bool collapsed {
        get {
            return _collapsed;
        }

        set {
            _collapsed = value;
            collapsed_change ();
        }
    }

    public bool pinned { get; set; default = false; }
    public string pinned_icon {
        get {
            return pinned ? "planner-pin-tack" : "planner-pinned";
        }
    }

    public bool completed {
        get {
            return checked;
        }
    }

    public bool has_due {
        get {
            return due != null && due.datetime != null;
        }
    }

    public bool has_time {
        get {
            if (due.datetime == null) {
                return false;
            }

            return Utils.Datetime.has_time (due.datetime);
        }
    }

    GLib.DateTime _completed_date;
    public GLib.DateTime completed_date {
        get {
            _completed_date = Utils.Datetime.get_date_from_string (completed_at);
            return _completed_date;
        }
    }

    public bool has_parent {
        get {
            return _parent_id != null && _parent_id != "";
        }
    }

    public bool has_section {
        get {
            return _section_id != null && _section_id != "";
        }
    }

    bool _show_item = true;
    public bool show_item {
        set {
            _show_item = value;
            show_item_changed ();
        }

        get {
            return _show_item;
        }
    }

    string ? _extra_data_key = null;
    Json.Object ? _extra_data_object = null;

    private Json.Object ? get_extra_data_object () {
        if (_extra_data_key != extra_data) {
            _extra_data_object = Utils.JsonUtils.get_object (extra_data);
            _extra_data_key = extra_data;
        }

        return _extra_data_object;
    }

    private string get_extra_data_member (string member) {
        var json_object = get_extra_data_object ();

        if (json_object != null && json_object.has_member (member) && !json_object.get_null_member (member)) {
            return json_object.get_string_member (member);
        }

        return "";
    }

    string _ical_url = "";
    public string ical_url {
        get {
            var json_object = get_extra_data_object ();

            // Nothing writes "ics" any more; kept for databases written by older versions.
            if (json_object != null && json_object.has_member ("ics")) {
                _ical_url = "%s/%s".printf (project.calendar_url, json_object.get_string_member ("ics"));
            } else {
                _ical_url = get_extra_data_member ("ical_url");
            }
            return _ical_url;
        }
    }

    string _calendar_data = "";
    public string calendar_data {
        get {
            _calendar_data = get_extra_data_member ("calendar-data");
            return _calendar_data;
        }
    }

    string _etag = "";
    public string etag {
        get {
            _etag = get_extra_data_member ("etag");
            return _etag;
        }
    }

    GLib.DateTime _added_datetime;
    string _added_at_cached = "";
    public GLib.DateTime added_datetime {
        get {
            if (_added_at_cached != added_at) {
                _added_datetime = new GLib.DateTime.from_iso8601 (added_at, new GLib.TimeZone.local ());
                _added_at_cached = added_at;
            }
            return _added_datetime;
        }
    }

    GLib.DateTime _updated_datetime;
    string _updated_at_cached = "";
    public GLib.DateTime updated_datetime {
        get {
            if (_updated_at_cached != updated_at) {
                _updated_datetime = new GLib.DateTime.from_iso8601 (updated_at, new GLib.TimeZone.local ());
                _updated_at_cached = updated_at;
            }
            return _updated_datetime;
        }
    }

    GLib.DateTime? _deadline_datetime;
    string _deadline_date_cached = "";
    public GLib.DateTime? deadline_datetime {
        get {
            if (!has_deadline) {
                return null;
            }
            if (_deadline_date_cached != deadline_date) {
                _deadline_datetime = new GLib.DateTime.from_iso8601 (deadline_date, new GLib.TimeZone.local ());
                _deadline_date_cached = deadline_date;
            }
            return _deadline_datetime;
        }
    }

    public bool has_deadline {
        get {
            return deadline_date != "";
        }
    }

    Json.Builder _builder;
    public Json.Builder builder {
        get {
            if (_builder == null) {
                _builder = new Json.Builder ();
            }

            return _builder;
        }
    }

    Objects.Item ? _parent;
    public Objects.Item parent {
        get {
            if (_parent == null && _parent_id != null && _parent_id != "") {
                _parent = Services.Store.instance ().get_item (_parent_id);
            }
            return _parent;
        }
    }

    Objects.Project ? _project;
    public Objects.Project project {
        get {
            if (_project == null && _project_id != null && _project_id != "") {
                _project = Services.Store.instance ().get_project (_project_id);
            }
            return _project;
        }
    }

    Objects.Section ? _section;
    public Objects.Section section {
        get {
            if (_section == null && _section_id != null && _section_id != "") {
                _section = Services.Store.instance ().get_section (_section_id);
            }
            return _section;
        }
    }

    Gee.ArrayList<Objects.Item> _items;
    bool _items_loaded = false;
    public Gee.ArrayList<Objects.Item> items {
        get {
            if (!_items_loaded) {
                _items = Services.Store.instance ().get_subitems (this);
                _items.sort ((a, b) => {
                    if (a.child_order > b.child_order) return 1;
                    if (a.child_order == b.child_order) return 0;
                    return -1;
                });
                _items_loaded = true;
            }
            return _items;
        }
    }

    public void invalidate_subitems () {
        _items_loaded = false;
        _items_uncomplete = null;
    }

    Gee.ArrayList<Objects.Item> _items_uncomplete;
    public Gee.ArrayList<Objects.Item> items_uncomplete {
        get {
            if (_items_uncomplete == null) {
                _items_uncomplete = Services.Store.instance ().get_subitems_uncomplete (this);
            }
            return _items_uncomplete;
        }
    }

    Gee.ArrayList<Objects.Reminder> _reminders;
    public Gee.ArrayList<Objects.Reminder> reminders {
        get {
            _reminders = Services.Store.instance ().get_reminders_by_item (this);
            return _reminders;
        }
    }

    Gee.ArrayList<Objects.Attachment> _attachments;
    public Gee.ArrayList<Objects.Attachment> attachments {
        get {
            _attachments = Services.Store.instance ().get_attachments_by_item (this);
            return _attachments;
        }
    }

    public signal void item_label_added (Objects.Label label);
    public signal void item_label_deleted (Objects.Label label);
    public signal void item_added (Objects.Item item);
    public signal void reminder_added (Objects.Reminder reminder);
    public signal void reminder_deleted (Objects.Reminder reminder);
    public signal void show_item_changed ();
    public signal void collapsed_change ();
    public signal void attachment_added (Objects.Attachment attachment);
    public signal void attachment_deleted (Objects.Attachment attachment);
    public signal void pin_updated ();

    public Item.from_json (Json.Node node) {
        id = node.get_object ().get_string_member ("id");
        project_id = node.get_object ().get_string_member ("project_id");
        content = node.get_object ().get_string_member ("content");
        description = node.get_object ().get_string_member ("description");
        checked = node.get_object ().get_boolean_member ("checked");
        priority = (int32) node.get_object ().get_int_member ("priority");
        is_deleted = node.get_object ().get_boolean_member ("is_deleted");
        added_at = node.get_object ().get_string_member ("added_at");
        labels = get_labels_from_json (node);
        child_order = (int32) node.get_object ().get_int_member ("child_order");

        if (!node.get_object ().get_null_member ("section_id")) {
            section_id = node.get_object ().get_string_member ("section_id");
        } else {
            section_id = "";
        }

        if (!node.get_object ().get_null_member ("parent_id")) {
            parent_id = node.get_object ().get_string_member ("parent_id");
        } else {
            parent_id = "";
        }

        if (!node.get_object ().get_null_member ("completed_at")) {
            completed_at = node.get_object ().get_string_member ("completed_at");
        } else {
            completed_at = "";
        }

        if (!node.get_object ().get_null_member ("due")) {
            due.update_from_todoist_json (node.get_object ().get_object_member ("due"));
        } else {
            due.reset ();
        }

        if (!node.get_object ().get_null_member ("responsible_uid")) {
            responsible_uid = node.get_object ().get_string_member ("responsible_uid");
        } else {
            responsible_uid = "";
        }

    }

    public void update_from_json (Json.Node node) {
        project_id = node.get_object ().get_string_member ("project_id");
        content = node.get_object ().get_string_member ("content");
        description = node.get_object ().get_string_member ("description");
        checked = node.get_object ().get_boolean_member ("checked");
        priority = (int32) node.get_object ().get_int_member ("priority");
        is_deleted = node.get_object ().get_boolean_member ("is_deleted");
        added_at = node.get_object ().get_string_member ("added_at");
        check_labels (get_labels_maps_from_json (node));
        child_order = (int32) node.get_object ().get_int_member ("child_order");

        if (!node.get_object ().get_null_member ("section_id")) {
            section_id = node.get_object ().get_string_member ("section_id");
        } else {
            section_id = "";
        }

        if (!node.get_object ().get_null_member ("parent_id")) {
            parent_id = node.get_object ().get_string_member ("parent_id");
        } else {
            parent_id = "";
        }

        if (!node.get_object ().get_null_member ("completed_at")) {
            completed_at = node.get_object ().get_string_member ("completed_at");
        } else {
            completed_at = "";
        }

        if (!node.get_object ().get_null_member ("due")) {
            due.update_from_todoist_json (node.get_object ().get_object_member ("due"));
        } else {
            due.reset ();
        }

        if (!node.get_object ().get_null_member ("responsible_uid")) {
            responsible_uid = node.get_object ().get_string_member ("responsible_uid");
        } else {
            responsible_uid = "";
        }
    }

    public Item.from_import_json (Json.Node node, Gee.ArrayList<Objects.Label> _labels = new Gee.ArrayList<Objects.Label> ()) {
        id = node.get_object ().get_string_member ("id");
        content = node.get_object ().get_string_member ("content");
        description = node.get_object ().get_string_member ("description");
        added_at = node.get_object ().get_string_member ("added_at");
        completed_at = node.get_object ().get_string_member ("completed_at");
        updated_at = node.get_object ().get_string_member ("updated_at");
        section_id = node.get_object ().get_string_member ("section_id");
        project_id = node.get_object ().get_string_member ("project_id");
        parent_id = node.get_object ().get_string_member ("parent_id");
        priority = (int32) node.get_object ().get_int_member ("priority");
        child_order = (int32) node.get_object ().get_int_member ("child_order");
        checked = node.get_object ().get_boolean_member ("checked");
        is_deleted = node.get_object ().get_boolean_member ("is_deleted");
        day_order = (int32) node.get_object ().get_int_member ("day_order");
        due.update_from_json (Services.Database.get_default ().get_due_parameter (node.get_object ().get_string_member ("due")));
        collapsed = node.get_object ().get_boolean_member ("collapsed");
        pinned = node.get_object ().get_boolean_member ("pinned");

        if (_labels.size <= 0) {
            labels = get_labels_from_json (node);
        } else {
            labels = get_labels_from_labels_json (node, _labels);
        }

        if (node.get_object ().has_member ("deadline_date")) {
            deadline_date = node.get_object ().get_string_member ("deadline_date");
        }

        if (node.get_object ().has_member ("item_type")) {
            item_type = ItemType.parse (node.get_object ().get_string_member ("item_type"));
        }

        if (node.get_object ().has_member ("extra_data")) {
            extra_data = node.get_object ().get_string_member ("extra_data");
        }
    }

    public Item.from_vtodo (string data, string _ical_url, string _project_id) {
        project_id = _project_id;
        patch_from_vtodo (data, _ical_url);
    }

    public void update_from_vtodo (string data, string _ical_url) {
        patch_from_vtodo (data, _ical_url, true);
    }

    private void patch_from_vtodo (string data, string _ical_url, bool is_update = false) {
        ICal.Component? ical = ICal.Parser.parse_string (data);
        if (ical == null) {
            return;
        }
        ICal.Component? ical_vtodo = ical.get_first_component (ICal.ComponentKind.VTODO_COMPONENT);
        if (ical_vtodo == null) {
            return;
        }

        id = ical_vtodo.get_uid () ?? "";
        content = ical_vtodo.get_summary () ?? "";

        if (ical_vtodo.get_description () != null) {
            description = ical_vtodo.get_description ();
        } else if (is_update) {
            description = "";
        }

        ICal.Property ? priority_property = ical_vtodo.get_first_property (ICal.PropertyKind.PRIORITY_PROPERTY);
        if (priority_property != null) {
            int _priority = priority_property.get_priority ();
            if (_priority <= 0) {
                priority = Constants.PRIORITY_4;
            } else if (_priority >= 1 && _priority <= 4) {
                priority = Constants.PRIORITY_1;
            } else if (_priority == 5) {
                priority = Constants.PRIORITY_2;
            } else if (_priority > 5 && _priority <= 9) {
                priority = Constants.PRIORITY_3;
            } else {
                priority = Constants.PRIORITY_4;
            }
        } else {
            priority = Constants.PRIORITY_4;
        }

        var vtodo_due = ical_vtodo.get_due ();
        if (!vtodo_due.is_null_time ()) {
            due.date = Utils.Datetime.ical_to_date_time_local (vtodo_due).to_string ();
        } else if (is_update) {
            due.reset ();
        }

        ICal.Property ? rrule_property = ical_vtodo.get_first_property (ICal.PropertyKind.RRULE_PROPERTY);
        if (rrule_property != null) {
            Utils.Datetime.recurrence_to_due (rrule_property.get_rrule (), due);
        } else if (is_update) {
            due.is_recurring = false;
            due.recurrency_type = RecurrencyType.NONE;
            due.recurrency_interval = 0;
            due.recurrency_weeks = "";
            due.recurrency_count = 0;
            due.recurrency_end = "";
            due.recurrency_last_day_of_month = false;
        }

        ICal.Property ? related_to_property = ical_vtodo.get_first_property (ICal.PropertyKind.RELATEDTO_PROPERTY);
        if (related_to_property != null) {
            string related_id = related_to_property.get_relatedto ();
            ICal.ParameterReltype reltype = ICal.ParameterReltype.PARENT;
            ICal.Parameter ? reltype_parameter = related_to_property.get_first_parameter (ICal.ParameterKind.RELTYPE_PARAMETER);

            if (reltype_parameter != null) {
                reltype = reltype_parameter.get_reltype ();
            }

            if (related_id == id) {
                warning ("Item/Task %s has a direct self-reference", id);
                parent_id = "";
                section_id = "";
            } else {
                // Check if RELATED-TO points to a section or a parent item
                Objects.Section ? related_section = Services.Store.instance ().get_section (related_id);
                if (related_section != null) {
                    section_id = related_id;
                    parent_id = "";
                } else if (reltype == ICal.ParameterReltype.PARENT) {
                    parent_id = related_id;
                    section_id = "";
                }
            }
        } else {
            parent_id = "";
            section_id = "";
        }

        ICal.Property ? percent_property = ical_vtodo.get_first_property (ICal.PropertyKind.PERCENTCOMPLETE_PROPERTY);
        bool is_percent_complete = percent_property != null && percent_property.get_percentcomplete () == 100;

        if (ical_vtodo.get_status () == ICal.PropertyStatus.COMPLETED || is_percent_complete) {
            checked = true;
            ICal.Property ? completed_property = ical_vtodo.get_first_property (ICal.PropertyKind.COMPLETED_PROPERTY);
            if (completed_property != null && !completed_property.get_completed ().is_null_time ()) {
                completed_at = Utils.Datetime.get_date_only (
                    Utils.Datetime.ical_to_date_time_local (completed_property.get_completed ())
                ).to_string ();
            } else {
                completed_at = Utils.Datetime.get_date_only (new GLib.DateTime.now_local ()).to_string ();
            }
        } else {
            checked = false;
            completed_at = "";
        }

        ICal.Property ? sort_order_property = find_x_property (ical_vtodo, "X-APPLE-SORT-ORDER");
        if (sort_order_property != null) {
            var sort_order_str = sort_order_property.get_value_as_string ();
            if (sort_order_str != null) {
                child_order = int.parse (sort_order_str);
            }
        } else {
            // Items without an X-APPLE-SORT-ORDER must use the time in seconds
            // since 2001-01-01-00:00:00 (978307200L) as their sort order
           ICal.Property ? created_property = ical_vtodo.get_first_property (ICal.PropertyKind.CREATED_PROPERTY);
            if (created_property != null) {
                var create_time = (long) created_property.get_created ().as_timet ();
                child_order = (int)(create_time - 978307200L);
            } else {
                // TODO should probably emit a warning that manual sorting will not work?
            }
        }

        ICal.Property ? pinned_property = find_x_property (ical_vtodo, "X-PINNED");
        if (pinned_property != null) {
            var pinned_str = pinned_property.get_value_as_string ();
            if (pinned_str != null) {
                pinned = bool.parse (pinned_str);
            }
        } else {
            pinned = false;
        }

        extra_data = Util.generate_extra_data (_ical_url, "", ical.as_ical_string ());

        if (is_update) {
            sync_reminders_from_vtodo (ical_vtodo);
        }

        var vtodo_categories = get_vtodo_categories (ical_vtodo);
        if (is_update) {
            check_labels (get_labels_maps_from_caldav (vtodo_categories));
        } else {
            labels = get_caldav_categories (vtodo_categories);
        }
    }

    private static GLib.SList<string> get_vtodo_categories (ICal.Component vtodo) {
        var result = new GLib.SList<string> ();
        ICal.Property? prop = vtodo.get_first_property (ICal.PropertyKind.CATEGORIES_PROPERTY);
        while (prop != null) {
            string? raw = prop.get_categories ();
            if (raw != null && raw.strip () != "") {
                var current = new StringBuilder ();
                bool escaped = false;
                for (int i = 0; i < raw.length; i++) {
                    char c = raw[i];
                    if (escaped) {
                        current.append_c (c);
                        escaped = false;
                    } else if (c == '\\') {
                        escaped = true;
                    } else if (c == ',') {
                        string cat = current.str.strip ();
                        if (cat != "") {
                            result.append (cat);
                        }
                        current.truncate (0);
                    } else {
                        current.append_c (c);
                    }
                }
                string last = current.str.strip ();
                if (last != "") {
                    result.append (last);
                }
            }
            prop = vtodo.get_next_property (ICal.PropertyKind.CATEGORIES_PROPERTY);
        }
        return result;
    }

    private static ICal.Property ? find_x_property (ICal.Component component, string x_name) {
        ICal.Property ? prop = component.get_first_property (ICal.PropertyKind.X_PROPERTY);
        while (prop != null) {
            if (prop.get_x_name () == x_name) {
                return prop;
            }
            prop = component.get_next_property (ICal.PropertyKind.X_PROPERTY);
        }
        return null;
    }

    public void sync_reminders_from_calendar_data () {
        if (calendar_data == null || calendar_data == "") {
            return;
        }
        ICal.Component? vcal = ICal.Parser.parse_string (calendar_data);
        if (vcal == null) {
            return;
        }
        ICal.Component? vtodo = vcal.get_first_component (ICal.ComponentKind.VTODO_COMPONENT);
        if (vtodo != null) {
            sync_reminders_from_vtodo (vtodo);
        }
    }

    private static bool parse_relative_trigger_minutes (ICal.Property trigger_prop, out int minutes_before) {
        minutes_before = 0;
        ICal.Parameter? value_param = trigger_prop.get_first_parameter (ICal.ParameterKind.VALUE_PARAMETER);
        if (value_param != null && value_param.get_value () == ICal.ParameterValue.DATETIME) {
            return false;
        }
        string? raw = trigger_prop.get_value_as_string ();
        if (raw == null) {
            return false;
        }
        string s = raw.strip ().up ();
        if (s == "PT0S" || s == "-PT0S" || s == "P0D" || s == "PT0M" || s == "-PT0M") {
            minutes_before = 0;
            return true;
        }
        if (!s.has_prefix ("-P")) {
            // Only manage at-or-before-due relative reminders; preserve positive/exotic offsets untouched
            return false;
        }
        string body = s.substring (2);
        int total_minutes = 0;
        int current_num = 0;
        bool has_digits = false;
        bool in_time = false;
        for (int i = 0; i < body.length; i++) {
            char c = body[i];
            if (c == 'T') {
                in_time = true;
            } else if (c >= '0' && c <= '9') {
                current_num = current_num * 10 + (int) (c - '0');
                has_digits = true;
            } else if (has_digits) {
                if (!in_time && c == 'W') {
                    total_minutes += current_num * 7 * 24 * 60;
                } else if (!in_time && c == 'D') {
                    total_minutes += current_num * 24 * 60;
                } else if (in_time && c == 'H') {
                    total_minutes += current_num * 60;
                } else if (in_time && c == 'M') {
                    total_minutes += current_num;
                } else if (in_time && c == 'S') {
                    total_minutes += (current_num + 30) / 60;
                } else {
                    return false;
                }
                current_num = 0;
                has_digits = false;
            } else {
                return false;
            }
        }
        if (has_digits) {
            return false;
        }
        minutes_before = total_minutes;
        return true;
    }

    private static string format_relative_trigger (int minutes_before) {
        if (minutes_before <= 0) {
            return "PT0S";
        }
        if (minutes_before % (24 * 60) == 0) {
            return "-P%dD".printf (minutes_before / (24 * 60));
        }
        if (minutes_before % 60 == 0) {
            return "-PT%dH".printf (minutes_before / 60);
        }
        return "-PT%dM".printf (minutes_before);
    }

    public void sync_reminders_from_vtodo (ICal.Component vtodo) {
        var server_datetimes = new Gee.HashSet<string> ();
        var server_relative_offsets = new Gee.HashSet<int> ();

        ICal.Component ? valarm = vtodo.get_first_component (ICal.ComponentKind.VALARM_COMPONENT);
        while (valarm != null) {
            ICal.Property ? trigger_prop = valarm.get_first_property (ICal.PropertyKind.TRIGGER_PROPERTY);
            if (trigger_prop != null) {
                ICal.Parameter ? value_param = trigger_prop.get_first_parameter (ICal.ParameterKind.VALUE_PARAMETER);
                bool is_datetime = value_param != null && value_param.get_value () == ICal.ParameterValue.DATETIME;

                if (is_datetime) {
                    var trigger = trigger_prop.get_trigger ();
                    if (trigger != null) {
                        var trigger_time = trigger.get_time ();
                        if (!trigger_time.is_null_time ()) {
                            var dt = Utils.Datetime.ical_to_date_time_local (trigger_time);
                            if (dt.compare (new GLib.DateTime.now_local ()) > 0) {
                                server_datetimes.add (dt.to_string ());

                                var reminder = new Objects.Reminder ();
                                reminder.id = Util.get_default ().generate_id (reminder);
                                reminder.item_id = id;
                                reminder.reminder_type = ReminderType.ABSOLUTE;
                                reminder.due.date = dt.to_string ();
                                add_reminder_if_not_exists (reminder, id != "");
                            }
                        }
                    }
                } else {
                    int rel_minutes = 0;
                    if (parse_relative_trigger_minutes (trigger_prop, out rel_minutes)) {
                        server_relative_offsets.add (rel_minutes);
                        var reminder = new Objects.Reminder ();
                        reminder.id = Util.get_default ().generate_id (reminder);
                        reminder.item_id = id;
                        reminder.reminder_type = ReminderType.RELATIVE;
                        reminder.mm_offset = rel_minutes;
                        add_reminder_if_not_exists (reminder, id != "");
                    }
                }
            }
            valarm = vtodo.get_next_component (ICal.ComponentKind.VALARM_COMPONENT);
        }

        var existing_snapshot = new Gee.ArrayList<Objects.Reminder> ();
        foreach (var existing in reminders) {
            existing_snapshot.add (existing);
        }

        foreach (var existing in existing_snapshot) {
            if (existing.reminder_type == ReminderType.ABSOLUTE &&
                existing.datetime != null &&
                !server_datetimes.contains (existing.datetime.to_string ())) {
                existing.delete ();
            } else if (existing.reminder_type == ReminderType.RELATIVE &&
                       !server_relative_offsets.contains (existing.mm_offset)) {
                existing.delete ();
            }
        }
    }

    private Gee.ArrayList<Objects.Label> get_caldav_categories (GLib.SList<string> categories_list) {
        Gee.ArrayList<Objects.Label> return_value = new Gee.ArrayList<Objects.Label> ();
        var seen_ids = new Gee.HashSet<string> ();
        string src_id = project != null ? project.source_id : "";

        foreach (string category in categories_list) {
            Objects.Label label = Services.Store.instance ().get_label_by_name (category, true, src_id);
            if (label == null) {
                label = new Objects.Label ();
                label.id = Util.get_default ().generate_id (label);
                label.name = category;
                label.color = Util.get_default ().get_random_color ();
                label.source_id = src_id;
                Services.Store.instance ().insert_label (label);
            }

            if (!seen_ids.contains (label.id)) {
                seen_ids.add (label.id);
                return_value.add (label);
            }
        }

        return return_value;
    }

    public void check_labels (Gee.HashMap<string, Objects.Label> new_labels) {
        foreach (var entry in new_labels.entries) {
            if (get_label (entry.key) == null) {
                add_label_if_not_exists (entry.value);
            }
        }

        foreach (var label in get_labels_list ()) {
            if (!new_labels.has_key (label.id)) {
                delete_item_label (label.id);
            }
        }
    }

    public Gee.ArrayList<Objects.Label> get_labels_from_json (Json.Node node) {
        Gee.ArrayList<Objects.Label> return_value = new Gee.ArrayList<Objects.Label> ();
        foreach (unowned Json.Node element in node.get_object ().get_array_member ("labels").get_elements ()) {
            Objects.Label label = Services.Store.instance ().get_label_by_name (element.get_string (), true, project.source_id);
            return_value.add (label);
        }
        return return_value;
    }

    public Gee.ArrayList<Objects.Label> get_labels_from_labels_json (Json.Node node, Gee.ArrayList<Objects.Label> labels_list) {
        Gee.ArrayList<Objects.Label> return_value = new Gee.ArrayList<Objects.Label> ();
        foreach (unowned Json.Node element in node.get_object ().get_array_member ("labels").get_elements ()) {
            Objects.Label label = get_label_by_name (element.get_string (), labels_list);
            return_value.add (label);
        }
        return return_value;
    }

    private Objects.Label ? get_label_by_name (string name, Gee.ArrayList<Objects.Label> labels_list) {
        foreach (var label in labels_list) {
            if (label.name.down () == name.down ()) {
                return label;
            }
        }

        return null;
    }

    public Gee.HashMap<string, Objects.Label> get_labels_maps_from_json (Json.Node node) {
        Gee.HashMap<string, Objects.Label> return_value = new Gee.HashMap<string, Objects.Label> ();
        foreach (unowned Json.Node element in node.get_object ().get_array_member ("labels").get_elements ()) {
            Objects.Label label = Services.Store.instance ().get_label_by_name (element.get_string (), true, project.source_id);
            return_value[label.id] = label;
        }
        return return_value;
    }

    public Gee.HashMap<string, Objects.Label> get_labels_maps_from_caldav (GLib.SList<string> categories_list) {
        Gee.HashMap<string, Objects.Label> return_value = new Gee.HashMap<string, Objects.Label> ();
        string src_id = project != null ? project.source_id : "";

        foreach (string category in categories_list) {
            Objects.Label label = Services.Store.instance ().get_label_by_name (category, true, src_id);
            if (label == null) {
                label = new Objects.Label ();
                label.id = Util.get_default ().generate_id (label);
                label.name = category;
                label.color = Util.get_default ().get_random_color ();
                label.source_id = src_id;
                Services.Store.instance ().insert_label (label);
            }

            return_value[label.id] = label;
        }

        return return_value;
    }

    public void set_section (Objects.Section section) {
        _section = section;
    }

    public void set_parent (Objects.Item item) {
        _parent = item;
    }

    public void set_project (Objects.Project project) {
        _project = project;
    }

    public override string get_add_json (string temp_id, string uuid) {
        return get_update_json (uuid, temp_id);
    }

    public string get_check_json (string uuid, string type, string? sync_token = null) {
        builder.reset ();

        builder.begin_object ();

        if (sync_token != null) {
            builder.set_member_name ("sync_token");
            builder.add_string_value (sync_token);
            builder.set_member_name ("resource_types");
            builder.begin_array ();
            builder.add_string_value ("items");
            builder.end_array ();
        }

        builder.set_member_name ("commands");

        builder.begin_array ();
        builder.begin_object ();

        // Set type
        builder.set_member_name ("type");
        builder.add_string_value (type);

        builder.set_member_name ("uuid");
        builder.add_string_value (uuid);

        builder.set_member_name ("args");
        builder.begin_object ();

        builder.set_member_name ("id");
        builder.add_string_value (id);

        builder.end_object ();
        builder.end_object ();
        builder.end_array ();
        builder.end_object ();

        Json.Generator generator = new Json.Generator ();
        Json.Node root = builder.get_root ();
        generator.set_root (root);

        return generator.to_data (null);
    }

    public void update_local () {
        Services.Store.instance ().update_item (this, "");
    }

    public void update (string update_id = "") {
        if (update_timeout_id != 0) {
            GLib.Source.remove (update_timeout_id);
        }

        update_timeout_id = Timeout.add (Constants.UPDATE_TIMEOUT, () => {
            update_timeout_id = 0;
            _do_update (update_id, false);
            return GLib.Source.REMOVE;
        });
    }

    public void update_async_timeout (string update_id = "") {
        if (update_timeout_id != 0) {
            GLib.Source.remove (update_timeout_id);
        }

        update_timeout_id = Timeout.add (Constants.UPDATE_TIMEOUT, () => {
            update_timeout_id = 0;
            _do_update (update_id, true);
            return GLib.Source.REMOVE;
        });
    }

    public void update_async (string update_id = "") {
        _do_update (update_id, true);
    }

    public void reload_from_persisted_state () {
        Objects.Item? persisted = Services.Database.get_default ().get_item_by_id (id);
        if (persisted != null) {
            content = persisted.content;
            description = persisted.description;
            priority = persisted.priority;
            pinned = persisted.pinned;
            checked = persisted.checked;
            completed_at = persisted.completed_at;
            due = persisted.due.duplicate ();
            section_id = persisted.section_id;
            parent_id = persisted.parent_id;
            labels = persisted.labels;
            extra_data = persisted.extra_data;
            updated ("");
            Services.Store.instance ().item_updated (this, "");
        }
    }

    private void _do_update (string update_id, bool show_loading) {
        if (show_loading) loading = true;

        if (project.source_type == SourceType.LOCAL) {
            Services.Store.instance ().update_item (this, update_id);
            if (show_loading) loading = false;
        } else if (project.source_type == SourceType.TODOIST) {
            Services.Todoist.get_default ().update.begin (this, (obj, res) => {
                Services.Todoist.get_default ().update.end (res);
                Services.Store.instance ().update_item (this, update_id);
                if (show_loading) loading = false;
            });
        } else if (project.source_type == SourceType.CALDAV) {
            if (project.is_deck) {
                _update_deck.begin (update_id);
            } else {
                var offline_q = Services.CalDAV.OfflineQueue.get_default ();
                string base_vtodo = calendar_data;
                string base_etag = etag;
                if (offline_q.is_offline) {
                    Services.Store.instance ().update_item (this, update_id);
                    offline_q.enqueue_update (this, base_vtodo, base_etag, false);
                    if (show_loading) loading = false;
                    return;
                }
                var caldav_client = Services.CalDAV.Core.get_default ().get_client (project.source);
                caldav_client.add_item.begin (this, true, (obj, res) => {
                    HttpResponse response = caldav_client.add_item.end (res);

                    if (response.status) {
                        offline_q.mark_online ();
                        Services.Store.instance ().update_item (this, update_id);
                    } else if (Services.CalDAV.OfflineQueue.is_network_error (response.error_code, response.error)) {
                        offline_q.mark_offline ();
                        Services.Store.instance ().update_item (this, update_id);
                        offline_q.enqueue_update (this, base_vtodo, base_etag, false);
                    } else if (response.error_code == 412) {
                        reload_from_persisted_state ();
                        Services.EventBus.get_default ().send_conflict_toast (project.source);
                    } else {
                        reload_from_persisted_state ();
                        Services.EventBus.get_default ().send_error_toast (response.error_code, response.error ?? _("Failed to update task on CalDAV server"));
                    }

                    if (show_loading) loading = false;
                });
            }
        }
    }

    public void update_pin (bool _pinned) {
        pinned = _pinned;
        _update_pin ();
    }

    private void _update_pin () {
        if (project.source_type == SourceType.CALDAV) {
            if (project.is_deck) {
                _update_deck.begin ("");
                Services.Store.instance ().update_item_pin (this);
            } else {
                var offline_q = Services.CalDAV.OfflineQueue.get_default ();
                string base_vtodo = calendar_data;
                string base_etag = etag;
                if (offline_q.is_offline) {
                    Services.Store.instance ().update_item_pin (this);
                    offline_q.enqueue_update (this, base_vtodo, base_etag, false);
                    return;
                }
                loading = true;
                var caldav_client = Services.CalDAV.Core.get_default ().get_client (project.source);
                caldav_client.add_item.begin (this, true, (obj, res) => {
                    HttpResponse response = caldav_client.add_item.end (res);

                    if (response.status) {
                        offline_q.mark_online ();
                        Services.Store.instance ().update_item_pin (this);
                    } else if (Services.CalDAV.OfflineQueue.is_network_error (response.error_code, response.error)) {
                        offline_q.mark_offline ();
                        Services.Store.instance ().update_item_pin (this);
                        offline_q.enqueue_update (this, base_vtodo, base_etag, false);
                    } else if (response.error_code == 412) {
                        reload_from_persisted_state ();
                        Services.EventBus.get_default ().send_conflict_toast (project.source);
                    } else {
                        reload_from_persisted_state ();
                        Services.EventBus.get_default ().send_error_toast (response.error_code, response.error ?? _("Failed to update task on CalDAV server"));
                    }

                    loading = false;
                });
            }
        } else {
            Services.Store.instance ().update_item_pin (this);
        }
    }

    public Objects.Reminder ? add_reminder_if_not_exists (Objects.Reminder reminder, bool insert_db = true) {
        Objects.Reminder ? return_value = null;
        lock (_reminders) {
            return_value = get_reminder (reminder);
            if (return_value == null) {
                if (insert_db) {
                    Services.Store.instance ().insert_reminder (reminder);
                } else {
                    reminder_added (reminder);
                }

                _add_reminder (reminder);
            }
            return return_value;
        }
    }

    private Objects.Reminder ? get_reminder (Objects.Reminder reminder) {
        Objects.Reminder ? return_value = null;
        lock (_reminders) {
            foreach (var _reminder in reminders) {
                if (reminder.reminder_type == ReminderType.RELATIVE && _reminder.reminder_type == ReminderType.RELATIVE) {
                    if (reminder.mm_offset == _reminder.mm_offset) {
                        return_value = _reminder;
                        break;
                    }
                } else if (reminder.reminder_type == ReminderType.ABSOLUTE && _reminder.reminder_type == ReminderType.ABSOLUTE &&
                           reminder.datetime != null && _reminder.datetime != null &&
                           reminder.datetime.compare (_reminder.datetime) == 0) {
                    return_value = _reminder;
                    break;
                }
            }
        }
        return return_value;
    }

    private void _add_reminder (Objects.Reminder reminder) {
        reminders.add (reminder);
    }

    public Objects.Attachment ? add_attachment_if_not_exists (Objects.Attachment attachment) {
        Objects.Attachment ? return_value = null;
        lock (_attachments) {
            return_value = get_attachment (attachment);
            if (return_value == null) {
                Services.Store.instance ().insert_attachment (attachment);
                add_attachment (attachment);
            }

            return return_value;
        }
    }

    private Objects.Attachment ? get_attachment (Objects.Attachment attachment) {
        Objects.Attachment ? return_value = null;
        lock (_attachments) {
            foreach (var _attachment in attachments) {
                if (_attachment.file_path == attachment.file_path) {
                    return_value = _attachment;
                    break;
                }
            }
        }

        return return_value;
    }

    private void add_attachment (Objects.Attachment attachment) {
        attachments.add (attachment);
    }

    // Labels
    public Objects.Label add_label_if_not_exists (Objects.Label label) {
        Objects.Label ? return_value = null;
        return_value = get_label (label.id);
        if (return_value == null) {
            return_value = label;
            Services.Store.instance ().item_label_added (return_value);
            add_item_label (return_value);
        }

        return return_value;
    }

    public Objects.Label ? get_label (string id) {
        Objects.Label ? return_value = null;

        foreach (var label in labels) {
            if (label.id == id) {
                return_value = label;
                break;
            }
        }

        return return_value;
    }

    public bool has_label (string id) {
        if (get_label (id) == null) {
            return false;
        }

        return true;
    }

    public bool has_labels () {
        return labels.size > 0;
    }

    public void add_item_label (Objects.Label label) {
        if (labels == null) {
            labels = new Gee.ArrayList<Objects.Label> ();
        }

        labels.add (label);
        item_label_added (label);
    }

    public void clean_labels () {
        labels.clear ();
    }

    public Objects.Label ? delete_item_label (string id) {
        Objects.Label ? return_value = null;
        return_value = get_label (id);

        if (return_value != null) {
            labels.remove (return_value);

            Services.Store.instance ().item_label_deleted (return_value);
            item_label_deleted (return_value);
        }

        return return_value;
    }

    public string to_move_json (string type, string move_id) {
        builder.reset ();

        builder.begin_object ();

        builder.set_member_name ("id");
        builder.add_string_value (id);

        builder.set_member_name ("type");
        builder.add_string_value (type);

        builder.set_member_name (type);
        if (Services.Database.get_default ().curTempIds_exists (move_id)) {
            builder.add_string_value (Services.Database.get_default ().get_temp_id (move_id));
        } else {
            builder.add_string_value (move_id);
        }

        builder.end_object ();

        Json.Generator generator = new Json.Generator ();
        Json.Node root = builder.get_root ();
        generator.set_root (root);

        return generator.to_data (null);
    }

    public string get_move_item (string uuid, string type, string move_id) {
        builder.reset ();

        builder.begin_object ();
        builder.set_member_name ("commands");

        builder.begin_array ();
        builder.begin_object ();

        builder.set_member_name ("type");
        builder.add_string_value ("item_move");

        builder.set_member_name ("uuid");
        builder.add_string_value (uuid);

        builder.set_member_name ("args");
        builder.begin_object ();

        builder.set_member_name ("id");
        builder.add_string_value (id);

        builder.set_member_name (type);
        builder.add_string_value (move_id);

        builder.end_object ();
        builder.end_object ();
        builder.end_array ();
        builder.end_object ();

        Json.Generator generator = new Json.Generator ();
        Json.Node root = builder.get_root ();
        generator.set_root (root);

        return generator.to_data (null);
    }

    public override string get_update_json (string uuid, string ? temp_id = null) {
        builder.reset ();

        var builder = new Json.Builder ();
        builder.begin_object ();
        builder.set_member_name ("commands");
        builder.begin_array ();
        builder.begin_object ();

        builder.set_member_name ("type");
        builder.add_string_value (temp_id == null ? "item_update" : "item_add");

        builder.set_member_name ("uuid");
        builder.add_string_value (uuid);

        if (temp_id != null) {
            builder.set_member_name ("temp_id");
            builder.add_string_value (temp_id);
        }

        builder.set_member_name ("args");
        builder.begin_object ();

        if (temp_id == null) {
            builder.set_member_name ("id");
            builder.add_string_value (id);
        }

        if (temp_id != null) {
            builder.set_member_name ("project_id");
            builder.add_string_value (project_id);

            if (parent_id != "") {
                builder.set_member_name ("parent_id");
                builder.add_string_value (parent_id);
            }

            if (section_id != "") {
                builder.set_member_name ("section_id");
                builder.add_string_value (section_id);
            }
        }

        builder.set_member_name ("content");
        builder.add_string_value (content);

        builder.set_member_name ("description");
        builder.add_string_value (description);

        builder.set_member_name ("child_order");
        builder.add_int_value (child_order);

        builder.set_member_name ("priority");
        if (priority == 0) {
            builder.add_int_value (Constants.PRIORITY_4);
        } else {
            builder.add_int_value (priority);
        }

        if (has_due) {
            builder.set_member_name ("due");
            builder.begin_object ();

            builder.set_member_name ("string");
            builder.add_string_value (Utils.Datetime.due_to_todoist_natural_language (due));

            builder.set_member_name ("date");
            builder.add_string_value (due.date);

            builder.end_object ();
        } else {
            builder.set_member_name ("due");
            builder.add_null_value ();
        }

        if (has_deadline) {
            builder.set_member_name ("deadline");
            builder.begin_object ();

            builder.set_member_name ("date");
            builder.add_string_value (Utils.Datetime.get_todoist_datetime_format (deadline_datetime));

            builder.end_object ();
        } else {
            builder.set_member_name ("deadline");
            builder.add_null_value ();
        }

        builder.set_member_name ("labels");
        builder.begin_array ();
        foreach (Objects.Label label in labels) {
            builder.add_string_value (label.name);
        }
        builder.end_array ();
        builder.end_object ();
        builder.end_object ();
        builder.end_array ();
        builder.end_object ();

        Json.Generator generator = new Json.Generator ();
        Json.Node root = builder.get_root ();
        generator.set_root (root);
        return generator.to_data (null);
    }

    public override string to_json () {
        builder.reset ();

        builder.begin_object ();

        builder.set_member_name ("id");
        builder.add_string_value (id);

        builder.set_member_name ("project_id");
        if (Services.Database.get_default ().curTempIds_exists (project_id)) {
            builder.add_string_value (Services.Database.get_default ().get_temp_id (project_id));
        } else {
            builder.add_string_value (project_id);
        }

        if (section_id != "") {
            builder.set_member_name ("section_id");
            if (Services.Database.get_default ().curTempIds_exists (section_id)) {
                builder.add_string_value (Services.Database.get_default ().get_temp_id (section_id));
            } else {
                builder.add_string_value (section_id);
            }
        }

        if (parent_id != "") {
            builder.set_member_name ("parent_id");
            if (Services.Database.get_default ().curTempIds_exists (parent_id)) {
                builder.add_string_value (Services.Database.get_default ().get_temp_id (parent_id));
            } else {
                builder.add_string_value (parent_id);
            }
        }

        builder.set_member_name ("content");
        builder.add_string_value (Util.get_default ().get_encode_text (content));

        builder.set_member_name ("description");
        builder.add_string_value (Util.get_default ().get_encode_text (description));

        builder.set_member_name ("priority");
        if (priority == 0) {
            builder.add_int_value (Constants.PRIORITY_4);
        } else {
            builder.add_int_value (priority);
        }

        if (has_due) {
            builder.set_member_name ("due");
            builder.begin_object ();

            builder.set_member_name ("date");
            builder.add_string_value (due.date);
            
            builder.set_member_name ("string");
            builder.add_string_value (Utils.Datetime.due_to_todoist_natural_language (due));

            builder.end_object ();
        } else {
            builder.set_member_name ("due");
            builder.add_null_value ();
        }

        builder.set_member_name ("labels");
        builder.begin_array ();
        foreach (Objects.Label label in labels) {
            builder.add_string_value (label.id);
        }
        builder.end_array ();
        builder.end_object ();

        Json.Generator generator = new Json.Generator ();
        Json.Node root = builder.get_root ();
        generator.set_root (root);

        return generator.to_data (null);
    }

    private static void remove_properties_of_kind (ICal.Component comp, ICal.PropertyKind kind) {
        var to_remove = new Gee.ArrayList<ICal.Property> ();
        ICal.Property? prop = comp.get_first_property (kind);
        while (prop != null) {
            to_remove.add (prop);
            prop = comp.get_next_property (kind);
        }
        foreach (var p in to_remove) {
            comp.remove_property (p);
        }
    }

    private static void remove_x_property (ICal.Component comp, string x_name) {
        var to_remove = new Gee.ArrayList<ICal.Property> ();
        ICal.Property? prop = comp.get_first_property (ICal.PropertyKind.X_PROPERTY);
        while (prop != null) {
            if (prop.get_x_name () == x_name) {
                to_remove.add (prop);
            }
            prop = comp.get_next_property (ICal.PropertyKind.X_PROPERTY);
        }
        foreach (var p in to_remove) {
            comp.remove_property (p);
        }
    }

    private static void remove_parent_related_to (ICal.Component comp) {
        var to_remove = new Gee.ArrayList<ICal.Property> ();
        ICal.Property? prop = comp.get_first_property (ICal.PropertyKind.RELATEDTO_PROPERTY);
        while (prop != null) {
            ICal.Parameter? reltype_param = prop.get_first_parameter (ICal.ParameterKind.RELTYPE_PARAMETER);
            if (reltype_param == null || reltype_param.get_reltype () == ICal.ParameterReltype.PARENT) {
                to_remove.add (prop);
            }
            prop = comp.get_next_property (ICal.PropertyKind.RELATEDTO_PROPERTY);
        }
        foreach (var p in to_remove) {
            comp.remove_property (p);
        }
    }

    private static void remove_managed_valarms (ICal.Component comp) {
        var to_remove = new Gee.ArrayList<ICal.Component> ();
        ICal.Component? valarm = comp.get_first_component (ICal.ComponentKind.VALARM_COMPONENT);
        while (valarm != null) {
            ICal.Property? trigger_prop = valarm.get_first_property (ICal.PropertyKind.TRIGGER_PROPERTY);
            if (trigger_prop != null) {
                ICal.Parameter? value_param = trigger_prop.get_first_parameter (ICal.ParameterKind.VALUE_PARAMETER);
                int rel_min = 0;
                if ((value_param != null && value_param.get_value () == ICal.ParameterValue.DATETIME) ||
                    parse_relative_trigger_minutes (trigger_prop, out rel_min)) {
                    to_remove.add (valarm);
                }
            }
            valarm = comp.get_next_component (ICal.ComponentKind.VALARM_COMPONENT);
        }
        foreach (var a in to_remove) {
            comp.remove_component (a);
        }
    }

    public string to_vtodo () {
        // Preserve existing VCALENDAR/VTODO properties from third-party CalDAV clients
        // (e.g. VTIMEZONE, DTSTART, LOCATION, URL, custom X-properties, relative VALARMs).
        ICal.Component? vcal = null;
        ICal.Component? ical = null;
        if (calendar_data != null && calendar_data != "") {
            vcal = ICal.Parser.parse_string (calendar_data);
            if (vcal != null) {
                ical = vcal.get_first_component (ICal.ComponentKind.VTODO_COMPONENT);
            }
        }

        if (vcal == null || ical == null) {
            vcal = new ICal.Component.vcalendar ();
            vcal.add_property (new ICal.Property.version ("2.0"));
            vcal.add_property (new ICal.Property.prodid ("-//Planlet App (https://github.com/skyarse/Planlet)//EN"));
            ical = new ICal.Component.vtodo ();
            vcal.add_component (ical);
        }

        ical.set_uid (id);
        ical.set_dtstamp (new ICal.Time.current_with_zone (ICal.Timezone.get_utc_timezone ()));

        if (ical.get_first_property (ICal.PropertyKind.CREATED_PROPERTY) == null) {
            var added_datetime = new GLib.DateTime.from_iso8601 (added_at, new GLib.TimeZone.utc ());
            if (added_datetime != null) {
                #if IS_LIBICAL4
                ical.add_property (new ICal.Property.created (new ICal.Time.from_timet_with_zone ((time_t) added_datetime.to_unix (), false, ICal.Timezone.get_utc_timezone ())));
                #else
                ical.add_property (new ICal.Property.created (new ICal.Time.from_timet_with_zone ((time_t) added_datetime.to_unix (), 0, ICal.Timezone.get_utc_timezone ())));
                #endif
            }
        }

        ical.set_summary (content ?? "");
        remove_properties_of_kind (ical, ICal.PropertyKind.DESCRIPTION_PROPERTY);
        if (description != null && description != "") {
            ical.set_description (description);
        }

        remove_x_property (ical, "X-PINNED");
        if (pinned) {
            var pinned_property = new ICal.Property (ICal.PropertyKind.X_PROPERTY);
            pinned_property.set_x_name ("X-PINNED");
            pinned_property.set_x (pinned.to_string ());
            ical.add_property (pinned_property);
        }

        remove_properties_of_kind (ical, ICal.PropertyKind.DUE_PROPERTY);
        remove_properties_of_kind (ical, ICal.PropertyKind.RRULE_PROPERTY);
        if (has_due) {
            ICal.Time new_icaltime = Utils.Datetime.datetimes_to_icaltime (
                due.datetime,
                Utils.Datetime.has_time (due.datetime) ? due.datetime : null,
                null
            );

            ical.set_due (new_icaltime);

            if (due.is_recurring) {
                var rrule = new ICal.Recurrence ();

                if (due.recurrency_type == RecurrencyType.MINUTELY) {
                    rrule.set_freq (ICal.RecurrenceFrequency.MINUTELY_RECURRENCE);
                } else if (due.recurrency_type == RecurrencyType.HOURLY) {
                    rrule.set_freq (ICal.RecurrenceFrequency.HOURLY_RECURRENCE);
                } else if (due.recurrency_type == RecurrencyType.EVERY_DAY) {
                    rrule.set_freq (ICal.RecurrenceFrequency.DAILY_RECURRENCE);
                } else if (due.recurrency_type == RecurrencyType.EVERY_WEEK) {
                    rrule.set_freq (ICal.RecurrenceFrequency.WEEKLY_RECURRENCE);

                    Array<short> values = new Array<short> ();
                    short val;

                    if (due.recurrency_weeks != null && due.recurrency_weeks.split (",").length > 0) {
                        if (due.recurrency_weeks.contains ("1")) {
                            val = (short) 2;
                            values.append_val (val);
                        }

                        if (due.recurrency_weeks.contains ("2")) {
                            val = (short) 3;
                            values.append_val (val);
                        }

                        if (due.recurrency_weeks.contains ("3")) {
                            val = (short) 4;
                            values.append_val (val);
                        }

                        if (due.recurrency_weeks.contains ("4")) {
                            val = (short) 5;
                            values.append_val (val);
                        }

                        if (due.recurrency_weeks.contains ("5")) {
                            val = (short) 6;
                            values.append_val (val);
                        }

                        if (due.recurrency_weeks.contains ("6")) {
                            val = (short) 7;
                            values.append_val (val);
                        }

                        if (due.recurrency_weeks.contains ("7")) {
                            val = (short) 1;
                            values.append_val (val);
                        }
                    }

                    #if IS_LIBICAL4
                    rrule.set_by_array (ICal.RecurrenceByRule.BY_DAY, values);
                    #else
                    rrule.set_by_day_array (values);
                    #endif
                } else if (due.recurrency_type == RecurrencyType.EVERY_MONTH) {
                    rrule.set_freq (ICal.RecurrenceFrequency.MONTHLY_RECURRENCE);
                    if (due.recurrency_last_day_of_month) {
                        #if IS_LIBICAL4
                        var values = new GLib.Array<short> ();
                        short minus_one = -1;
                        values.append_val (minus_one);
                        rrule.set_by_array (ICal.RecurrenceByRule.BY_MONTH_DAY, values);
                        #else
                        var values = new GLib.Array<short> ();
                        short minus_one = -1;
                        short array_max = (short) ICal.RecurrenceArrayMaxValues.RECURRENCE_ARRAY_MAX;
                        values.append_val (minus_one);
                        values.append_val (array_max);
                        rrule.set_by_month_day_array (values);
                        #endif
                    }
                } else if (due.recurrency_type == RecurrencyType.EVERY_YEAR) {
                    rrule.set_freq (ICal.RecurrenceFrequency.YEARLY_RECURRENCE);
                }

                rrule.set_interval ((short) due.recurrency_interval);

                if (due.recurrency_count > 0) {
                    rrule.set_count (due.recurrency_count);
                }

                if (due.recurrency_end != "") {
                    ICal.Time until_icaltime = Utils.Datetime.datetimes_to_icaltime (
                        due.end_datetime,
                        null,
                        null
                    );

                    rrule.set_until (until_icaltime);
                }

                var rrule_property = new ICal.Property.rrule (rrule);
                ical.add_property (rrule_property);
            }
        }

        remove_parent_related_to (ical);
        if (parent_id != "") {
            ical.add_property (new ICal.Property.relatedto (parent_id));
        } else if (section_id != "" && project != null && project.source_type == SourceType.CALDAV) {
            ical.add_property (new ICal.Property.relatedto (section_id));
        }

        remove_properties_of_kind (ical, ICal.PropertyKind.PERCENTCOMPLETE_PROPERTY);
        remove_properties_of_kind (ical, ICal.PropertyKind.COMPLETED_PROPERTY);
        if (checked) {
            ical.set_status (ICal.PropertyStatus.COMPLETED);
            ical.add_property (new ICal.Property.percentcomplete (100));
            // RFC requires Date-Time (https://datatracker.ietf.org/doc/html/rfc5545#section-3.8.2.1)
            // Nextcloud also accepted .today () which didn't include the Timezone, but Radicale and probably other CalDAV implementations want Date-Time
            #if IS_LIBICAL4
            ical.add_property (new ICal.Property.completed (new ICal.Time.from_timet_with_zone ((time_t) new GLib.DateTime.now_utc ().to_unix (), false, ICal.Timezone.get_utc_timezone ())));
            #else
            ical.add_property (new ICal.Property.completed (new ICal.Time.from_timet_with_zone ((time_t) new GLib.DateTime.now_utc ().to_unix (), 0, ICal.Timezone.get_utc_timezone ())));
            #endif
        } else {
            ical.set_status (ICal.PropertyStatus.NEEDSACTION);
        }

        var _priority = 0;
        if (priority == Constants.PRIORITY_4) {
            _priority = 0;
        } else if (priority == Constants.PRIORITY_1) {
            _priority = 1;
        } else if (priority == Constants.PRIORITY_2) {
            _priority = 5;
        } else if (priority == Constants.PRIORITY_3) {
            _priority = 9;
        } else {
            _priority = 0;
        }

        remove_properties_of_kind (ical, ICal.PropertyKind.PRIORITY_PROPERTY);
        ical.add_property (new ICal.Property.priority (_priority));

        remove_properties_of_kind (ical, ICal.PropertyKind.CATEGORIES_PROPERTY);
        if (labels.size > 0) {
            ical.add_property (new ICal.Property.categories (get_labels_names (labels)));
        }

        remove_x_property (ical, "X-APPLE-SORT-ORDER");
        var child_order_property = new ICal.Property (ICal.PropertyKind.X_PROPERTY);
        child_order_property.set_x_name ("X-APPLE-SORT-ORDER");
        child_order_property.set_x (child_order.to_string ());
        ical.add_property (child_order_property);

        remove_managed_valarms (ical);
        add_valarm_components (ical);

        return vcal.as_ical_string ();
    }

    private void add_valarm_components (ICal.Component vtodo) {
        foreach (var reminder in reminders) {
            ICal.Property? trigger_prop = null;
            if (reminder.reminder_type == ReminderType.RELATIVE) {
                trigger_prop = new ICal.Property.from_string ("TRIGGER:%s".printf (format_relative_trigger (reminder.mm_offset)));
            } else {
                var dt = reminder.datetime;
                if (dt == null) continue;
                var utc = dt.to_utc ();
                trigger_prop = new ICal.Property.from_string ("TRIGGER;VALUE=DATE-TIME:%s".printf (utc.format ("%Y%m%dT%H%M%SZ")));
            }
            if (trigger_prop == null) continue;

            var valarm = new ICal.Component.valarm ();
            valarm.add_property (trigger_prop);
            valarm.add_property (new ICal.Property.action (ICal.PropertyAction.DISPLAY));
            valarm.add_property (new ICal.Property.description (content ?? ""));
            vtodo.add_component (valarm);
        }
    }

    public Objects.Item add_item_if_not_exists (Objects.Item new_item, bool insert = true) {
        Objects.Item ? return_value = null;
        lock (_items) {
            return_value = get_item (new_item.id);
            if (return_value == null) {
                new_item.set_parent (this);
                add_item (new_item);
                Services.Store.instance ().insert_item (new_item, insert);
                return_value = new_item;
            }
            return return_value;
        }
    }

    public Objects.Item ? get_item (string id) {
        Objects.Item ? return_value = null;
        lock (_items) {
            foreach (var item in items) {
                if (item.id == id) {
                    return_value = item;
                    break;
                }
            }
        }
        return return_value;
    }

    public void add_item (Objects.Item item) {
        invalidate_subitems ();
        _items.add (item);
    }

    public string to_clipboard_text () {
        var text = new StringBuilder ();

        text.append ("[%s] %s".printf (checked ? "x" : " ", content));

        if (priority != Constants.PRIORITY_4) {
            text.append (" (P%d)".printf (5 - priority));
        }

        if (has_due) {
            text.append (" · %s".printf (Utils.Datetime.get_relative_date_from_date (due.datetime)));
        }

        if (has_deadline) {
            text.append (" · %s %s".printf (_("Deadline:"), Utils.Datetime.get_relative_time_from_date (deadline_datetime)));
        }

        if (labels.size > 0) {
            var label_names = new StringBuilder ();
            foreach (Objects.Label label in labels) {
                if (label_names.len > 0) {
                    label_names.append (", ");
                }
                label_names.append (label.name);
            }
            text.append (" @%s".printf (label_names.str));
        }

        if (description != null && description.strip () != "") {
            text.append ("\n    %s".printf (description.strip ()));
        }

        return text.str;
    }

    public void copy_clipboard () {
        Gdk.Clipboard clipboard = Gdk.Display.get_default ().get_clipboard ();
        clipboard.set_text (to_clipboard_text ());
        Services.EventBus.get_default ().send_toast (
            Util.get_default ().create_toast (_("Task copied to clipboard"))
        );
    }

    public string get_ics_content () {
        return calendar_data != null && calendar_data != "" ? calendar_data : to_vtodo ();
    }

    public void export_ics (Gtk.Window window) {
        if (project.source_type != SourceType.CALDAV) return;

        var content = get_ics_content ();
        var file_dialog = new Gtk.FileDialog ();
        file_dialog.initial_name = "%s.ics".printf (id);

        var filter = new Gtk.FileFilter ();
        filter.add_pattern ("*.ics");
        filter.set_filter_name (_("iCalendar Files"));
        var filters = new ListStore (typeof (Gtk.FileFilter));
        filters.append (filter);
        file_dialog.filters = filters;
        file_dialog.default_filter = filter;

        file_dialog.save.begin (window, null, (obj, res) => {
            try {
                var file = file_dialog.save.end (res);
                if (!file.get_basename ().down ().has_suffix (".ics")) {
                    file = File.new_for_path (file.get_path () + ".ics");
                }
                var stream = file.replace (null, false, FileCreateFlags.NONE, null);
                stream.write (content.data, null);
                stream.close (null);
                Services.EventBus.get_default ().send_toast (
                    Util.get_default ().create_toast (_("Task exported successfully"))
                );
            } catch (Error e) {
                debug ("Error exporting .ics: %s", e.message);
            }
        });
    }

    public Objects.Item generate_copy () {
        var new_item = new Objects.Item ();
        new_item.id = Util.get_default ().generate_id (new_item);
        new_item.content = content;
        new_item.description = description;
        new_item.pinned = pinned;
        new_item.due = due;
        new_item.priority = priority;

        return new_item;
    }

    public Objects.Item duplicate () {
        var new_item = new Objects.Item ();
        new_item.content = content;
        new_item.description = description;
        new_item.due = due.duplicate ();
        new_item.pinned = pinned;
        new_item.priority = priority;
        new_item.labels = labels;
        new_item.item_type = item_type;
        return new_item;
    }

    public void delete_item () {
        if (project.source_type == SourceType.LOCAL) {
            Services.Store.instance ().delete_item (this);
        } else if (project.source_type == SourceType.TODOIST) {
            loading = true;
            Services.Todoist.get_default ().delete.begin (this, (obj, res) => {
                HttpResponse response = Services.Todoist.get_default ().delete.end (res);
                loading = false;

                if (response.status) {
                    Services.Store.instance ().delete_item (this);
                } else {
                    Services.EventBus.get_default ().send_error_toast (response.error_code, response.error);
                }
            });
        } else if (project.source_type == SourceType.CALDAV) {
            if (project.is_deck) {
                _delete_deck.begin ();
            } else {
                delete_caldav.begin ();
            }
        }
    }

    private async void delete_caldav () {
        var offline_q = Services.CalDAV.OfflineQueue.get_default ();
        string base_vtodo = calendar_data;
        string base_etag = etag;
        if (offline_q.is_offline) {
            enqueue_delete_subitems_offline (this, offline_q);
            offline_q.enqueue_delete (this, base_vtodo, base_etag);
            Services.Store.instance ().delete_item (this);
            return;
        }

        loading = true;
        var caldav_client = Services.CalDAV.Core.get_default ().get_client (project.source);

        try {
            yield delete_subitems_caldav (this, caldav_client);

            var response = yield caldav_client.delete_item (this);

            if (!response.status) {
                if (Services.CalDAV.OfflineQueue.is_network_error (response.error_code, response.error)) {
                    offline_q.mark_offline ();
                    offline_q.enqueue_delete (this, base_vtodo, base_etag);
                    Services.Store.instance ().delete_item (this);
                    loading = false;
                    return;
                }
                throw new IOError.FAILED (response.error);
            }

            offline_q.mark_online ();
            Services.Store.instance ().delete_item (this);
        } catch (Error e) {
            if (Services.CalDAV.OfflineQueue.is_network_error (e.code, e.message)) {
                offline_q.mark_offline ();
                enqueue_delete_subitems_offline (this, offline_q);
                offline_q.enqueue_delete (this, base_vtodo, base_etag);
                Services.Store.instance ().delete_item (this);
            } else {
                Services.EventBus.get_default ().send_error_toast (0, e.message);
            }
        }

        loading = false;
    }

    private void enqueue_delete_subitems_offline (Objects.Item item, Services.CalDAV.OfflineQueue offline_q) {
        foreach (Objects.Item subitem in Services.Store.instance ().get_subitems (item)) {
            enqueue_delete_subitems_offline (subitem, offline_q);
            offline_q.enqueue_delete (subitem, subitem.calendar_data, subitem.etag);
            Services.Store.instance ().delete_item (subitem);
        }
    }

    private async void delete_subitems_caldav (Objects.Item item, Services.CalDAV.CalDAVClient caldav_client) throws Error {
        foreach (Objects.Item subitem in Services.Store.instance ().get_subitems (item)) {
            yield delete_subitems_caldav (subitem, caldav_client);

            var response = yield caldav_client.delete_item (subitem);

            if (!response.status) {
                throw new IOError.FAILED (response.error);
            }

            Services.Store.instance ().delete_item (subitem);
        }
    }

    public string get_labels_names (Gee.ArrayList<Objects.Label> labels) {
        string return_value = "";

        foreach (Objects.Label label in labels) {
            return_value += label.name.replace (",", "\\,") + ",";
        }

        if (return_value.length > 0) {
            return_value = return_value.substring (0, return_value.length - 1);
        }

        return return_value;
    }

    public void set_recurrency (Objects.DueDate duedate) {
        if (due.is_recurrency_equal (duedate)) {
            return;
        }

        due.recurrence_string = "";

        if (duedate.recurrency_type == RecurrencyType.MINUTELY ||
            duedate.recurrency_type == RecurrencyType.HOURLY) {
            if (!has_due) {
                due.date = Utils.Datetime.get_todoist_datetime_format (
                    new DateTime.now_local ()
                );
            }
        } else if (duedate.recurrency_type == RecurrencyType.EVERY_DAY ||
                   duedate.recurrency_type == RecurrencyType.EVERY_MONTH ||
                   duedate.recurrency_type == RecurrencyType.EVERY_YEAR) {
            if (!has_due) {
                due.date = Utils.Datetime.get_todoist_datetime_format (
                    Utils.Datetime.get_today_format_date ()
                );
            }
        } else if (duedate.recurrency_type == RecurrencyType.EVERY_WEEK) {
            if (duedate.has_weeks) {
                GLib.DateTime due_selected = Utils.Datetime.get_today_format_date ();
                if (has_due) {
                    due_selected = due.datetime;
                }

                int day_of_week = due_selected.get_day_of_week ();
                int next_day = Utils.Datetime.get_next_day_of_week_from_recurrency_week (due_selected, duedate);
                GLib.DateTime due_date = null;

                if (day_of_week == next_day) {
                    due_date = due_selected;
                } else {
                    due_date = Utils.Datetime.next_recurrency_week (due_selected, duedate);
                }

                due.date = Utils.Datetime.get_todoist_datetime_format (due_date);
            } else {
                if (!has_due) {
                    due.date = Utils.Datetime.get_todoist_datetime_format (
                        Utils.Datetime.get_today_format_date ()
                    );
                }
            }
        }

        due.is_recurring = duedate.is_recurring;
        due.recurrency_type = duedate.recurrency_type;
        due.recurrency_interval = duedate.recurrency_interval;
        due.recurrency_weeks = duedate.recurrency_weeks;
        due.recurrency_count = duedate.recurrency_count;
        due.recurrency_end = duedate.recurrency_end;

        update_async ("");
    }

    public async GLib.DateTime? update_next_recurrency () {
        GLib.DateTime base_datetime = due.datetime;

        if (due.recurrency_from_completion) {
            // Repeat from the completion date: anchor the next occurrence to today,
            // keeping the original due time-of-day so a task due at 09:00 stays at 09:00.
            var now = new GLib.DateTime.now_local ();
            base_datetime = new GLib.DateTime.local (
                now.get_year (),
                now.get_month (),
                now.get_day_of_month (),
                due.datetime.get_hour (),
                due.datetime.get_minute (),
                due.datetime.get_second ()
            );
        }

        var next_recurrency = Utils.Datetime.next_recurrency (base_datetime, due);
        due.date = Utils.Datetime.get_todoist_datetime_format (next_recurrency);

        if (due.end_type == RecurrencyEndType.AFTER) {
            due.recurrency_count = due.recurrency_count - 1;
        }

        foreach (Objects.Item subitem in Services.Store.instance ().get_subitems (this)) {
            if (subitem.checked) {
                bool old_checked = subitem.checked;
                subitem.checked = false;
                subitem.completed_at = "";
                subitem.update_async ();
                Services.EventBus.get_default ().checked_toggled (subitem, old_checked);
            }
        }

        if (project.source_type == SourceType.LOCAL) {
            Services.Store.instance ().update_item (this);
        } else if (project.source_type == SourceType.TODOIST) {
            loading = true;
            var response = yield Services.Todoist.get_default ().close_item (this);
            loading = false;
            if (response.status) {
                Services.Store.instance ().update_item (this);
            } else {
                return null;
            }
        } else if (project.source_type == SourceType.CALDAV) {
            loading = true;
            if (project.is_deck) {
                yield _update_deck ();
                Services.Store.instance ().update_item (this);
            } else {
                var caldav_client = Services.CalDAV.Core.get_default ().get_client (project.source);
                var response = yield caldav_client.add_item (this, true);
                if (response.status) {
                    Services.Store.instance ().update_item (this);
                } else {
                    loading = false;
                    return null;
                }
            }
            loading = false;
        }

        return due.datetime;
    }

    public void move (Objects.Project project, string _section_id, bool notify = true) {
        if (project.source_type == SourceType.LOCAL) {
            _move (project.id, _section_id, notify);
        } else if (project.source_type == SourceType.TODOIST) {
            loading = true;
            sensitive = false;

            string move_id = project.id;
            string move_type = "project_id";
            if (_section_id != "") {
                move_type = "section_id";
                move_id = _section_id;
            }

            Services.Todoist.get_default ().move_item.begin (this, move_type, move_id, (obj, res) => {
                var response = Services.Todoist.get_default ().move_item.end (res);
                loading = false;

                if (response.status) {
                    _move (project.id, _section_id, notify);
                } else {
                    Services.EventBus.get_default ().send_error_toast (response.error_code, response.error);
                }
            });
        } else if (project.source_type == SourceType.CALDAV) {
            loading = true;
            sensitive = false;

            if (project.is_deck) {
                if (project.id == project_id) {
                    // Same board, just move between stacks
                    string old_section = section_id;
                    section_id = _section_id;
                    move_deck.begin (old_section, (obj, res) => {
                        move_deck.end (res);
                        loading = false;
                    });
                } else {
                    // Different board: create on new, delete from old
                    move_deck_cross_board.begin (project, _section_id, notify, (obj, res) => {
                        move_deck_cross_board.end (res);
                        loading = false;
                    });
                }
            } else {
                move_caldav_recursive.begin (project, _section_id, notify);
            }
        }
    }

    private async void move_caldav_recursive (Objects.Project project, string _section_id, bool notify = true) {
        var offline_q = Services.CalDAV.OfflineQueue.get_default ();
        string base_vtodo = calendar_data;
        string base_etag = etag;
        if (offline_q.is_offline) {
            offline_q.enqueue_move (this, project.id, base_vtodo, base_etag);
            _move (project.id, _section_id, notify);
            loading = false;
            show_item = true;
            return;
        }

        var caldav_client = Services.CalDAV.Core.get_default ().get_client (project.source);

        try {
            var response = yield caldav_client.move_item (this, project);

            if (!response.status) {
                if (Services.CalDAV.OfflineQueue.is_network_error (response.error_code, response.error)) {
                    offline_q.mark_offline ();
                    offline_q.enqueue_move (this, project.id, base_vtodo, base_etag);
                    _move (project.id, _section_id, notify);
                    loading = false;
                    show_item = true;
                    return;
                }
                throw new IOError.FAILED (response.error);
            }

            string old_parent_id = this.parent_id;
            if (old_parent_id != "") {
                parent_id = "";
                response = yield caldav_client.add_item (this, true);

                if (!response.status) {
                    throw new IOError.FAILED (response.error);
                }

                Services.EventBus.get_default ().item_moved (this, project_id, section_id, old_parent_id);
            }

            yield move_all_subitems_caldav (this, project, caldav_client);

            offline_q.mark_online ();
            _move (project.id, _section_id, notify);
        } catch (Error e) {
            Services.EventBus.get_default ().send_error_toast (0, e.message);
        }

        loading = false;
        show_item = true;
    }

    private async void move_all_subitems_caldav (Objects.Item item, Objects.Project project, Services.CalDAV.CalDAVClient caldav_client) throws Error {
        foreach (Objects.Item subitem in Services.Store.instance ().get_subitems (item)) {
            var response = yield caldav_client.move_item (subitem, project);

            if (!response.status) {
                throw new IOError.FAILED (response.error);
            }

            yield move_all_subitems_caldav (subitem, project, caldav_client);
        }
    }

    private void _move (string _project_id, string _section_id, bool notify = true) {
        string old_project_id = this.project_id;
        string old_section_id = this.section_id;
        string old_parent_id = this.parent_id;

        this.project_id = _project_id;
        this.section_id = _section_id;
        this.parent_id = "";

        Services.Store.instance ().move_item (this, old_project_id, old_section_id, old_parent_id);
        Services.EventBus.get_default ().item_moved (this, old_project_id, old_section_id, old_parent_id);
        Services.EventBus.get_default ().drag_n_drop_active (old_project_id, false);

        if (notify) {
            Services.EventBus.get_default ().send_toast (
                Util.get_default ().create_toast (_("Moved to %s".printf (project.name)))
            );
        }
    }

    public bool was_archived () {
        return was_archived_internal (new Gee.HashSet<string> ());
    }

    private bool was_archived_internal (Gee.Set<string> visited) {
        // Prevent infinite recursion with circular references
        if (visited.contains (id)) {
            warning ("Item/Task %s has a circular reference", id);
            return false;
        }

        visited.add (id);

        if (has_parent && _parent_id != id) { // Check for direct self-reference
            var parent_item = parent;
            if (parent_item != null) {
                return parent_item.was_archived_internal (visited);
            }
        }

        if (has_section) {
            var section_item = section;
            if (section_item != null) {
                return section_item.was_archived ();
            }
        }

        var project_item = project;
        if (project_item != null) {
            return project_item.is_archived;
        }

        return false;
    }

    public bool exists_project (Objects.Project project) {
        return _project_id == project.id;
    }

    public string to_markdown (int level = 0) {
        string text = "%*s- %s%s%s\n".printf (level * 2, "", checked ? "[x]" : "[ ]", Utils.Datetime.get_markdown_format_date (this), content);

        foreach (Objects.Item item in items) {
            text += item.to_markdown (level + 1);
        }

        return text;
    }

    public void update_date (GLib.DateTime ? datetime) {
        due.date = datetime == null ? "" : Utils.Datetime.get_todoist_datetime_format (datetime);
        update_due (due);
    }

    public void update_due (Objects.DueDate duedate) {
        if (!duedate.is_recurring || duedate.recurrency_type == RecurrencyType.NONE
            || !due.is_recurrency_equal (duedate)) {
            due.recurrence_string = "";
        }
        
        due.date = duedate.date;
        due.is_recurring = duedate.is_recurring;
        due.recurrency_type = duedate.recurrency_type;
        due.recurrency_interval = duedate.recurrency_interval;
        due.recurrency_weeks = duedate.recurrency_weeks;
        due.recurrency_count = duedate.recurrency_count;
        due.recurrency_end = duedate.recurrency_end;
        due.recurrency_last_day_of_month = duedate.recurrency_last_day_of_month;


        if (Services.Settings.get_default ().get_boolean ("automatic-reminders-enabled") && has_time) {
            remove_all_relative_reminders ();

            var reminder = new Objects.Reminder ();
            reminder.mm_offset = Util.get_reminders_mm_offset ();
            reminder.reminder_type = ReminderType.RELATIVE;
            add_reminder (reminder);
        }

        if (due.date == "") {
            due.reset ();
            remove_all_relative_reminders ();
        }

        if (!has_time) {
            remove_all_relative_reminders ();
        }

        update_async ("");
    }

    public void add_reminder (Objects.Reminder reminder) {
        reminder.item_id = id;

        if (project.source_type == SourceType.TODOIST) {
            Services.Todoist.get_default ().add.begin (reminder, (obj, res) => {
                HttpResponse response = Services.Todoist.get_default ().add.end (res);
                loading = false;

                if (response.status) {
                    reminder.id = response.data;
                } else {
                    reminder.id = Util.get_default ().generate_id (reminder);
                }

                add_reminder_if_not_exists (reminder);
            });
        } else {
            reminder.id = Util.get_default ().generate_id (reminder);
            add_reminder_if_not_exists (reminder);

            if (project.source_type == SourceType.CALDAV && !project.is_deck) {
                update_async ();
            }
        }
    }

    public void add_reminder_events (Objects.Reminder reminder) {
        Services.Store.instance ().reminder_added (reminder);
        Services.Store.instance ().reminders.add (reminder);
        reminder.item.reminder_added (reminder);
        _add_reminder (reminder);
    }

    private void remove_all_relative_reminders () {
        foreach (Objects.Reminder reminder in reminders) {
            if (reminder.reminder_type == ReminderType.RELATIVE) {
                reminder.delete ();
            }
        }
    }

    public async HttpResponse complete_item (bool old_checked) {
        HttpResponse response = new HttpResponse ();

        if (project.source_type == SourceType.LOCAL) {
            Services.Store.instance ().complete_item (this, old_checked);
            response.status = true;

            return response;
        }

        loading = true;

        if (project.source_type == SourceType.TODOIST) {
            response = yield Services.Todoist.get_default ().complete_item (this);
        } else if (project.source_type == SourceType.CALDAV && project.is_deck) {
            response = yield _complete_deck_item ();
        } else {
            var offline_q = Services.CalDAV.OfflineQueue.get_default ();
            string base_vtodo = calendar_data;
            string base_etag = etag;
            if (offline_q.is_offline) {
                loading = false;
                Services.Store.instance ().complete_item (this, old_checked, false);
                offline_q.enqueue_update (this, base_vtodo, base_etag, true);
                foreach (Objects.Item subitem in Services.Store.instance ().get_subitems (this)) {
                    subitem.checked = checked;
                    subitem.completed_at = completed_at;
                    subitem.complete_item.begin (old_checked);
                }
                response.status = true;
                return response;
            }
            var caldav_client = Services.CalDAV.Core.get_default ().get_client (project.source);
            response = yield caldav_client.complete_item (this);
            if (!response.status && Services.CalDAV.OfflineQueue.is_network_error (response.error_code, response.error)) {
                offline_q.mark_offline ();
                loading = false;
                Services.Store.instance ().complete_item (this, old_checked, false);
                offline_q.enqueue_update (this, base_vtodo, base_etag, true);
                foreach (Objects.Item subitem in Services.Store.instance ().get_subitems (this)) {
                    subitem.checked = checked;
                    subitem.completed_at = completed_at;
                    subitem.complete_item.begin (old_checked);
                }
                response.status = true;
                return response;
            } else if (response.status) {
                offline_q.mark_online ();
            }
        }

        loading = false;

        if (response.status) {
            bool complete_subitems = project.source_type != SourceType.CALDAV;
            Services.Store.instance ().complete_item (this, old_checked, complete_subitems);
            if (project.source_type == SourceType.CALDAV) {
                foreach (Objects.Item subitem in Services.Store.instance ().get_subitems (this)) {
                    subitem.checked = checked;
                    subitem.completed_at = completed_at;
                    subitem.complete_item.begin (old_checked);
                }
            }
        } else if (response.error_code == 412) {
            loading = false;
            Services.EventBus.get_default ().send_conflict_toast (project.source);
        } else {
            loading = false;
            Services.EventBus.get_default ().send_error_toast (response.error_code, response.error ?? _("Failed to complete task on CalDAV server"));
        }

        return response;
    }

    public void update_labels (Gee.HashMap<string, Objects.Label> new_labels) {
        bool update = false;

        foreach (var entry in new_labels.entries) {
            if (get_label (entry.key) == null) {
                add_label_if_not_exists (entry.value);
                update = true;
            }
        }

        foreach (var label in get_labels_list ()) {
            if (!new_labels.has_key (label.id)) {
                delete_item_label (label.id);
                update = true;
            }
        }

        if (!update) {
            return;
        }

        update_async ();
    }

    public void to_string () {
        print ("_________________________________\n");
        print ("ID: %s\n", id);
        print ("Content: %s\n", content);
        print ("Description: %s\n", description);
        print ("Project ID: %s\n", project_id);
        print ("Section ID: %s\n", section_id);
        print ("Parent ID: %s\n", parent_id);
        print ("Priority: %d (%s)\n", priority, priority_text);
        print ("Checked: %s\n", checked ? "true" : "false");
        print ("Pinned: %s\n", pinned ? "true" : "false");
        print ("Has Due: %s\n", has_due ? "true" : "false");
        if (has_due) {
            print ("Due Date: %s\n", due.date);
        }
        print ("Child Order: %d\n", child_order);
        print ("Added At: %s\n", added_at);
        print ("Completed At: %s\n", completed_at);
        print ("Labels: %d\n", labels.size);
        foreach (var label in labels) {
            print ("  - %s\n", label.name);
        }
        print ("---------------------------------\n");
    }

    private int get_deck_card_id () {
        return (int) Utils.JsonUtils.get_int (extra_data, "deck_card_id");
    }

    private int get_deck_stack_id () {
        return (int) Utils.JsonUtils.get_int (extra_data, "deck_stack_id");
    }

    private int get_deck_board_id () {
        return (int) Utils.JsonUtils.get_int (extra_data, "deck_board_id");
    }

    private string? get_deck_duedate () {
        if (!has_due) return null;
        if (has_time) {
            return due.datetime.to_utc ().format ("%FT%T");
        }
        return due.datetime.format ("%FT12:00:00");
    }

    private async void _update_deck (string update_id = "") {
        var deck_client = Services.Deck.Core.get_default ().get_client (project.source);
        string? duedate = get_deck_duedate ();
        try {
            yield deck_client.update_card (get_deck_board_id (), get_deck_stack_id (), get_deck_card_id (),
                content, description, duedate, checked, child_order);
            yield _sync_deck_labels (deck_client);
            Services.Store.instance ().update_item (this, update_id);
        } catch (Error e) {
            Services.LogService.get_default ().error ("Deck", "Failed to update card: %s".printf (e.message));
        }
        loading = false;
    }

    private async void _sync_deck_labels (Services.Deck.DeckClient deck_client) throws Error {
        int board_id = get_deck_board_id ();
        int stack_id = get_deck_stack_id ();
        int card_id = get_deck_card_id ();

        // Get current labels on the card from server
        var board_labels = yield deck_client.get_board_labels (board_id);

        // Build map of board labels by title -> deck_label_id
        var board_label_map = new Gee.HashMap<string, int> ();
        board_labels.foreach_element ((a, i, node) => {
            var obj = node.get_object ();
            board_label_map[obj.get_string_member ("title")] = (int) obj.get_int_member ("id");
        });

        // Get current card labels from server
        var stacks = yield deck_client.get_stacks (board_id, null);
        var current_card_label_ids = new Gee.HashSet<int> ();
        stacks.foreach_element ((a, i, stack_node) => {
            var stack_obj = stack_node.get_object ();
            if ((int) stack_obj.get_int_member ("id") != stack_id) return;
            if (!stack_obj.has_member ("cards") || stack_obj.get_null_member ("cards")) return;
            stack_obj.get_array_member ("cards").foreach_element ((b, j, card_node) => {
                var card_obj = card_node.get_object ();
                if ((int) card_obj.get_int_member ("id") != card_id) return;
                if (card_obj.has_member ("labels") && !card_obj.get_null_member ("labels")) {
                    card_obj.get_array_member ("labels").foreach_element ((c, k, lbl_node) => {
                        current_card_label_ids.add ((int) lbl_node.get_object ().get_int_member ("id"));
                    });
                }
            });
        });

        // Desired labels from Planify item
        var desired_label_ids = new Gee.HashSet<int> ();
        foreach (var label in labels) {
            int deck_label_id = 0;
            if (board_label_map.has_key (label.name)) {
                deck_label_id = board_label_map[label.name];
            } else {
                // Create label on board
                string hex_color = Util.get_default ().get_color (label.color);
                var created = yield deck_client.create_label (board_id, label.name, hex_color);
                deck_label_id = (int) created.get_int_member ("id");
            }
            desired_label_ids.add (deck_label_id);
        }

        // Assign missing labels
        foreach (var lid in desired_label_ids) {
            if (!current_card_label_ids.contains (lid)) {
                yield deck_client.assign_label_to_card (board_id, stack_id, card_id, lid);
            }
        }

        // Remove extra labels
        foreach (var lid in current_card_label_ids) {
            if (!desired_label_ids.contains (lid)) {
                yield deck_client.remove_label_from_card (board_id, stack_id, card_id, lid);
            }
        }
    }

    private async void _delete_deck () {
        loading = true;
        var deck_client = Services.Deck.Core.get_default ().get_client (project.source);
        try {
            yield deck_client.delete_card (get_deck_board_id (), get_deck_stack_id (), get_deck_card_id ());
            Services.Store.instance ().delete_item (this);
        } catch (Error e) {
            Services.EventBus.get_default ().send_error_toast (0, e.message);
        }
        loading = false;
    }

    private async HttpResponse _complete_deck_item () {
        HttpResponse response = new HttpResponse ();
        var deck_client = Services.Deck.Core.get_default ().get_client (project.source);
        string? duedate = get_deck_duedate ();
        try {
            yield deck_client.update_card (get_deck_board_id (), get_deck_stack_id (), get_deck_card_id (),
                content, description, duedate, checked, child_order);
            response.status = true;
        } catch (Error e) {
            response.error = e.message;
        }
        return response;
    }

    public async void move_deck (string old_section_id) {
        var deck_client = Services.Deck.Core.get_default ().get_client (project.source);
        int board_id = get_deck_board_id ();
        int card_id = get_deck_card_id ();
        int old_stack_id = get_deck_stack_id ();

        var target_section = Services.Store.instance ().get_section (section_id);
        if (target_section == null) {
            return;
        }
        int target_stack_id = (int) Utils.JsonUtils.get_int (target_section.extra_data, "deck_stack_id");

        try {
            yield deck_client.move_card (board_id, old_stack_id, card_id, target_stack_id, child_order);
            extra_data = Utils.JsonUtils.set_int (extra_data, "deck_stack_id", target_stack_id);
            Services.Store.instance ().move_item (this, project_id, old_section_id, "");
            Services.EventBus.get_default ().item_moved (this, project_id, old_section_id, "");
        } catch (Error e) {
            Services.LogService.get_default ().error ("Deck", "Failed to move card: %s".printf (e.message));
        }
    }

    private async void move_deck_cross_board (Objects.Project target_project, string _section_id, bool notify) {
        var deck_client = Services.Deck.Core.get_default ().get_client (project.source);
        int old_board_id = get_deck_board_id ();
        int old_stack_id = get_deck_stack_id ();
        int old_card_id = get_deck_card_id ();

        int new_board_id = (int) Utils.JsonUtils.get_int (target_project.extra_data, "deck_board_id");
        int new_stack_id = 0;
        if (_section_id != "") {
            var target_section = Services.Store.instance ().get_section (_section_id);
            if (target_section == null) {
                return;
            }
            new_stack_id = (int) Utils.JsonUtils.get_int (target_section.extra_data, "deck_stack_id");
        } else {
            // Use first stack of target board
            var sections = Services.Store.instance ().get_sections_by_project (target_project);
            if (sections.size > 0) {
                new_stack_id = (int) Utils.JsonUtils.get_int (sections[0].extra_data, "deck_stack_id");
                _section_id = sections[0].id;
            }
        }

        try {
            string? duedate = get_deck_duedate ();

            var card = yield deck_client.create_card (new_board_id, new_stack_id, content, description, duedate, child_order);
            int new_card_id = (int) card.get_int_member ("id");

            // Delete old card
            yield deck_client.delete_card (old_board_id, old_stack_id, old_card_id);

            // Update extra_data with new IDs
            string old_project_id = project_id;
            string old_section_id = section_id;
            extra_data = Utils.JsonUtils.set_int (extra_data, "deck_board_id", new_board_id);
            extra_data = Utils.JsonUtils.set_int (extra_data, "deck_stack_id", new_stack_id);
            extra_data = Utils.JsonUtils.set_int (extra_data, "deck_card_id", new_card_id);

            // Migrate labels to new board
            if (labels.size > 0) {
                yield _sync_deck_labels (deck_client);
            }

            project_id = target_project.id;
            section_id = _section_id;
            Services.Store.instance ().move_item (this, old_project_id, old_section_id, "");
            Services.EventBus.get_default ().item_moved (this, old_project_id, old_section_id, "");
        } catch (Error e) {
            Services.LogService.get_default ().error ("Deck", "Failed to move card cross-board: %s".printf (e.message));
        }
    }
}
