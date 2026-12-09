/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Minimal, dependency-free standard ZIP (PKZIP 2.0) writer and reader
 * built on GLib/GIO raw deflate streams (GLib.ZlibCompressor / ZlibDecompressor).
 */

namespace Utils {

    public errordomain ZipError {
        INVALID_ARCHIVE,
        UNSAFE_PATH,
        UNSUPPORTED_METHOD,
        CRC_MISMATCH,
        ENTRY_NOT_FOUND
    }

    public class ZipArchive : GLib.Object {
        private const uint32 SIG_LFH = 0x04034b50u;
        private const uint32 SIG_CDH = 0x02014b50u;
        private const uint32 SIG_EOCD = 0x06054b50u;
        private const uint16 FLAG_UTF8 = 0x0800;
        private const uint16 METHOD_STORE = 0;
        private const uint16 METHOD_DEFLATE = 8;

        private static uint32[] crc_table;

        private static void ensure_crc_table () {
            if (crc_table.length == 256) {
                return;
            }
            crc_table = new uint32[256];
            for (uint32 i = 0; i < 256; i++) {
                uint32 c = i;
                for (int k = 0; k < 8; k++) {
                    if ((c & 1u) != 0) {
                        c = 0xEDB88320u ^ (c >> 1);
                    } else {
                        c = c >> 1;
                    }
                }
                crc_table[i] = c;
            }
        }

        public static uint32 crc32 (uint8[] data) {
            ensure_crc_table ();
            uint32 c = 0xFFFFFFFFu;
            for (int i = 0; i < data.length; i++) {
                c = crc_table[(c ^ data[i]) & 0xFFu] ^ (c >> 8);
            }
            return c ^ 0xFFFFFFFFu;
        }

        public static bool is_safe_entry_name (string name) {
            if (name == "" || name.has_prefix ("/") || name.has_prefix ("\\")) {
                return false;
            }
            if ("\\" in name) {
                return false;
            }
            foreach (string part in name.split ("/")) {
                if (part == "..") {
                    return false;
                }
            }
            return true;
        }

        public static string sanitize_filename (string name) {
            var sb = new StringBuilder ();
            string trimmed = name.strip ();
            if (trimmed == "") {
                return "attachment";
            }
            int idx = 0;
            unichar ch;
            while (trimmed.get_next_char (ref idx, out ch)) {
                if (ch == '/' || ch == '\\' || ch == '\0' || ch == ':' || ch < 0x20) {
                    sb.append_c ('_');
                } else {
                    sb.append_unichar (ch);
                }
            }
            string res = sb.str.strip ();
            if (res == "" || res == "." || res == "..") {
                return "attachment";
            }
            return res;
        }

        public static bool is_zip_file (string file_path) {
            try {
                var file = GLib.File.new_for_path (file_path);
                if (!file.query_exists ()) {
                    return false;
                }
                var stream = file.read (null);
                uint8[] header = new uint8[4];
                size_t bytes_read = 0;
                stream.read_all (header, out bytes_read, null);
                stream.close (null);
                if (bytes_read < 4) {
                    return false;
                }
                bool is_lfh = (header[0] == 0x50 && header[1] == 0x4B && header[2] == 0x03 && header[3] == 0x04);
                bool is_eocd = (header[0] == 0x50 && header[1] == 0x4B && header[2] == 0x05 && header[3] == 0x06);
                return is_lfh || is_eocd;
            } catch (Error e) {
                return false;
            }
        }

        internal static void append_u16 (GLib.ByteArray buf, uint16 val) {
            uint8[] bytes = {
                (uint8) (val & 0xFF),
                (uint8) ((val >> 8) & 0xFF)
            };
            buf.append (bytes);
        }

        internal static void append_u32 (GLib.ByteArray buf, uint32 val) {
            uint8[] bytes = {
                (uint8) (val & 0xFF),
                (uint8) ((val >> 8) & 0xFF),
                (uint8) ((val >> 16) & 0xFF),
                (uint8) ((val >> 24) & 0xFF)
            };
            buf.append (bytes);
        }

        internal static uint16 read_u16 (uint8[] buf, int offset) {
            return (uint16) buf[offset] | ((uint16) buf[offset + 1] << 8);
        }

        internal static uint32 read_u32 (uint8[] buf, int offset) {
            return (uint32) buf[offset]
                | ((uint32) buf[offset + 1] << 8)
                | ((uint32) buf[offset + 2] << 16)
                | ((uint32) buf[offset + 3] << 24);
        }

        internal static void get_dos_datetime (out uint16 dos_time, out uint16 dos_date) {
            var now = new GLib.DateTime.now_local ();
            int year = int.max (1980, int.min (2107, now.get_year ()));
            dos_time = (uint16) (((now.get_hour () & 0x1F) << 11)
                | ((now.get_minute () & 0x3F) << 5)
                | ((now.get_second () / 2) & 0x1F));
            dos_date = (uint16) ((((year - 1980) & 0x7F) << 9)
                | ((now.get_month () & 0x0F) << 5)
                | (now.get_day_of_month () & 0x1F));
        }

        internal static GLib.Bytes deflate_raw (uint8[] input) throws Error {
            var mem = new GLib.MemoryOutputStream.resizable ();
            var compressor = new GLib.ZlibCompressor (GLib.ZlibCompressorFormat.RAW, 6);
            var conv = new GLib.ConverterOutputStream (mem, compressor);
            size_t written = 0;
            if (input.length > 0) {
                conv.write_all (input, out written, null);
            }
            conv.close (null);
            return mem.steal_as_bytes ();
        }

        internal static GLib.Bytes inflate_raw (uint8[] input) throws Error {
            var mem = new GLib.MemoryOutputStream.resizable ();
            var decompressor = new GLib.ZlibDecompressor (GLib.ZlibCompressorFormat.RAW);
            var conv = new GLib.ConverterOutputStream (mem, decompressor);
            size_t written = 0;
            if (input.length > 0) {
                conv.write_all (input, out written, null);
            }
            conv.close (null);
            return mem.steal_as_bytes ();
        }

        public class Writer : GLib.Object {
            private class EntryRecord {
                public string name;
                public uint16 method;
                public uint16 dos_time;
                public uint16 dos_date;
                public uint32 crc;
                public uint32 compressed_size;
                public uint32 uncompressed_size;
                public uint32 local_header_offset;
            }

            private GLib.ByteArray archive_buf = new GLib.ByteArray ();
            private Gee.ArrayList<EntryRecord> records = new Gee.ArrayList<EntryRecord> ();

            public void add_bytes (string name, uint8[] data) throws Error {
                if (!ZipArchive.is_safe_entry_name (name)) {
                    throw new ZipError.UNSAFE_PATH ("Unsafe ZIP entry path: %s", name);
                }

                uint32 crc = ZipArchive.crc32 (data);
                uint32 uncompressed_size = (uint32) data.length;
                uint16 method = METHOD_STORE;
                GLib.Bytes? compressed_bytes = null;
                unowned uint8[] payload = data;

                if (data.length > 0) {
                    compressed_bytes = ZipArchive.deflate_raw (data);
                    unowned uint8[] deflated = compressed_bytes.get_data ();
                    if (deflated.length < data.length) {
                        method = METHOD_DEFLATE;
                        payload = deflated;
                    }
                }

                uint16 dos_time;
                uint16 dos_date;
                ZipArchive.get_dos_datetime (out dos_time, out dos_date);

                unowned uint8[] name_bytes = name.data;
                uint32 offset = archive_buf.len;

                // Local File Header
                ZipArchive.append_u32 (archive_buf, SIG_LFH);
                ZipArchive.append_u16 (archive_buf, 20); // version needed: 2.0
                ZipArchive.append_u16 (archive_buf, FLAG_UTF8);
                ZipArchive.append_u16 (archive_buf, method);
                ZipArchive.append_u16 (archive_buf, dos_time);
                ZipArchive.append_u16 (archive_buf, dos_date);
                ZipArchive.append_u32 (archive_buf, crc);
                ZipArchive.append_u32 (archive_buf, (uint32) payload.length);
                ZipArchive.append_u32 (archive_buf, uncompressed_size);
                ZipArchive.append_u16 (archive_buf, (uint16) name_bytes.length);
                ZipArchive.append_u16 (archive_buf, 0); // extra field length
                archive_buf.append (name_bytes);
                if (payload.length > 0) {
                    archive_buf.append (payload);
                }

                var rec = new EntryRecord ();
                rec.name = name;
                rec.method = method;
                rec.dos_time = dos_time;
                rec.dos_date = dos_date;
                rec.crc = crc;
                rec.compressed_size = (uint32) payload.length;
                rec.uncompressed_size = uncompressed_size;
                rec.local_header_offset = offset;
                records.add (rec);
            }

            public void add_text (string name, string text) throws Error {
                add_bytes (name, text.data);
            }

            public void add_file (string name, GLib.File source_file) throws Error {
                uint8[] contents;
                source_file.load_contents (null, out contents, null);
                add_bytes (name, contents);
            }

            public void write_to_file (string dest_path) throws Error {
                uint32 cd_offset = archive_buf.len;

                foreach (var rec in records) {
                    unowned uint8[] name_bytes = rec.name.data;
                    ZipArchive.append_u32 (archive_buf, SIG_CDH);
                    ZipArchive.append_u16 (archive_buf, 20); // version made by
                    ZipArchive.append_u16 (archive_buf, 20); // version needed
                    ZipArchive.append_u16 (archive_buf, FLAG_UTF8);
                    ZipArchive.append_u16 (archive_buf, rec.method);
                    ZipArchive.append_u16 (archive_buf, rec.dos_time);
                    ZipArchive.append_u16 (archive_buf, rec.dos_date);
                    ZipArchive.append_u32 (archive_buf, rec.crc);
                    ZipArchive.append_u32 (archive_buf, rec.compressed_size);
                    ZipArchive.append_u32 (archive_buf, rec.uncompressed_size);
                    ZipArchive.append_u16 (archive_buf, (uint16) name_bytes.length);
                    ZipArchive.append_u16 (archive_buf, 0); // extra len
                    ZipArchive.append_u16 (archive_buf, 0); // comment len
                    ZipArchive.append_u16 (archive_buf, 0); // disk number start
                    ZipArchive.append_u16 (archive_buf, 0); // internal attrs
                    ZipArchive.append_u32 (archive_buf, 0); // external attrs
                    ZipArchive.append_u32 (archive_buf, rec.local_header_offset);
                    archive_buf.append (name_bytes);
                }

                uint32 cd_size = archive_buf.len - cd_offset;

                // End of Central Directory Record
                ZipArchive.append_u32 (archive_buf, SIG_EOCD);
                ZipArchive.append_u16 (archive_buf, 0); // disk number
                ZipArchive.append_u16 (archive_buf, 0); // cd start disk
                ZipArchive.append_u16 (archive_buf, (uint16) records.size);
                ZipArchive.append_u16 (archive_buf, (uint16) records.size);
                ZipArchive.append_u32 (archive_buf, cd_size);
                ZipArchive.append_u32 (archive_buf, cd_offset);
                ZipArchive.append_u16 (archive_buf, 0); // comment len

                string? parent_dir = Path.get_dirname (dest_path);
                if (parent_dir != null && parent_dir != "" && parent_dir != ".") {
                    DirUtils.create_with_parents (parent_dir, 0700);
                }

                var file = GLib.File.new_for_path (dest_path);
                var stream = file.replace (null, false, GLib.FileCreateFlags.PRIVATE, null);
                size_t written = 0;
                stream.write_all (archive_buf.data, out written, null);
                stream.close (null);
            }
        }

        public class Reader : GLib.Object {
            private class EntryInfo {
                public string name;
                public uint16 method;
                public uint32 crc;
                public uint32 compressed_size;
                public uint32 uncompressed_size;
                public uint32 local_header_offset;
            }

            private uint8[] raw_data;
            private Gee.HashMap<string, EntryInfo> entries = new Gee.HashMap<string, EntryInfo> ();

            public Reader.from_file (string zip_path) throws Error {
                var file = GLib.File.new_for_path (zip_path);
                file.load_contents (null, out raw_data, null);
                parse_central_directory ();
            }

            private void parse_central_directory () throws Error {
                if (raw_data.length < 22) {
                    throw new ZipError.INVALID_ARCHIVE ("ZIP file is too small");
                }

                int min_pos = int.max (0, raw_data.length - 65557);
                int eocd_pos = -1;
                for (int pos = raw_data.length - 22; pos >= min_pos; pos--) {
                    if (ZipArchive.read_u32 (raw_data, pos) == SIG_EOCD) {
                        uint16 comment_len = ZipArchive.read_u16 (raw_data, pos + 20);
                        if (pos + 22 + comment_len == raw_data.length) {
                            eocd_pos = pos;
                            break;
                        }
                    }
                }

                if (eocd_pos < 0) {
                    throw new ZipError.INVALID_ARCHIVE ("End of central directory record not found");
                }

                uint16 total_entries = ZipArchive.read_u16 (raw_data, eocd_pos + 10);
                uint32 cd_size = ZipArchive.read_u32 (raw_data, eocd_pos + 12);
                uint32 cd_offset = ZipArchive.read_u32 (raw_data, eocd_pos + 16);

                if (cd_offset + cd_size > raw_data.length) {
                    throw new ZipError.INVALID_ARCHIVE ("Central directory exceeds archive bounds");
                }

                int cursor = (int) cd_offset;
                for (int i = 0; i < total_entries; i++) {
                    if (cursor + 46 > raw_data.length) {
                        throw new ZipError.INVALID_ARCHIVE ("Truncated central directory entry");
                    }
                    if (ZipArchive.read_u32 (raw_data, cursor) != SIG_CDH) {
                        throw new ZipError.INVALID_ARCHIVE ("Invalid central directory header signature");
                    }

                    uint16 method = ZipArchive.read_u16 (raw_data, cursor + 10);
                    uint32 crc = ZipArchive.read_u32 (raw_data, cursor + 16);
                    uint32 comp_size = ZipArchive.read_u32 (raw_data, cursor + 20);
                    uint32 uncomp_size = ZipArchive.read_u32 (raw_data, cursor + 24);
                    uint16 name_len = ZipArchive.read_u16 (raw_data, cursor + 28);
                    uint16 extra_len = ZipArchive.read_u16 (raw_data, cursor + 30);
                    uint16 comment_len = ZipArchive.read_u16 (raw_data, cursor + 32);
                    uint32 local_off = ZipArchive.read_u32 (raw_data, cursor + 42);

                    int name_start = cursor + 46;
                    if (name_start + name_len + extra_len + comment_len > raw_data.length) {
                        throw new ZipError.INVALID_ARCHIVE ("Central directory entry extends past EOF");
                    }

                    uint8[] name_buf = new uint8[name_len + 1];
                    for (int b = 0; b < name_len; b++) {
                        name_buf[b] = raw_data[name_start + b];
                    }
                    name_buf[name_len] = 0;
                    string name = (string) name_buf;

                    if (ZipArchive.is_safe_entry_name (name)) {
                        var info = new EntryInfo ();
                        info.name = name;
                        info.method = method;
                        info.crc = crc;
                        info.compressed_size = comp_size;
                        info.uncompressed_size = uncomp_size;
                        info.local_header_offset = local_off;
                        entries[name] = info;
                    }

                    cursor = name_start + name_len + extra_len + comment_len;
                }
            }

            public bool has_entry (string name) {
                return entries.has_key (name);
            }

            public Gee.ArrayList<string> list_entries () {
                var list = new Gee.ArrayList<string> ();
                foreach (var key in entries.keys) {
                    list.add (key);
                }
                return list;
            }

            public GLib.Bytes read_entry_bytes (string name) throws Error {
                if (!entries.has_key (name)) {
                    throw new ZipError.ENTRY_NOT_FOUND ("ZIP entry not found: %s", name);
                }

                var info = entries[name];
                int lfh = (int) info.local_header_offset;
                if (lfh + 30 > raw_data.length || ZipArchive.read_u32 (raw_data, lfh) != SIG_LFH) {
                    throw new ZipError.INVALID_ARCHIVE ("Invalid local file header for entry: %s", name);
                }

                uint16 name_len = ZipArchive.read_u16 (raw_data, lfh + 26);
                uint16 extra_len = ZipArchive.read_u16 (raw_data, lfh + 28);
                int data_start = lfh + 30 + name_len + extra_len;
                int data_end = data_start + (int) info.compressed_size;
                if (data_start < 0 || data_end > raw_data.length) {
                    throw new ZipError.INVALID_ARCHIVE ("Entry payload exceeds archive bounds: %s", name);
                }

                uint8[] slice = raw_data[data_start:data_end];
                GLib.Bytes result;

                if (info.method == METHOD_STORE) {
                    result = new GLib.Bytes (slice);
                } else if (info.method == METHOD_DEFLATE) {
                    result = ZipArchive.inflate_raw (slice);
                } else {
                    throw new ZipError.UNSUPPORTED_METHOD ("Unsupported ZIP compression method %u for %s", info.method, name);
                }

                unowned uint8[] out_bytes = result.get_data ();
                if ((uint32) out_bytes.length != info.uncompressed_size) {
                    throw new ZipError.INVALID_ARCHIVE ("Uncompressed size mismatch for %s", name);
                }
                if (ZipArchive.crc32 (out_bytes) != info.crc) {
                    throw new ZipError.CRC_MISMATCH ("CRC-32 mismatch for %s", name);
                }

                return result;
            }

            public string read_entry_text (string name) throws Error {
                var bytes = read_entry_bytes (name);
                unowned uint8[] data = bytes.get_data ();
                uint8[] nul_terminated = new uint8[data.length + 1];
                for (int i = 0; i < data.length; i++) {
                    nul_terminated[i] = data[i];
                }
                nul_terminated[data.length] = 0;
                return (string) nul_terminated;
            }

            public void extract_entry_to_file (string name, string dest_path) throws Error {
                var bytes = read_entry_bytes (name);
                string? parent_dir = Path.get_dirname (dest_path);
                if (parent_dir != null && parent_dir != "" && parent_dir != ".") {
                    DirUtils.create_with_parents (parent_dir, 0700);
                }

                var file = GLib.File.new_for_path (dest_path);
                var stream = file.replace (null, false, GLib.FileCreateFlags.NONE, null);
                unowned uint8[] data = bytes.get_data ();
                if (data.length > 0) {
                    size_t written = 0;
                    stream.write_all (data, out written, null);
                }
                stream.close (null);
            }
        }
    }
}
