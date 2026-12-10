public class MainWindow : Adw.ApplicationWindow {
    private Layouts.QuickAddCore quick_add_widget;

    public bool can_close { get; set; default = true; }
    public MainWindow (QuickAdd application) {
        Object (
            application: application,
            icon_name: Build.APPLICATION_ID,
            title: _("Planlet - Quick Add"),
            resizable: false,
            width_request: 600,
            halign: Gtk.Align.START
        );
    }

    static construct {
        weak Gtk.IconTheme default_theme = Gtk.IconTheme.get_for_display (Gdk.Display.get_default ());
        default_theme.add_resource_path ("/io/github/skyarse/Planlet/icons");
    }

    construct {
        Utils.DialogBackdrop.attach_to_window (this);
        if (!Services.Database.get_default ().is_opened) {
            Services.Database.get_default ().init_database ();
        }

        quick_add_widget = new Layouts.QuickAddCore (true);
        set_content (quick_add_widget);

        quick_add_widget.hide_destroy.connect (hide_destroy);
        quick_add_widget.send_interface_id.connect (send_interface_id);
        quick_add_widget.add_item_db.connect ((add_item_db));
        quick_add_widget.parent_can_close.connect ((active) => {
            Timeout.add (250, () => {
                can_close = active;
                return GLib.Source.REMOVE;
            });
        });
    }

    private void add_item_db (Objects.Item item, Gee.ArrayList<Objects.Reminder> reminders) {
        Services.Store.instance ().insert_item (item);

        if (reminders.size > 0) {
            quick_add_widget.is_loading = true;

            foreach (Objects.Reminder reminder in reminders) {
                item.add_reminder (reminder);
            }
        }

        if (Services.Settings.get_default ().get_boolean ("automatic-reminders-enabled") && item.has_time) {
            var reminder = new Objects.Reminder ();
            reminder.mm_offset = Util.get_reminders_mm_offset ();
            reminder.reminder_type = ReminderType.RELATIVE;
            item.add_reminder (reminder);
        }

        send_interface_id (item.id);
        quick_add_widget.added_successfully ();
    }

    private void send_interface_id (string id) {
        try {
            if (DBusClient.get_default ().interface != null) {
                DBusClient.get_default ().interface.add_item (id);
            }
        } catch (Error e) {
            debug (e.message);
        }
    }

    private bool is_closing = false;

    public void hide_destroy () {
        if (!can_close || is_closing) {
            return;
        }
        is_closing = true;

        hide ();

        Timeout.add (500, () => {
            quick_add_widget.clean_up ();
            destroy ();
            return GLib.Source.REMOVE;
        });
    }

    public override void dispose () {
        if (QuickAdd.instance.main_window == this) {
            QuickAdd.instance.main_window = null;
        }
        base.dispose ();
    }
}
