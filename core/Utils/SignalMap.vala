/*
 * Safe weak-reference signal connection tracker.
 * Uses GLib.WeakRef so finalized targets resolve to null instead of dangling pointers.
 */

public class Utils.SignalMap {
    public class Entry {
        public ulong key;
        public GLib.Object value;

        public Entry (ulong key, GLib.Object value) {
            this.key = key;
            this.value = value;
        }
    }

    private class WeakSlot : GLib.Object {
        public ulong handler_id;
        private GLib.WeakRef target;

        public WeakSlot (ulong handler_id, GLib.Object obj) {
            this.handler_id = handler_id;
            target.set (obj);
        }

        public GLib.Object? resolve () {
            return target.get ();
        }
    }

    private Gee.ArrayList<WeakSlot> slots = new Gee.ArrayList<WeakSlot> ();

    public void @set (ulong handler_id, GLib.Object? obj) {
        if (handler_id == 0 || obj == null) {
            return;
        }
        slots.add (new WeakSlot (handler_id, obj));
    }

    public Gee.ArrayList<Entry> entries {
        owned get {
            var live = new Gee.ArrayList<Entry> ();
            foreach (var slot in slots) {
                GLib.Object? obj = slot.resolve ();
                if (obj != null && GLib.SignalHandler.is_connected (obj, slot.handler_id)) {
                    live.add (new Entry (slot.handler_id, obj));
                }
            }
            return live;
        }
    }

    public bool unset (ulong handler_id) {
        for (int i = slots.size - 1; i >= 0; i--) {
            if (slots[i].handler_id == handler_id) {
                slots.remove_at (i);
                return true;
            }
        }
        return false;
    }

    public void disconnect_all () {
        foreach (var slot in slots) {
            GLib.Object? obj = slot.resolve ();
            if (obj != null && GLib.SignalHandler.is_connected (obj, slot.handler_id)) {
                obj.disconnect (slot.handler_id);
            }
        }
        slots.clear ();
    }

    public void clear () {
        slots.clear ();
    }
}
