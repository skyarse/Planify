/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Unit tests for Russian/bilingual Chrono natural date parsing and QuickAdd text stripping.
 */

namespace Planify.Tests.DateRecognition {
    void test_russian_month_and_stripping () {
        var chrono = new Chrono.Core ("ru");

        // Mixed case Russian month without year + trailing space and task text
        string input1 = "17 Июля   купить подарок";
        var res1 = chrono.parse (input1);
        assert_nonnull (res1);
        assert_nonnull (res1.date);
        assert_cmpint (res1.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (res1.date.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpstr (res1.matched_text, CompareOperator.EQ, "17 Июля");

        // Year without explicit value must not be in the past relative to today
        var now = new DateTime.now_local ();
        var today = new DateTime.local (now.get_year (), now.get_month (), now.get_day_of_month (), 0, 0, 0);
        assert_true (res1.date.compare (today) >= 0);

        string cleaned1 = Util.strip_detected_date_text (input1, res1.start_index, res1.end_index);
        assert_cmpstr (cleaned1, CompareOperator.EQ, "Купить подарок");

        // Explicit year is preserved verbatim
        string input2 = "17 июля 2028 поход в горы";
        var res2 = chrono.parse (input2);
        assert_nonnull (res2);
        assert_nonnull (res2.date);
        assert_cmpint (res2.date.get_year (), CompareOperator.EQ, 2028);
        assert_cmpint (res2.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (res2.date.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpstr (Util.strip_detected_date_text (input2, res2.start_index, res2.end_index), CompareOperator.EQ, "Поход в горы");

        // Date in the middle and at the end
        string input3 = "купить 17 июля   молоко";
        var res3 = chrono.parse (input3);
        assert_nonnull (res3);
        assert_cmpstr (Util.strip_detected_date_text (input3, res3.start_index, res3.end_index), CompareOperator.EQ, "Купить молоко");

        string input4 = "купить молоко 17 июля ";
        var res4 = chrono.parse (input4);
        assert_nonnull (res4);
        assert_cmpstr (Util.strip_detected_date_text (input4, res4.start_index, res4.end_index), CompareOperator.EQ, "Купить молоко");

        // Only date + trailing spaces -> empty text
        string input5 = "17 июля ";
        var res5 = chrono.parse (input5);
        assert_nonnull (res5);
        assert_cmpstr (Util.strip_detected_date_text (input5, res5.start_index, res5.end_index), CompareOperator.EQ, "");

        // Invalid date (Feb 31) returns null instead of crashing
        assert_null (chrono.parse ("31 февраля тест"));
    }

    void test_russian_casual_relative_weekday_and_recurrence () {
        var chrono = new Chrono.Core ("ru");

        // Casual date + time
        string input = "завтра в 15:30 созвон";
        var res = chrono.parse (input);
        assert_nonnull (res);
        assert_nonnull (res.date);
        assert_cmpint (res.date.get_hour (), CompareOperator.EQ, 15);
        assert_cmpint (res.date.get_minute (), CompareOperator.EQ, 30);
        assert_cmpstr (Util.strip_detected_date_text (input, res.start_index, res.end_index), CompareOperator.EQ, "Созвон");

        // Relative date
        string rel_input = "через 3 дня сдать отчёт";
        var rel_res = chrono.parse (rel_input);
        assert_nonnull (rel_res);
        assert_nonnull (rel_res.date);
        assert_cmpstr (Util.strip_detected_date_text (rel_input, rel_res.start_index, rel_res.end_index), CompareOperator.EQ, "Сдать отчёт");

        // Weekday
        string wd_input = "в пятницу встреча";
        var wd_res = chrono.parse (wd_input);
        assert_nonnull (wd_res);
        assert_nonnull (wd_res.date);
        assert_cmpint (wd_res.date.get_day_of_week (), CompareOperator.EQ, 5);
        assert_cmpstr (Util.strip_detected_date_text (wd_input, wd_res.start_index, wd_res.end_index), CompareOperator.EQ, "Встреча");

        // Recurrence
        var rec_res = chrono.parse ("каждые 2 недели", true);
        assert_nonnull (rec_res);
        assert_nonnull (rec_res.recurrence);
        assert_true (rec_res.recurrence.recurrence_type == Chrono.RecurrenceType.WEEKLY);
        assert_cmpint (rec_res.recurrence.interval, CompareOperator.EQ, 2);

        // Bilingual fallback (Russian date in EN locale, English date in RU locale)
        var en_chrono = new Chrono.Core ("en");
        var ru_in_en = en_chrono.parse ("17 июля тест");
        assert_nonnull (ru_in_en);
        assert_cmpint (ru_in_en.date.get_month (), CompareOperator.EQ, 7);

        var en_in_ru = chrono.parse ("tomorrow call team");
        assert_nonnull (en_in_ru);
        assert_cmpstr (Util.strip_detected_date_text ("tomorrow call team", en_in_ru.start_index, en_in_ru.end_index), CompareOperator.EQ, "Call team");
    }

    public void register_tests () {
        Test.add_func ("/core/date_recognition/russian_month_and_stripping", test_russian_month_and_stripping);
        Test.add_func ("/core/date_recognition/russian_casual_relative_weekday_and_recurrence", test_russian_casual_relative_weekday_and_recurrence);
    }
}
