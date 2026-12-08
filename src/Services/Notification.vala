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

public class Services.Notification : GLib.Object {
    private static Notification ? _instance;
    public static Notification get_default () {
        if (_instance == null) {
            _instance = new Notification ();
        }

        return _instance;
    }

    private Gee.HashMap<string, string> reminders;
    private Gee.HashMap<string, uint> reminder_timeouts;
    private bool signals_connected = false;

    construct {
        reminders = new Gee.HashMap<string, string> ();
        reminder_timeouts = new Gee.HashMap<string, uint> ();
        regresh ();
    }

    public void regresh () {
        if (reminders == null) {
            reminders = new Gee.HashMap<string, string> ();
        } else {
            reminders.clear ();
        }

        if (reminder_timeouts == null) {
            reminder_timeouts = new Gee.HashMap<string, uint> ();
        } else {
            foreach (uint source_id in reminder_timeouts.values) {
                if (source_id != 0) {
                    GLib.Source.remove (source_id);
                }
            }
            reminder_timeouts.clear ();
        }

        var snapshot = new Gee.ArrayList<Objects.Reminder> ();
        snapshot.add_all (Services.Store.instance ().reminders);
        foreach (var reminder in snapshot) {
            reminder_added (reminder);
        }

        if (!signals_connected) {
            signals_connected = true;
            Services.Store.instance ().reminder_added.connect ((reminder) => {
                reminder_added (reminder);
            });

            Services.Store.instance ().reminder_deleted.connect ((reminder) => {
                if (reminders.has_key (reminder.id)) {
                    reminders.unset (reminder.id);
                }
                if (reminder_timeouts.has_key (reminder.id)) {
                    uint source_id = reminder_timeouts.get (reminder.id);
                    if (source_id != 0) {
                        GLib.Source.remove (source_id);
                    }
                    reminder_timeouts.unset (reminder.id);
                }
            });
        }
    }

    private void reminder_added (Objects.Reminder reminder) {
        if (reminder.item == null) {
            Services.Store.instance ().delete_reminder (reminder);
            return;
        }

        var now = new GLib.DateTime.now_local ();
        if (reminder.datetime.compare (now) <= 0) {
            GLib.Notification? notification = build_notification (reminder);
            if (notification != null) {
                Planify.instance.send_notification (reminder.id, notification);
            }
            Services.Store.instance ().delete_reminder (reminder);
        } else if (Utils.Datetime.is_same_day (reminder.datetime, now)) {
            TimeSpan remaining = time_until_now (reminder.datetime);
            uint interval = remaining > 0 ? (uint) remaining : 1;
            string uid = "%u-%u".printf (interval, GLib.Random.next_int ());
            reminders.set (reminder.id, uid);

            if (reminder_timeouts.has_key (reminder.id)) {
                uint old_id = reminder_timeouts.get (reminder.id);
                if (old_id != 0) {
                    GLib.Source.remove (old_id);
                }
            }

            uint source_id = Timeout.add_seconds (interval, () => {
                reminder_timeouts.unset (reminder.id);
                queue_reminder_notification (reminder, uid);
                return GLib.Source.REMOVE;
            });
            reminder_timeouts.set (reminder.id, source_id);
        }
    }

    private TimeSpan time_until_now (GLib.DateTime dt) {
        var now = new DateTime.now_local ();
        return dt.difference (now) / TimeSpan.SECOND;
    }

    private void queue_reminder_notification (Objects.Reminder reminder, string uid) {
        if (reminders.values.contains (uid) == false) {
            return;
        }

        GLib.Notification? notification = build_notification (reminder);
        if (notification != null) {
            Planify.instance.send_notification (uid, notification);
        }
        Services.Store.instance ().delete_reminder (reminder);
    }

    private GLib.Notification? build_notification (Objects.Reminder reminder) {
        if (reminder.item == null) {
            return null;
        }

        string title = reminder.item.project != null ? reminder.item.project.name : "Planlet";
        var notification = new GLib.Notification (title);
        notification.set_body (reminder.item.content);
        notification.set_icon (new ThemedIcon (Build.APPLICATION_ID));
        notification.set_priority (GLib.NotificationPriority.URGENT);
        notification.set_default_action_and_target_value ("app.show-item", new Variant.string (reminder.item_id));
        notification.add_button_with_target_value (_("Complete"), "app.complete", new Variant.string (reminder.item_id));
        notification.add_button_with_target_value (_("Snooze for 10 minutes"), "app.snooze-10", new Variant.string (reminder.item_id));
        notification.add_button_with_target_value (_("Snooze for 30 minutes"), "app.snooze-30", new Variant.string (reminder.item_id));
        notification.add_button_with_target_value (_("Snooze for 1 hour"), "app.snooze-60", new Variant.string (reminder.item_id));

        return notification;
    }
}
