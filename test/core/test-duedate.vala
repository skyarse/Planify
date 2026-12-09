/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Unit tests for Objects.DueDate serialization, recurrence metadata, duplication, and reset.
 */

namespace Planify.Tests.DueDate {
    void test_json_roundtrip () {
        var due = new Objects.DueDate ();
        due.date = "2026-12-10T14:30:00";
        due.recurrence_string = "every 2 weeks";
        due.time_zone = "UTC";
        due.is_recurring = true;
        due.recurrency_type = RecurrencyType.EVERY_WEEK;
        due.recurrency_interval = 2;
        due.recurrency_weeks = "1,3,5";
        due.recurrency_count = 4;
        due.recurrency_end = "";
        due.recurrency_last_day_of_month = true;
        due.recurrency_from_completion = true;

        string serialized = due.to_string ();
        var obj = Utils.JsonUtils.get_object (serialized);
        assert_nonnull (obj);

        var parsed = new Objects.DueDate.from_json (obj);
        assert_cmpstr (parsed.date, CompareOperator.EQ, due.date);
        assert_cmpstr (parsed.recurrence_string, CompareOperator.EQ, due.recurrence_string);
        assert_cmpstr (parsed.time_zone, CompareOperator.EQ, due.time_zone);
        assert_true (parsed.is_recurring);
        assert_true (parsed.recurrency_type == RecurrencyType.EVERY_WEEK);
        assert_cmpint (parsed.recurrency_interval, CompareOperator.EQ, 2);
        assert_cmpstr (parsed.recurrency_weeks, CompareOperator.EQ, "1,3,5");
        assert_cmpint (parsed.recurrency_count, CompareOperator.EQ, 4);
        assert_cmpstr (parsed.recurrency_end, CompareOperator.EQ, "");
        assert_true (parsed.recurrency_last_day_of_month);
        assert_true (parsed.recurrency_from_completion);
        assert_true (due.is_recurrency_equal (parsed));
        assert_true (parsed.has_weeks);
    }

    void test_duplicate_equality_and_reset () {
        var due = new Objects.DueDate ();
        due.date = "2026-12-15";
        due.recurrence_string = "every month";
        due.time_zone = "Europe/Moscow";
        due.is_recurring = true;
        due.recurrency_type = RecurrencyType.EVERY_MONTH;
        due.recurrency_interval = 1;
        due.recurrency_count = 3;
        due.recurrence_supported = true;

        var copy = due.duplicate ();
        assert_true (due.is_recurrency_equal (copy));
        assert_cmpstr (copy.date, CompareOperator.EQ, due.date);
        assert_true (copy.recurrence_supported);

        copy.recurrency_interval = 2;
        assert_false (due.is_recurrency_equal (copy));

        due.reset ();
        assert_cmpstr (due.date, CompareOperator.EQ, "");
        assert_cmpstr (due.recurrence_string, CompareOperator.EQ, "");
        assert_cmpstr (due.time_zone, CompareOperator.EQ, "");
        assert_true (due.recurrency_type == RecurrencyType.NONE);
        assert_cmpint (due.recurrency_interval, CompareOperator.EQ, 0);
        assert_false (due.is_recurring);
    }

    void test_recurrency_end_types () {
        var due = new Objects.DueDate ();
        assert_true (due.end_type == RecurrencyEndType.NEVER);
        assert_false (due.is_recurrency_end);
        assert_false (due.has_weeks);

        due.recurrency_count = 2;
        assert_true (due.end_type == RecurrencyEndType.AFTER);
        assert_false (due.is_recurrency_end);

        due.recurrency_count = 1;
        assert_true (due.is_recurrency_end);

        due.recurrency_end = "2026-12-31";
        assert_true (due.end_type == RecurrencyEndType.ON_DATE);
    }

    public void register_tests () {
        Test.add_func ("/core/duedate/json_roundtrip", test_json_roundtrip);
        Test.add_func ("/core/duedate/duplicate_equality_and_reset", test_duplicate_equality_and_reset);
        Test.add_func ("/core/duedate/recurrency_end_types", test_recurrency_end_types);
    }
}
