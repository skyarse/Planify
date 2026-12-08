/*
 * Copyright © 2025 Alain M. (https://github.com/alainm23/planify)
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

public class Services.CalDAV.WebDAVResult : GLib.Object {
    public string body { get; construct; }
    public string? etag { get; construct; }
    public string? last_modified { get; construct; }

    public WebDAVResult (string body, string? etag, string? last_modified = null) {
        Object (body: body, etag: etag, last_modified: last_modified);
    }
}

public class Services.CalDAV.WebDAVClient : GLib.Object {

    private const int MAX_REDIRECTS = 5;

    protected Soup.Session session;

    protected string username;
    protected string password;
    protected string base_url;
    protected bool ignore_ssl;
    public string? last_response_etag { get; private set; default = null; }

    public static string normalize_etag (string? etag) {
        if (etag == null) {
            return "";
        }
        string s = etag.strip ();
        if (s.has_prefix ("W/") || s.has_prefix ("w/")) {
            s = s.substring (2).strip ();
        }
        return s;
    }

    public static string canonicalize_url (string? url, bool strip_trailing_slash = false) {
        if (url == null || url == "") {
            return "";
        }
        try {
            var uri = GLib.Uri.parse (url, GLib.UriFlags.NONE);
            string scheme = (uri.get_scheme () ?? "").down ();
            string host = (uri.get_host () ?? "").down ();
            int port = uri.get_port ();
            string raw_path = uri.get_path () ?? "";
            string path = GLib.Uri.unescape_string (raw_path) ?? raw_path;
            if (strip_trailing_slash && path.length > 1 && path.has_suffix ("/")) {
                path = path.substring (0, path.length - 1);
            }
            bool default_port = (scheme == "http" && port == 80) || (scheme == "https" && port == 443);
            if (port > 0 && !default_port) {
                return "%s://%s:%d%s".printf (scheme, host, port, path);
            }
            return "%s://%s%s".printf (scheme, host, path);
        } catch (Error e) {
            string s = url.strip ();
            if (strip_trailing_slash && s.length > 1 && s.has_suffix ("/")) {
                s = s.substring (0, s.length - 1);
            }
            return s;
        }
    }


    public WebDAVClient (Soup.Session session, string base_url, string username, string password, bool ignore_ssl = false) {
        this.session = session;
        this.base_url = base_url;
        this.username = username;
        this.password = password;
        this.ignore_ssl = ignore_ssl;
    }

    public void cleanup () {
        Services.LogService.get_default ().info ("WebDAV", "Cleaning up session");
        if (session != null) {
            session.abort ();
        }
    }

    public string get_absolute_url (string href) {
        string abs_url = null;
        try {
            abs_url = GLib.Uri.resolve_relative (base_url, href, GLib.UriFlags.NONE).to_string ();
        } catch (Error e) {
            Services.LogService.get_default ().error ("WebDAV", "Failed to resolve relative url: %s".printf (e.message));
        }
        return abs_url;
    }

    public async WebDAVMultiStatus propfind (string url, string xml, string depth, GLib.Cancellable cancellable) throws GLib.Error {
        Services.LogService.get_default ().debug ("WebDAV", "PROPFIND request (depth: %s)".printf (depth));
        return new WebDAVMultiStatus.from_string (yield send_request ("PROPFIND", url, "application/xml", xml, depth, cancellable, { Soup.Status.MULTI_STATUS }));
    }

    public async WebDAVMultiStatus report (string url, string xml, string depth, GLib.Cancellable cancellable) throws GLib.Error {
        Services.LogService.get_default ().debug ("WebDAV", "REPORT request (depth: %s)".printf (depth));
        return new WebDAVMultiStatus.from_string (yield send_request ("REPORT", url, "application/xml", xml, depth, cancellable, { Soup.Status.MULTI_STATUS }));
    }

    protected async string send_request (string method, string url, string content_type, string? body, string? depth, GLib.Cancellable? cancellable, Soup.Status[] expected_statuses, HashTable<string,string>? extra_headers = null) throws GLib.Error {
        var result = yield send_request_ex (method, url, content_type, body, depth, cancellable, expected_statuses, extra_headers);
        return result.body;
    }

    protected async WebDAVResult send_request_ex (string method, string url, string content_type, string? body, string? depth, GLib.Cancellable? cancellable, Soup.Status[] expected_statuses, HashTable<string,string>? extra_headers = null) throws GLib.Error {
        var abs_url = get_absolute_url (url);
        if (abs_url == null)
            throw new GLib.IOError.FAILED ("Invalid URL: %s".printf (url));

        for (int redirect_count = 0; redirect_count <= MAX_REDIRECTS; redirect_count++) {
            Services.LogService.get_default ().debug ("WebDAV", "%s %s".printf (method, abs_url));

            var msg = new Soup.Message (method, abs_url);
            if (msg == null)
                throw new GLib.IOError.FAILED ("Invalid URL: %s".printf (abs_url));
            msg.request_headers.append ("User-Agent", Constants.SOUP_USER_AGENT);
            // Handle 301/302/307/308 manually so WebDAV methods (PROPFIND/REPORT/PUT/DELETE)
            // keep their HTTP verb, request body, and HTTPS scheme across reverse-proxy redirects.
            msg.set_flags (Soup.MessageFlags.NO_REDIRECT);

            ulong auth_id = msg.authenticate.connect ((auth, retrying) => {
                if (retrying) {
                    Services.LogService.get_default ().error ("WebDAV", "Authentication failed, not retrying");
                    return false;
                }

                if (auth.scheme_name == "Digest" || auth.scheme_name == "Basic") {
                    auth.authenticate (this.username, this.password);
                    return true;
                }
                Services.LogService.get_default ().warn ("WebDAV", "Unsupported auth schema: %s".printf (auth.scheme_name));
                return false;
            });

            // After authentication, the body of the message needs to be set again when the message is resent.
            // https://gitlab.gnome.org/GNOME/libsoup/-/issues/358
            ulong restarted_id = msg.restarted.connect (() => {
                if (body != null) {
                    msg.set_request_body_from_bytes (content_type, new GLib.Bytes (body.data));
                }
            });

            ulong cert_id = 0;
            if (ignore_ssl) {
                cert_id = msg.accept_certificate.connect (() => {
                    return true;
                });
            }

            if (depth != null) {
                msg.request_headers.replace ("Depth", depth);
            }

            if (extra_headers != null) {
                foreach (var key in extra_headers.get_keys ())
                    msg.request_headers.replace (key, extra_headers.lookup (key));
            }

            if (body != null) {
                msg.set_request_body_from_bytes (content_type, new GLib.Bytes (body.data));
            }

            GLib.Bytes? response = null;
            try {
                response = yield session.send_and_read_async (msg, Priority.DEFAULT, cancellable);
            } catch (Error e) {
                if (e is GLib.IOError.CANCELLED) {
                    Services.LogService.get_default ().info ("WebDAV", "Request cancelled");
                    throw e;
                }
                throw new GLib.IOError.FAILED ("Request failed: %s".printf (e.message));
            } finally {
                // Disconnect signal closures unconditionally to break the msg <-> restarted cycle.
                if (auth_id != 0) {
                    msg.disconnect (auth_id);
                }
                if (restarted_id != 0) {
                    msg.disconnect (restarted_id);
                }
                if (cert_id != 0) {
                    msg.disconnect (cert_id);
                }
            }

            if ((msg.status_code == 301 || msg.status_code == 302 || msg.status_code == 307 || msg.status_code == 308) &&
                redirect_count < MAX_REDIRECTS) {
                string? location = msg.response_headers.get_one ("Location");
                if (location != null && location.strip () != "") {
                    string? next_url = null;
                    try {
                        next_url = GLib.Uri.resolve_relative (abs_url, location.strip (), GLib.UriFlags.NONE);
                    } catch (Error e) {
                        next_url = null;
                    }
                    if (next_url != null) {
                        var old_scheme = GLib.Uri.parse_scheme (abs_url);
                        var new_scheme = GLib.Uri.parse_scheme (next_url);
                        if (old_scheme == "https" && new_scheme == "http" && next_url.has_prefix ("http://")) {
                            next_url = "https" + next_url.substring (4);
                        }
                        abs_url = next_url;
                        continue;
                    }
                }
            }

            bool ok = false;
            foreach (var code in expected_statuses) {
                if (msg.status_code == code) {
                    ok = true;
                    break;
                }
            }

            if (!ok) {
                var err_data = response != null ? response.get_data () : new uint8[0];
                err_data += '\0';
                var response_text = (string) err_data;
                Services.LogService.get_default ().error ("WebDAV", "%s %s failed: HTTP %u %s".printf (method, abs_url, msg.status_code, msg.reason_phrase ?? ""));
                throw new GLib.IOError.FAILED (
                    "%s %s failed: HTTP %u %s\n%s".printf (
                        method, abs_url, msg.status_code, msg.reason_phrase ?? "", response_text ?? "")
                );
            }

            var response_data = response != null ? response.get_data () : new uint8[0];
            response_data += '\0';

            string? etag = msg.response_headers.get_one ("ETag");
            string? last_mod = msg.response_headers.get_one ("Last-Modified");
            last_response_etag = etag;

            return new WebDAVResult ((string) response_data, etag, last_mod);
        }

        throw new GLib.IOError.FAILED ("Too many redirects for %s %s".printf (method, url));
    }

}


public class Services.CalDAV.WebDAVMultiStatus : Object {
    private GXml.DomElement root;

    public WebDAVMultiStatus.from_string (string xml) throws GLib.Error {
        this.root = new GXml.XDocument.from_string (xml).document_element;
    }

    public void debug_print () {
        if (root != null) {
            Services.LogService.get_default ().debug ("WebDAV", "Response XML root: %s".printf (root.node_name));
        }
    }

    public Gee.ArrayList<WebDAVResponse> responses () {
        var list = new Gee.ArrayList<WebDAVResponse> ();
        if (root == null) {
            return list;
        }
        foreach (var resp in root.get_elements_by_tag_name ("response")) {
            list.add (new WebDAVResponse (resp));
        }
        return list;
    }

    public string ? get_first_text_content_by_tag_name (string tag_name) {
        if (root == null) {
            return null;
        }
        foreach (var h in root.get_elements_by_tag_name (tag_name)) {
            if (h.text_content == null) {
                continue;
            }
            var text = h.text_content.strip ();
            if (text != null && text.length > 0) {
                return text;
            }
        }

        return null;
    }
}


public class Services.CalDAV.WebDAVResponse : Object {
    public string? href { get; private set; }
    public Soup.Status status { get; private set; default = Soup.Status.NONE; }
    private GXml.DomElement element;

    public WebDAVResponse (GXml.DomElement element) {
        this.element = element;
        parse_href ();
        parse_status ();
    }

    private void parse_href () {
        foreach (var h in element.get_elements_by_tag_name ("href")) {
            if (h.text_content == null) {
                continue;
            }
            var text = h.text_content.strip ();
            if (text != null && text.length > 0) {
                href = text;
                break;
            }
        }
    }

    private void parse_status () {
        foreach (var s in element.get_elements_by_tag_name ("status")) {
            if (s.text_content == null) {
                continue;
            }
            var text = s.text_content.strip ();
            if (text != null && text.length > 0) {
                status = parse_status_line (text);
                break;
            }
        }
    }

    private Soup.Status parse_status_line (string status_line) {
        Soup.HTTPVersion ver;
        uint code;
        string reason;

        if (Soup.headers_parse_status_line (status_line, out ver, out code, out reason)) {
            return (Soup.Status) code;
        }

        return Soup.Status.NONE;
    }

    public Gee.ArrayList<WebDAVPropStat> propstats () {
        var results = new Gee.ArrayList<WebDAVPropStat> ();
        foreach (var ps in element.get_elements_by_tag_name ("propstat")) {
            results.add (new WebDAVPropStat (ps));
        }
        return results;
    }
}


public class Services.CalDAV.WebDAVPropStat : Object {
    public Soup.Status status { get; private set; }
    public GXml.DomElement prop { get; private set; }

    public WebDAVPropStat (GXml.DomElement element) {
        var status_list = element.get_elements_by_tag_name ("status");
        if (status_list.length == 1 && status_list[0].text_content != null) {
            var text = status_list[0].text_content.strip ();
            if (text != null && text.length > 0)
                status = parse_status_line (text);
        }

        var prop_list = element.get_elements_by_tag_name ("prop");
        if (prop_list.length == 1) {
            prop = prop_list[0];
        }
    }

    private Soup.Status parse_status_line (string status_line) {
        Soup.HTTPVersion ver;
        uint code;
        string reason;

        if (Soup.headers_parse_status_line (status_line, out ver, out code, out reason)) {
            return (Soup.Status) code;
        }

        return Soup.Status.NONE;
    }

    public GXml.DomElement? get_first_prop_with_tagname (string tagname) {
        if (prop == null) {
            return null;
        }

        foreach (var e in prop.get_elements_by_tag_name (tagname)) {
            return e;
        }

        return null;
    }

}
