/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Reusable click-outside backdrop dismissal for Adw.Dialog, Adw.PreferencesDialog,
 * and Adw.AlertDialog presented inside an Adw.ApplicationWindow.
 */

namespace Utils {
    public class DialogBackdrop : GLib.Object {
        public delegate bool CanDismissFunc ();

        private class Hook : GLib.Object {
            public weak Gtk.Widget? widget;
            public Gtk.GestureClick gesture;

            public Hook (Gtk.Widget w, Gtk.GestureClick g) {
                widget = w;
                gesture = g;
            }
        }

        private const string DATA_KEY = "planlet-dialog-backdrop";
        private const int64 POPOVER_COOLDOWN_US = 200000;

        private weak Adw.Dialog? dialog;
        private weak Gtk.Widget? explicit_content;
        private CanDismissFunc? can_dismiss_cb;
        private Gee.ArrayList<Hook> hooks = new Gee.ArrayList<Hook> ();
        private uint attach_idle_id = 0;
        private ulong map_handler_id = 0;
        private ulong child_map_handler_id = 0;
        private ulong closed_handler_id = 0;
        private weak Gtk.Widget? hooked_child = null;
        private bool closing = false;
        private int64 suppress_until_us = 0;

        public static ulong attach_to_window (Adw.ApplicationWindow window) {
            if (window.visible_dialog != null) {
                attach (window.visible_dialog);
            }

            return window.notify["visible-dialog"].connect (() => {
                var top = window.visible_dialog;
                if (top != null) {
                    attach (top);
                }
            });
        }

        public static void attach (
            Adw.Dialog dialog,
            Gtk.Widget? content_widget = null,
            owned CanDismissFunc? can_dismiss = null
        ) {
            unowned DialogBackdrop? existing = dialog.get_data<DialogBackdrop> (DATA_KEY);
            if (existing != null) {
                if (content_widget != null) {
                    existing.explicit_content = content_widget;
                }
                if (can_dismiss != null) {
                    existing.can_dismiss_cb = (owned) can_dismiss;
                }
                existing.schedule_attach_hooks ();
                return;
            }

            var helper = new DialogBackdrop (dialog, content_widget, (owned) can_dismiss);
            dialog.set_data<DialogBackdrop?> (DATA_KEY, helper);
        }

        private DialogBackdrop (
            Adw.Dialog dialog,
            Gtk.Widget? content_widget,
            owned CanDismissFunc? can_dismiss
        ) {
            this.dialog = dialog;
            this.explicit_content = content_widget;
            this.can_dismiss_cb = (owned) can_dismiss;

            map_handler_id = dialog.map.connect (() => {
                schedule_attach_hooks ();
            });

            if (content_widget != null) {
                hooked_child = content_widget;
                child_map_handler_id = content_widget.map.connect (() => {
                    schedule_attach_hooks ();
                });
            }

            closed_handler_id = dialog.closed.connect (() => {
                detach ();
                if (this.dialog != null) {
                    this.dialog.set_data<DialogBackdrop?> (DATA_KEY, null);
                }
            });

            schedule_attach_hooks ();
        }

        ~DialogBackdrop () {
            detach ();
        }

        private void schedule_attach_hooks () {
            attach_hooks ();
            if (attach_idle_id == 0) {
                attach_idle_id = Idle.add (() => {
                    attach_idle_id = 0;
                    attach_hooks ();
                    return GLib.Source.REMOVE;
                });
            }
        }

        private Gtk.Widget? get_card_widget () {
            if (dialog == null) {
                return null;
            }
            if (explicit_content != null && explicit_content.get_mapped ()) {
                return explicit_content;
            }
            var sheet_card = find_sheet_card (dialog);
            if (sheet_card != null && sheet_card.get_mapped ()) {
                return sheet_card;
            }
            if (dialog.child != null && dialog.child.get_mapped ()) {
                return dialog.child;
            }
            return dialog.get_mapped () ? dialog : null;
        }

        private static Gtk.Widget? find_sheet_card (Gtk.Widget root) {
            string type_name = root.get_type ().name ();
            if (type_name == "AdwFloatingSheet" || type_name == "AdwBottomSheet") {
                Gtk.Widget? fallback = null;
                for (Gtk.Widget? c = root.get_first_child (); c != null; c = c.get_next_sibling ()) {
                    if (!c.get_visible () || !c.get_mapped ()) {
                        continue;
                    }
                    string css = c.get_css_name ();
                    if (css == "sheet") {
                        return c;
                    }
                    if (css != "dimming" && c.get_type ().name () != "AdwGizmo") {
                        fallback = c;
                    }
                }
                if (fallback != null) {
                    return fallback;
                }
            }

            for (Gtk.Widget? c = root.get_first_child (); c != null; c = c.get_next_sibling ()) {
                var found = find_sheet_card (c);
                if (found != null) {
                    return found;
                }
            }
            return null;
        }

        private bool has_hook (Gtk.Widget widget) {
            foreach (var hook in hooks) {
                if (hook.widget == widget) {
                    return true;
                }
            }
            return false;
        }

        private void attach_hooks () {
            if (closing || dialog == null) {
                return;
            }

            Gtk.Widget? anchor = get_card_widget ();
            if (anchor == null) {
                anchor = dialog;
            }

            Gtk.Widget? ancestor = anchor.get_parent ();
            while (ancestor != null) {
                if (!has_hook (ancestor)) {
                    weak Gtk.Widget target = ancestor;
                    var gesture = new Gtk.GestureClick () {
                        propagation_phase = Gtk.PropagationPhase.CAPTURE
                    };
                    gesture.pressed.connect ((n_press, x, y) => {
                        on_ancestor_pressed (target, x, y);
                    });
                    ancestor.add_controller (gesture);
                    hooks.add (new Hook (ancestor, gesture));
                }
                ancestor = ancestor.get_parent ();
            }
        }

        private void on_ancestor_pressed (Gtk.Widget? target, double x, double y) {
            if (closing || dialog == null || target == null || !dialog.can_close) {
                return;
            }

            // Only dismiss the topmost visible dialog when dialogs are nested.
            var win = dialog.get_root () as Adw.ApplicationWindow;
            if (win != null && win.visible_dialog != dialog) {
                return;
            }

            if (can_dismiss_cb != null && !can_dismiss_cb ()) {
                return;
            }

            int64 now_us = GLib.get_monotonic_time ();
            if (now_us < suppress_until_us) {
                return;
            }

            // Let an open popover (ComboRow, MenuButton, EmojiChooser, pickers) close first.
            if (has_visible_popover (dialog)) {
                suppress_until_us = now_us + POPOVER_COOLDOWN_US;
                return;
            }

            var card = get_card_widget ();
            if (card == null || !card.get_mapped ()) {
                return;
            }

            Graphene.Rect bounds;
            if (card.compute_bounds (target, out bounds)) {
                if (bounds.size.width <= 0 || bounds.size.height <= 0) {
                    return;
                }
                var pt = Graphene.Point () { x = (float) x, y = (float) y };
                if (!bounds.contains_point (pt)) {
                    closing = true;
                    dialog.close ();
                }
            }
        }

        private static bool has_visible_popover (Gtk.Widget widget) {
            if (widget is Gtk.Popover && widget.get_visible ()) {
                return true;
            }
            if (widget is Gtk.MenuButton) {
                var pop = ((Gtk.MenuButton) widget).popover;
                if (pop != null && pop.get_visible ()) {
                    return true;
                }
            }
            for (Gtk.Widget? child = widget.get_first_child (); child != null; child = child.get_next_sibling ()) {
                if (has_visible_popover (child)) {
                    return true;
                }
            }
            return false;
        }

        public void detach () {
            if (attach_idle_id != 0) {
                GLib.Source.remove (attach_idle_id);
                attach_idle_id = 0;
            }

            if (dialog != null) {
                if (map_handler_id != 0 && GLib.SignalHandler.is_connected (dialog, map_handler_id)) {
                    dialog.disconnect (map_handler_id);
                }
                if (closed_handler_id != 0 && GLib.SignalHandler.is_connected (dialog, closed_handler_id)) {
                    dialog.disconnect (closed_handler_id);
                }
            }
            map_handler_id = 0;
            closed_handler_id = 0;

            if (hooked_child != null && child_map_handler_id != 0 &&
                GLib.SignalHandler.is_connected (hooked_child, child_map_handler_id)) {
                hooked_child.disconnect (child_map_handler_id);
            }
            hooked_child = null;
            child_map_handler_id = 0;

            foreach (var hook in hooks) {
                if (hook.widget != null) {
                    hook.widget.remove_controller (hook.gesture);
                }
            }
            hooks.clear ();
        }
    }
}
