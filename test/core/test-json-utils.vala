/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Unit tests for Utils.JsonUtils, including empty/malformed JSON safety.
 */

namespace Planify.Tests.JsonUtils {
    void test_empty_and_malformed_inputs () {
        assert_null (Utils.JsonUtils.get_object (""));
        assert_null (Utils.JsonUtils.get_object ("   "));
        assert_null (Utils.JsonUtils.get_object ("{not valid json"));

        assert_cmpstr (Utils.JsonUtils.get_string ("", "key"), CompareOperator.EQ, "");
        assert_cmpint (Utils.JsonUtils.get_int ("", "count"), CompareOperator.EQ, 0);
        assert_false (Utils.JsonUtils.get_bool ("", "flag"));
        assert_false (Utils.JsonUtils.has_member ("", "key"));
        assert_false (Utils.JsonUtils.is_null_member ("", "key"));

        assert_false (Utils.JsonUtils.has_member ("{broken", "key"));
        assert_false (Utils.JsonUtils.is_null_member ("{broken", "key"));
    }

    void test_read_members_and_nulls () {
        string json = """{"name":"Planlet","count":42,"enabled":true,"empty":null}""";

        assert_true (Utils.JsonUtils.has_member (json, "name"));
        assert_true (Utils.JsonUtils.has_member (json, "empty"));
        assert_false (Utils.JsonUtils.has_member (json, "missing"));

        assert_false (Utils.JsonUtils.is_null_member (json, "name"));
        assert_true (Utils.JsonUtils.is_null_member (json, "empty"));
        assert_false (Utils.JsonUtils.is_null_member (json, "missing"));

        assert_cmpstr (Utils.JsonUtils.get_string (json, "name"), CompareOperator.EQ, "Planlet");
        assert_cmpstr (Utils.JsonUtils.get_string (json, "empty"), CompareOperator.EQ, "");
        assert_cmpstr (Utils.JsonUtils.get_string (json, "missing"), CompareOperator.EQ, "");

        assert_cmpint (Utils.JsonUtils.get_int (json, "count"), CompareOperator.EQ, 42);
        assert_cmpint (Utils.JsonUtils.get_int (json, "empty"), CompareOperator.EQ, 0);
        assert_cmpint (Utils.JsonUtils.get_int (json, "missing"), CompareOperator.EQ, 0);

        assert_true (Utils.JsonUtils.get_bool (json, "enabled"));
        assert_false (Utils.JsonUtils.get_bool (json, "empty"));
        assert_false (Utils.JsonUtils.get_bool (json, "missing"));
    }

    void test_set_int_preserves_and_handles_empty () {
        string from_empty = Utils.JsonUtils.set_int ("", "version", 3);
        assert_true (Utils.JsonUtils.has_member (from_empty, "version"));
        assert_cmpint (Utils.JsonUtils.get_int (from_empty, "version"), CompareOperator.EQ, 3);

        string from_broken = Utils.JsonUtils.set_int ("{bad", "retries", 2);
        assert_cmpint (Utils.JsonUtils.get_int (from_broken, "retries"), CompareOperator.EQ, 2);

        string updated = Utils.JsonUtils.set_int ("""{"name":"Inbox","order":1}""", "order", 7);
        assert_cmpstr (Utils.JsonUtils.get_string (updated, "name"), CompareOperator.EQ, "Inbox");
        assert_cmpint (Utils.JsonUtils.get_int (updated, "order"), CompareOperator.EQ, 7);
    }

    public void register_tests () {
        Test.add_func ("/core/json_utils/empty_and_malformed", test_empty_and_malformed_inputs);
        Test.add_func ("/core/json_utils/read_members_and_nulls", test_read_members_and_nulls);
        Test.add_func ("/core/json_utils/set_int", test_set_int_preserves_and_handles_empty);
    }
}
