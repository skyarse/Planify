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

    void test_russian_time_year_disambiguation_and_rollforward () {
        var chrono = new Chrono.Core ("ru");
        var now = new DateTime.now_local ();

        // Date + HH:MM must never treat the hour as a 2-digit year (e.g. "15:00" -> 2015 + ":00")
        string dt_input = "17 июля 15:00 ";
        var dt_res = chrono.parse (dt_input);
        assert_nonnull (dt_res);
        assert_nonnull (dt_res.date);
        assert_false (dt_res.is_time_only);
        assert_cmpint (dt_res.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (dt_res.date.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (dt_res.date.get_hour (), CompareOperator.EQ, 15);
        assert_cmpint (dt_res.date.get_minute (), CompareOperator.EQ, 0);
        assert_true (dt_res.date.get_year () >= now.get_year ());
        assert_cmpstr (dt_res.matched_text, CompareOperator.EQ, "17 июля 15:00");
        assert_cmpstr (Util.strip_detected_date_text (dt_input, dt_res.start_index, dt_res.end_index), CompareOperator.EQ, "");

        // Future 2-digit year (> 24) and combined year + time
        var yr_res = chrono.parse ("17 июля 29 ");
        assert_nonnull (yr_res);
        assert_cmpint (yr_res.date.get_year (), CompareOperator.EQ, 2029);
        assert_cmpint (yr_res.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (yr_res.date.get_day_of_month (), CompareOperator.EQ, 17);

        var yr_time_res = chrono.parse ("17 июля 29 15:00 ");
        assert_nonnull (yr_time_res);
        assert_cmpint (yr_time_res.date.get_year (), CompareOperator.EQ, 2029);
        assert_cmpint (yr_time_res.date.get_hour (), CompareOperator.EQ, 15);
        assert_cmpint (yr_time_res.date.get_minute (), CompareOperator.EQ, 0);

        var yr_v_hour_res = chrono.parse ("17 июля 29 в 12 ");
        assert_nonnull (yr_v_hour_res);
        assert_cmpint (yr_v_hour_res.date.get_year (), CompareOperator.EQ, 2029);
        assert_cmpint (yr_v_hour_res.date.get_hour (), CompareOperator.EQ, 12);
        assert_cmpint (yr_v_hour_res.date.get_minute (), CompareOperator.EQ, 0);

        // Hour via "в HH" after date, casual date, and weekday
        var v_hour_res = chrono.parse ("17 июля в 12 встреча");
        assert_nonnull (v_hour_res);
        assert_cmpint (v_hour_res.date.get_hour (), CompareOperator.EQ, 12);
        assert_cmpint (v_hour_res.date.get_minute (), CompareOperator.EQ, 0);
        assert_cmpstr (Util.strip_detected_date_text ("17 июля в 12 встреча", v_hour_res.start_index, v_hour_res.end_index), CompareOperator.EQ, "Встреча");

        var casual_v_res = chrono.parse ("завтра в 9 звонок");
        assert_nonnull (casual_v_res);
        assert_cmpint (casual_v_res.date.get_hour (), CompareOperator.EQ, 9);
        assert_cmpint (casual_v_res.date.get_minute (), CompareOperator.EQ, 0);

        // Bare numbers <= 24 or 3-digit numbers after a date are NOT treated as years or hours
        string bare1 = "17 июля 2 билета";
        var bare1_res = chrono.parse (bare1);
        assert_nonnull (bare1_res);
        assert_cmpint (bare1_res.date.get_hour (), CompareOperator.EQ, 0);
        assert_cmpstr (bare1_res.matched_text, CompareOperator.EQ, "17 июля");
        assert_cmpstr (Util.strip_detected_date_text (bare1, bare1_res.start_index, bare1_res.end_index), CompareOperator.EQ, "2 билета");

        string bare2 = "17 июля 12 билетов";
        var bare2_res = chrono.parse (bare2);
        assert_nonnull (bare2_res);
        assert_cmpint (bare2_res.date.get_hour (), CompareOperator.EQ, 0);
        assert_cmpstr (bare2_res.matched_text, CompareOperator.EQ, "17 июля");
        assert_cmpstr (Util.strip_detected_date_text (bare2, bare2_res.start_index, bare2_res.end_index), CompareOperator.EQ, "12 билетов");

        string bare3 = "17 июля 300 рублей";
        var bare3_res = chrono.parse (bare3);
        assert_nonnull (bare3_res);
        assert_cmpstr (bare3_res.matched_text, CompareOperator.EQ, "17 июля");
        assert_cmpstr (Util.strip_detected_date_text (bare3, bare3_res.start_index, bare3_res.end_index), CompareOperator.EQ, "300 рублей");

        // Past explicit years are rejected
        assert_null (chrono.parse ("17 июля 2015 "));
        assert_null (chrono.parse ("17 июля 25 "));
        assert_null (chrono.parse ("17.07.2015 "));
        assert_null (chrono.parse ("2015-07-17 "));

        // Passed time-only expression rolls forward to tomorrow
        string passed_time = "%02d:%02d ".printf (now.get_hour (), now.get_minute ());
        var t_res = chrono.parse (passed_time);
        assert_nonnull (t_res);
        assert_true (t_res.is_time_only);
        assert_true (t_res.date.compare (now) > 0);
        var tomorrow = now.add_days (1);
        assert_cmpint (t_res.date.get_day_of_month (), CompareOperator.EQ, tomorrow.get_day_of_month ());

        string passed_v_time = "в %02d:%02d ".printf (now.get_hour (), now.get_minute ());
        var vt_res = chrono.parse (passed_v_time);
        assert_nonnull (vt_res);
        assert_true (vt_res.is_time_only);
        assert_true (vt_res.date.compare (now) > 0);
        assert_cmpstr (Util.strip_detected_date_text (passed_v_time, vt_res.start_index, vt_res.end_index), CompareOperator.EQ, "");
    }

    void test_space_commit_and_due_replacement () {
        var chrono = new Chrono.Core ("ru");

        // Must require trailing whitespace after the matched date/time
        string no_space = "17 июля 15:00";
        var r1 = chrono.parse (no_space);
        assert_nonnull (r1);
        assert_false (Util.is_date_match_committed_by_space (no_space, r1.end_index));

        string with_space = "17 июля 15:00 ";
        var r2 = chrono.parse (with_space);
        assert_nonnull (r2);
        assert_true (Util.is_date_match_committed_by_space (with_space, r2.end_index));

        string time_no_space = "01:00";
        var r3 = chrono.parse (time_no_space);
        assert_nonnull (r3);
        assert_false (Util.is_date_match_committed_by_space (time_no_space, r3.end_index));

        string time_with_space = "01:00 ";
        var r4 = chrono.parse (time_with_space);
        assert_nonnull (r4);
        assert_true (Util.is_date_match_committed_by_space (time_with_space, r4.end_index));

        // Due date resolution: combine time-only with future date, roll past time on today, replace on new date
        var ref_now = new DateTime.local (2026, 12, 10, 15, 42, 0);
        var existing_today = new DateTime.local (2026, 12, 10, 0, 0, 0);
        var existing_future = new DateTime.local (2027, 7, 17, 0, 0, 0);

        var past_time_rolled = new DateTime.local (2026, 12, 11, 1, 0, 0);
        var res_today_past = Util.resolve_detected_due_date (existing_today, past_time_rolled, true, ref_now);
        assert_cmpint (res_today_past.get_day_of_month (), CompareOperator.EQ, 11);
        assert_cmpint (res_today_past.get_hour (), CompareOperator.EQ, 1);

        var future_time_today = new DateTime.local (2026, 12, 10, 18, 0, 0);
        var res_today_future = Util.resolve_detected_due_date (existing_today, future_time_today, true, ref_now);
        assert_cmpint (res_today_future.get_day_of_month (), CompareOperator.EQ, 10);
        assert_cmpint (res_today_future.get_hour (), CompareOperator.EQ, 18);

        var res_attach_future = Util.resolve_detected_due_date (existing_future, past_time_rolled, true, ref_now);
        assert_cmpint (res_attach_future.get_year (), CompareOperator.EQ, 2027);
        assert_cmpint (res_attach_future.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (res_attach_future.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (res_attach_future.get_hour (), CompareOperator.EQ, 1);

        var replacement_date = new DateTime.local (2027, 8, 20, 0, 0, 0);
        var res_replace = Util.resolve_detected_due_date (existing_future, replacement_date, false, ref_now);
        assert_cmpint (res_replace.get_year (), CompareOperator.EQ, 2027);
        assert_cmpint (res_replace.get_month (), CompareOperator.EQ, 8);
        assert_cmpint (res_replace.get_day_of_month (), CompareOperator.EQ, 20);
    }

    void test_russian_relative_words_and_time () {
        var chrono = new Chrono.Core ("ru");
        var now = new DateTime.now_local ();

        // "через неделю в 15"
        string w_input = "через неделю в 15 созвон";
        var w_res = chrono.parse (w_input);
        assert_nonnull (w_res);
        assert_nonnull (w_res.date);
        var exp_week = now.add_weeks (1);
        assert_cmpint (w_res.date.get_year (), CompareOperator.EQ, exp_week.get_year ());
        assert_cmpint (w_res.date.get_month (), CompareOperator.EQ, exp_week.get_month ());
        assert_cmpint (w_res.date.get_day_of_month (), CompareOperator.EQ, exp_week.get_day_of_month ());
        assert_cmpint (w_res.date.get_hour (), CompareOperator.EQ, 15);
        assert_cmpint (w_res.date.get_minute (), CompareOperator.EQ, 0);
        assert_cmpstr (Util.strip_detected_date_text (w_input, w_res.start_index, w_res.end_index), CompareOperator.EQ, "Созвон");

        // Spoken numerals + time: "через четыре месяца в 15"
        string m_input = "через четыре месяца в 15 техосмотр";
        var m_res = chrono.parse (m_input);
        assert_nonnull (m_res);
        var exp_4m = now.add_months (4);
        assert_cmpint (m_res.date.get_year (), CompareOperator.EQ, exp_4m.get_year ());
        assert_cmpint (m_res.date.get_month (), CompareOperator.EQ, exp_4m.get_month ());
        assert_cmpint (m_res.date.get_day_of_month (), CompareOperator.EQ, exp_4m.get_day_of_month ());
        assert_cmpint (m_res.date.get_hour (), CompareOperator.EQ, 15);
        assert_cmpstr (Util.strip_detected_date_text (m_input, m_res.start_index, m_res.end_index), CompareOperator.EQ, "Техосмотр");

        // "через три дня 14:30" and "через пару дней в 9" and "через полгода в 12"
        string d_input = "через три дня 14:30 врач";
        var d_res = chrono.parse (d_input);
        assert_nonnull (d_res);
        var exp_3d = now.add_days (3);
        assert_cmpint (d_res.date.get_day_of_month (), CompareOperator.EQ, exp_3d.get_day_of_month ());
        assert_cmpint (d_res.date.get_hour (), CompareOperator.EQ, 14);
        assert_cmpint (d_res.date.get_minute (), CompareOperator.EQ, 30);
        assert_cmpstr (Util.strip_detected_date_text (d_input, d_res.start_index, d_res.end_index), CompareOperator.EQ, "Врач");

        var pair_res = chrono.parse ("через пару дней в 9 оплата");
        assert_nonnull (pair_res);
        assert_cmpint (pair_res.date.get_day_of_month (), CompareOperator.EQ, now.add_days (2).get_day_of_month ());
        assert_cmpint (pair_res.date.get_hour (), CompareOperator.EQ, 9);

        var half_yr_res = chrono.parse ("через полгода в 12 проверка");
        assert_nonnull (half_yr_res);
        assert_cmpint (half_yr_res.date.get_month (), CompareOperator.EQ, now.add_months (6).get_month ());
        assert_cmpint (half_yr_res.date.get_hour (), CompareOperator.EQ, 12);

        // Compound number word: "через двадцать пять минут"
        var cmp_res = chrono.parse ("через двадцать пять минут чай");
        assert_nonnull (cmp_res);
        assert_true (cmp_res.date.compare (now.add_minutes (20)) > 0);
        assert_cmpstr (Util.strip_detected_date_text ("через двадцать пять минут чай", cmp_res.start_index, cmp_res.end_index), CompareOperator.EQ, "Чай");

        // Spoken numeral in recurrence: "каждые три недели"
        var rec_words = chrono.parse ("каждые три недели уборка", true);
        assert_nonnull (rec_words);
        assert_nonnull (rec_words.recurrence);
        assert_true (rec_words.recurrence.recurrence_type == Chrono.RecurrenceType.WEEKLY);
        assert_cmpint (rec_words.recurrence.interval, CompareOperator.EQ, 3);

        // Invalid hour > 23 after relative date stays in task text
        string invalid_h = "через два дня в 25 кабинете";
        var inv_res = chrono.parse (invalid_h);
        assert_nonnull (inv_res);
        assert_cmpint (inv_res.date.get_hour (), CompareOperator.EQ, 0);
        assert_cmpstr (Util.strip_detected_date_text (invalid_h, inv_res.start_index, inv_res.end_index), CompareOperator.EQ, "В 25 кабинете");
    }

    void test_russian_recurrence_variants_and_duedate () {
        var chrono = new Chrono.Core ("ru");

        // "каждое 23 число" + time + stripping
        string dom1 = "каждое 23 число в 15 оплатить интернет";
        var r1 = chrono.parse (dom1, true);
        assert_nonnull (r1);
        assert_nonnull (r1.date);
        assert_nonnull (r1.recurrence);
        assert_true (r1.recurrence.recurrence_type == Chrono.RecurrenceType.MONTHLY);
        assert_cmpint (r1.recurrence.interval, CompareOperator.EQ, 1);
        assert_cmpint (r1.recurrence.day_of_month, CompareOperator.EQ, 23);
        assert_cmpint (r1.date.get_day_of_month (), CompareOperator.EQ, 23);
        assert_cmpint (r1.date.get_hour (), CompareOperator.EQ, 15);
        assert_cmpstr (Util.strip_detected_date_text (dom1, r1.start_index, r1.end_index), CompareOperator.EQ, "Оплатить интернет");

        var due1 = new Objects.DueDate ();
        due1.date = Utils.Datetime.get_todoist_datetime_format (r1.date);
        Util.apply_chrono_recurrence (due1, r1.recurrence);
        assert_true (due1.is_recurring);
        assert_true (due1.recurrency_type == RecurrencyType.EVERY_MONTH);
        assert_cmpint (due1.recurrency_interval, CompareOperator.EQ, 1);

        // Alternative monthly phrasings
        var r2 = chrono.parse ("23 числа каждого месяца 10:30 квартплата", true);
        assert_nonnull (r2);
        assert_nonnull (r2.recurrence);
        assert_true (r2.recurrence.recurrence_type == Chrono.RecurrenceType.MONTHLY);
        assert_cmpint (r2.date.get_day_of_month (), CompareOperator.EQ, 23);
        assert_cmpint (r2.date.get_hour (), CompareOperator.EQ, 10);
        assert_cmpint (r2.date.get_minute (), CompareOperator.EQ, 30);

        var r3 = chrono.parse ("каждый месяц 23 числа передача показаний", true);
        assert_nonnull (r3);
        assert_nonnull (r3.recurrence);
        assert_true (r3.recurrence.recurrence_type == Chrono.RecurrenceType.MONTHLY);
        assert_cmpint (r3.date.get_day_of_month (), CompareOperator.EQ, 23);

        // Weekly by weekday: "каждую пятницу в 18"
        var rw = chrono.parse ("каждую пятницу в 18 отчёт", true);
        assert_nonnull (rw);
        assert_nonnull (rw.recurrence);
        assert_true (rw.recurrence.recurrence_type == Chrono.RecurrenceType.WEEKLY);
        assert_cmpint (rw.date.get_day_of_week (), CompareOperator.EQ, 5);
        assert_cmpint (rw.date.get_hour (), CompareOperator.EQ, 18);
        var due_w = new Objects.DueDate ();
        Util.apply_chrono_recurrence (due_w, rw.recurrence);
        assert_cmpstr (due_w.recurrency_weeks, CompareOperator.EQ, "5");

        // Sunday maps to ISO weekday 7 in DueDate.recurrency_weeks
        var rsun = chrono.parse ("каждое воскресенье планирование", true);
        assert_nonnull (rsun);
        assert_nonnull (rsun.recurrence);
        var due_sun = new Objects.DueDate ();
        Util.apply_chrono_recurrence (due_sun, rsun.recurrence);
        assert_cmpstr (due_sun.recurrency_weeks, CompareOperator.EQ, "7");

        // Yearly specific date: "каждое 17 июля в 12"
        var ry = chrono.parse ("каждое 17 июля в 12 поздравить", true);
        assert_nonnull (ry);
        assert_nonnull (ry.recurrence);
        assert_true (ry.recurrence.recurrence_type == Chrono.RecurrenceType.YEARLY);
        assert_cmpint (ry.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (ry.date.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (ry.date.get_hour (), CompareOperator.EQ, 12);

        // Adverb / interval with time: "ежедневно в 9", "каждые три дня 14:00"
        var rd = chrono.parse ("ежедневно в 9 зарядка", true);
        assert_nonnull (rd);
        assert_nonnull (rd.recurrence);
        assert_true (rd.recurrence.recurrence_type == Chrono.RecurrenceType.DAILY);
        assert_cmpint (rd.date.get_hour (), CompareOperator.EQ, 9);

        var r3d = chrono.parse ("каждые три дня 14:00 полив", true);
        assert_nonnull (r3d);
        assert_nonnull (r3d.recurrence);
        assert_true (r3d.recurrence.recurrence_type == Chrono.RecurrenceType.DAILY);
        assert_cmpint (r3d.recurrence.interval, CompareOperator.EQ, 3);
        assert_cmpint (r3d.date.get_hour (), CompareOperator.EQ, 14);
    }

    void test_english_recurrence_and_bilingual_plurals () {
        var en = new Chrono.Core ("en");

        // "every 23rd" advances to actual 23rd day at 00:00
        var r23 = en.parse ("every 23rd pay internet", true);
        assert_nonnull (r23);
        assert_nonnull (r23.date);
        assert_nonnull (r23.recurrence);
        assert_true (r23.recurrence.recurrence_type == Chrono.RecurrenceType.MONTHLY);
        assert_cmpint (r23.recurrence.day_of_month, CompareOperator.EQ, 23);
        assert_cmpint (r23.date.get_day_of_month (), CompareOperator.EQ, 23);
        assert_cmpint (r23.date.get_hour (), CompareOperator.EQ, 0);

        // "every last day" sets last_day=true and actual end-of-month day
        var rlast = en.parse ("every last day rent", true);
        assert_nonnull (rlast);
        assert_nonnull (rlast.recurrence);
        assert_true (rlast.recurrence.recurrence_type == Chrono.RecurrenceType.MONTHLY);
        assert_true (rlast.recurrence.last_day);
        assert_cmpint (rlast.date.get_day_of_month (), CompareOperator.GE, 28);
        assert_cmpint (rlast.date.get_hour (), CompareOperator.EQ, 0);

        // "every July 17" sets July 17 instead of today
        var rjuly = en.parse ("every July 17 birthday", true);
        assert_nonnull (rjuly);
        assert_nonnull (rjuly.recurrence);
        assert_true (rjuly.recurrence.recurrence_type == Chrono.RecurrenceType.YEARLY);
        assert_cmpint (rjuly.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (rjuly.date.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (rjuly.date.get_hour (), CompareOperator.EQ, 0);

        // "every Friday" and "every weekend" map ISO weekdays properly
        var rfri = en.parse ("every Friday standup", true);
        assert_nonnull (rfri);
        assert_nonnull (rfri.recurrence);
        assert_true (rfri.recurrence.recurrence_type == Chrono.RecurrenceType.WEEKLY);
        assert_cmpint (rfri.date.get_day_of_week (), CompareOperator.EQ, 5);
        var due_fri = new Objects.DueDate ();
        Util.apply_chrono_recurrence (due_fri, rfri.recurrence);
        assert_cmpstr (due_fri.recurrency_weeks, CompareOperator.EQ, "5");

        var rwknd = en.parse ("every weekend rest", true);
        assert_nonnull (rwknd);
        assert_nonnull (rwknd.recurrence);
        var due_wknd = new Objects.DueDate ();
        Util.apply_chrono_recurrence (due_wknd, rwknd.recurrence);
        assert_cmpstr (due_wknd.recurrency_weeks, CompareOperator.EQ, "6,7");

        // "every week" is date-only (00:00)
        var rwk = en.parse ("every week review", true);
        assert_nonnull (rwk);
        assert_nonnull (rwk.recurrence);
        assert_cmpint (rwk.date.get_hour (), CompareOperator.EQ, 0);
        assert_cmpint (rwk.date.get_minute (), CompareOperator.EQ, 0);

        // English plural formatting
        string? orig_locale_dir = Environment.get_variable ("PLANIFY_LOCALE_DIR");
        Environment.unset_variable ("PLANIFY_LOCALE_DIR");

        Util.apply_language_setting ("en", "io.github.skyarse.Planlet", "/nonexistent");
        assert_cmpstr (RecurrencyType.EVERY_WEEK.to_friendly_string (1), CompareOperator.EQ, "Every week");
        assert_cmpstr (RecurrencyType.EVERY_WEEK.to_friendly_string (2), CompareOperator.EQ, "Every 2 weeks");
        assert_cmpstr (RecurrencyType.EVERY_WEEK.to_friendly_string (21), CompareOperator.EQ, "Every 21 weeks");
        assert_cmpstr (RecurrencyType.EVERY_MONTH.to_friendly_string (1), CompareOperator.EQ, "Every month");
        assert_cmpstr (
            Utils.Datetime.get_recurrency_weeks (RecurrencyType.EVERY_WEEK, 1, "6,7", ""),
            CompareOperator.EQ,
            "Every week (Sa,Su)"
        );
        assert_cmpstr (
            Utils.Datetime.get_recurrency_weeks (RecurrencyType.EVERY_MONTH, 1, "", "", true),
            CompareOperator.EQ,
            "Every last day of month"
        );
        assert_cmpstr (
            Utils.Datetime.get_recurrency_weeks (RecurrencyType.EVERY_MONTH, 2, "", "", true),
            CompareOperator.EQ,
            "Every 2 months (last day)"
        );

        // Russian 3-form plurals must survive global textdomain clobbering (e.g. libgxml -> GXml-0.20)
        string? ru_po = null;
        string? src_root = Environment.get_variable ("MESON_SOURCE_ROOT");
        string[] candidates = {
            src_root != null ? Path.build_filename (src_root, "po", "ru.po") : "",
            "po/ru.po",
            "../po/ru.po",
            "../../po/ru.po"
        };
        foreach (string c in candidates) {
            if (c != "" && FileUtils.test (c, FileTest.IS_REGULAR)) {
                ru_po = c;
                break;
            }
        }

        string? msgfmt_bin = Environment.find_program_in_path ("msgfmt");
        if (ru_po != null && msgfmt_bin != null) {
            try {
                string tmp_dir = DirUtils.make_tmp ("planlet-i18n-test-XXXXXX");
                string mo_dir = Path.build_filename (tmp_dir, "ru", "LC_MESSAGES");
                DirUtils.create_with_parents (mo_dir, 0755);
                string mo_file = Path.build_filename (mo_dir, "io.github.skyarse.Planlet.mo");

                int exit_status = 0;
                Process.spawn_sync (
                    null,
                    { msgfmt_bin, "-c", "-o", mo_file, ru_po },
                    null,
                    SpawnFlags.SEARCH_PATH,
                    null,
                    null,
                    null,
                    out exit_status
                );
                assert_cmpint (exit_status, CompareOperator.EQ, 0);

                Util.apply_language_setting ("ru", "io.github.skyarse.Planlet", tmp_dir);

                // Simulate libgxml hijacking the process-wide textdomain during CalDAV XML parsing
                Intl.textdomain ("GXml-0.20");

                assert_cmpstr (RecurrencyType.EVERY_WEEK.to_friendly_string (1), CompareOperator.EQ, "Каждую неделю");
                assert_cmpstr (RecurrencyType.EVERY_WEEK.to_friendly_string (2), CompareOperator.EQ, "Каждые 2 недели");
                assert_cmpstr (RecurrencyType.EVERY_WEEK.to_friendly_string (5), CompareOperator.EQ, "Каждые 5 недель");
                assert_cmpstr (RecurrencyType.EVERY_WEEK.to_friendly_string (21), CompareOperator.EQ, "Каждую 21 неделю");
                assert_cmpstr (RecurrencyType.EVERY_MONTH.to_friendly_string (1), CompareOperator.EQ, "Каждый месяц");
                assert_cmpstr (RecurrencyType.EVERY_MONTH.to_friendly_string (3), CompareOperator.EQ, "Каждые 3 месяца");
                assert_cmpstr (RecurrencyType.EVERY_MONTH.to_friendly_string (5), CompareOperator.EQ, "Каждые 5 месяцев");
                assert_cmpstr (
                    Utils.Datetime.get_recurrency_weeks (RecurrencyType.EVERY_WEEK, 1, "6,7", ""),
                    CompareOperator.EQ,
                    "Каждую неделю (Сб,Вс)"
                );
                assert_cmpstr (
                    Utils.Datetime.get_recurrency_weeks (RecurrencyType.EVERY_MONTH, 2, "", "", true),
                    CompareOperator.EQ,
                    "Каждые 2 месяца (последний день)"
                );

                var today = Utils.Datetime.get_today_format_date ();
                assert_cmpstr (Utils.Datetime.get_relative_time_from_date (today.add_days (3)), CompareOperator.EQ, "через 3 дня");
                assert_cmpstr (Utils.Datetime.get_relative_time_from_date (today.add_days (5)), CompareOperator.EQ, "через 5 дней");

                FileUtils.unlink (mo_file);
                DirUtils.remove (mo_dir);
                DirUtils.remove (Path.build_filename (tmp_dir, "ru"));
                DirUtils.remove (tmp_dir);
            } catch (Error e) {
                assert_not_reached ();
            }
        }

        // Restore neutral English state for any subsequent tests
        Util.apply_language_setting ("en", "io.github.skyarse.Planlet", "/nonexistent");
        if (orig_locale_dir != null) {
            Environment.set_variable ("PLANIFY_LOCALE_DIR", orig_locale_dir, true);
        }
    }

    void test_step_by_step_and_start_date_recurrence () {
        var ru = new Chrono.Core ("ru");
        var en = new Chrono.Core ("en");

        // 1. RU step-by-step: date+time -> recurrence preserves date & time; new recurrence time overrides time
        var r_date = ru.parse ("17 июля в 15 оплата", true);
        assert_nonnull (r_date);
        assert_true (r_date.has_explicit_time);
        var due1 = Util.merge_detected_duedate (null, r_date);
        assert_false (due1.is_recurring);
        assert_cmpint (due1.datetime.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (due1.datetime.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (due1.datetime.get_hour (), CompareOperator.EQ, 15);

        var r_rec = ru.parse ("каждые две недели оплата", true);
        assert_nonnull (r_rec);
        assert_true (r_rec.is_recurrence_without_date);
        assert_false (r_rec.has_explicit_time);
        var due2 = Util.merge_detected_duedate (due1, r_rec);
        assert_true (due2.is_recurring);
        assert_true (due2.recurrency_type == RecurrencyType.EVERY_WEEK);
        assert_cmpint (due2.recurrency_interval, CompareOperator.EQ, 2);
        assert_cmpint (due2.datetime.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (due2.datetime.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (due2.datetime.get_hour (), CompareOperator.EQ, 15);

        var r_rec_time = ru.parse ("каждые четыре месяца в 10 оплата", true);
        assert_nonnull (r_rec_time);
        assert_true (r_rec_time.is_recurrence_without_date);
        assert_true (r_rec_time.has_explicit_time);
        var due3 = Util.merge_detected_duedate (due2, r_rec_time);
        assert_true (due3.is_recurring);
        assert_true (due3.recurrency_type == RecurrencyType.EVERY_MONTH);
        assert_cmpint (due3.recurrency_interval, CompareOperator.EQ, 4);
        assert_cmpint (due3.datetime.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (due3.datetime.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (due3.datetime.get_hour (), CompareOperator.EQ, 10);

        // 2. RU Option 2: "с <date>" moves start date keeping recurrence; plain "<date>" clears recurrence
        var due_base = Util.merge_detected_duedate (null, ru.parse ("каждые две недели задача", true));
        assert_true (due_base.is_recurring);

        var r_from_jul17 = ru.parse ("с 17 июля задача", true);
        assert_nonnull (r_from_jul17);
        assert_true (r_from_jul17.is_start_date_update);
        assert_cmpstr (Util.strip_detected_date_text ("с 17 июля задача", r_from_jul17.start_index, r_from_jul17.end_index), CompareOperator.EQ, "Задача");
        var due_moved = Util.merge_detected_duedate (due_base, r_from_jul17);
        assert_true (due_moved.is_recurring);
        assert_true (due_moved.recurrency_type == RecurrencyType.EVERY_WEEK);
        assert_cmpint (due_moved.recurrency_interval, CompareOperator.EQ, 2);
        assert_cmpint (due_moved.datetime.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (due_moved.datetime.get_day_of_month (), CompareOperator.EQ, 17);

        var r_from_mon = ru.parse ("с понедельника задача", true);
        assert_nonnull (r_from_mon);
        assert_true (r_from_mon.is_start_date_update);
        var due_mon = Util.merge_detected_duedate (due_moved, r_from_mon);
        assert_true (due_mon.is_recurring);
        assert_cmpint (due_mon.datetime.get_day_of_week (), CompareOperator.EQ, 1);

        var r_plain = ru.parse ("20 июля задача", true);
        assert_nonnull (r_plain);
        assert_false (r_plain.is_start_date_update);
        var due_oneoff = Util.merge_detected_duedate (due_moved, r_plain);
        assert_false (due_oneoff.is_recurring);
        assert_cmpint (due_oneoff.datetime.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (due_oneoff.datetime.get_day_of_month (), CompareOperator.EQ, 20);

        // 3. Stale recurrency_weeks cleanup on rule change or moving start weekday
        var due_fri = Util.merge_detected_duedate (null, ru.parse ("каждую пятницу отчёт", true));
        assert_cmpstr (due_fri.recurrency_weeks, CompareOperator.EQ, "5");
        var due_monthly = Util.merge_detected_duedate (due_fri, ru.parse ("каждый месяц отчёт", true));
        assert_true (due_monthly.recurrency_type == RecurrencyType.EVERY_MONTH);
        assert_cmpstr (due_monthly.recurrency_weeks, CompareOperator.EQ, "");
        var due_fri_to_mon = Util.merge_detected_duedate (due_fri, r_from_mon);
        assert_true (due_fri_to_mon.is_recurring);
        assert_cmpint (due_fri_to_mon.datetime.get_day_of_week (), CompareOperator.EQ, 1);
        assert_cmpstr (due_fri_to_mon.recurrency_weeks, CompareOperator.EQ, "");

        // 4. Preposition "с" inside normal title text must NOT be stripped
        string mom_text = "поговорить с мамой завтра";
        var r_mom = ru.parse (mom_text, true);
        assert_nonnull (r_mom);
        assert_false (r_mom.is_start_date_update);
        assert_cmpstr (Util.strip_detected_date_text (mom_text, r_mom.start_index, r_mom.end_index), CompareOperator.EQ, "Поговорить с мамой");

        // 5. Rule with built-in date anchor overrides existing date
        var due_23 = Util.merge_detected_duedate (due1, ru.parse ("каждое 23 число оплата", true));
        assert_true (due_23.is_recurring);
        assert_true (due_23.recurrency_type == RecurrencyType.EVERY_MONTH);
        assert_cmpint (due_23.datetime.get_day_of_month (), CompareOperator.EQ, 23);

        // 6. RU single-phrase fast input (all orders)
        string p1 = "17 июля каждые две недели оплата";
        var rp1 = ru.parse (p1, true);
        assert_nonnull (rp1);
        assert_nonnull (rp1.recurrence);
        assert_false (rp1.is_recurrence_without_date);
        assert_cmpint (rp1.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (rp1.date.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (rp1.recurrence.interval, CompareOperator.EQ, 2);
        assert_cmpstr (Util.strip_detected_date_text (p1, rp1.start_index, rp1.end_index), CompareOperator.EQ, "Оплата");

        string p2 = "каждые две недели с 17 июля оплата";
        var rp2 = ru.parse (p2, true);
        assert_nonnull (rp2);
        assert_nonnull (rp2.recurrence);
        assert_cmpint (rp2.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (rp2.date.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (rp2.recurrence.interval, CompareOperator.EQ, 2);
        assert_cmpstr (Util.strip_detected_date_text (p2, rp2.start_index, rp2.end_index), CompareOperator.EQ, "Оплата");

        string p3 = "с завтрашнего дня ежедневно в 9 зарядка";
        var rp3 = ru.parse (p3, true);
        assert_nonnull (rp3);
        assert_nonnull (rp3.recurrence);
        assert_true (rp3.recurrence.recurrence_type == Chrono.RecurrenceType.DAILY);
        assert_cmpint (rp3.date.get_day_of_month (), CompareOperator.EQ, new DateTime.now_local ().add_days (1).get_day_of_month ());
        assert_cmpint (rp3.date.get_hour (), CompareOperator.EQ, 9);
        assert_cmpstr (Util.strip_detected_date_text (p3, rp3.start_index, rp3.end_index), CompareOperator.EQ, "Зарядка");

        string p4 = "еженедельно со вторника 10:30 планёрка";
        var rp4 = ru.parse (p4, true);
        assert_nonnull (rp4);
        assert_nonnull (rp4.recurrence);
        assert_true (rp4.recurrence.recurrence_type == Chrono.RecurrenceType.WEEKLY);
        assert_cmpint (rp4.date.get_day_of_week (), CompareOperator.EQ, 2);
        assert_cmpint (rp4.date.get_hour (), CompareOperator.EQ, 10);
        assert_cmpint (rp4.date.get_minute (), CompareOperator.EQ, 30);
        assert_cmpstr (Util.strip_detected_date_text (p4, rp4.start_index, rp4.end_index), CompareOperator.EQ, "Планёрка");

        // 7. EN parity: step-by-step, Option 2, single-phrase, and "from" in title
        var en_d1 = Util.merge_detected_duedate (null, en.parse ("July 17 pay rent", true));
        var en_d2 = Util.merge_detected_duedate (en_d1, en.parse ("every 2 weeks pay rent", true));
        assert_true (en_d2.is_recurring);
        assert_true (en_d2.recurrency_type == RecurrencyType.EVERY_WEEK);
        assert_cmpint (en_d2.recurrency_interval, CompareOperator.EQ, 2);
        assert_cmpint (en_d2.datetime.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (en_d2.datetime.get_day_of_month (), CompareOperator.EQ, 17);

        var en_from = en.parse ("starting July 20 pay rent", true);
        assert_nonnull (en_from);
        assert_true (en_from.is_start_date_update);
        var en_moved = Util.merge_detected_duedate (en_d2, en_from);
        assert_true (en_moved.is_recurring);
        assert_cmpint (en_moved.datetime.get_day_of_month (), CompareOperator.EQ, 20);

        var en_plain = Util.merge_detected_duedate (en_moved, en.parse ("July 25 pay rent", true));
        assert_false (en_plain.is_recurring);
        assert_cmpint (en_plain.datetime.get_day_of_month (), CompareOperator.EQ, 25);

        string en_p1 = "every 2 weeks starting July 17 pay rent";
        var en_rp1 = en.parse (en_p1, true);
        assert_nonnull (en_rp1);
        assert_nonnull (en_rp1.recurrence);
        assert_cmpint (en_rp1.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (en_rp1.date.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpint (en_rp1.recurrence.interval, CompareOperator.EQ, 2);
        assert_cmpstr (Util.strip_detected_date_text (en_p1, en_rp1.start_index, en_rp1.end_index), CompareOperator.EQ, "Pay rent");

        string en_p2 = "July 17 every 2 weeks pay rent";
        var en_rp2 = en.parse (en_p2, true);
        assert_nonnull (en_rp2);
        assert_nonnull (en_rp2.recurrence);
        assert_cmpint (en_rp2.date.get_month (), CompareOperator.EQ, 7);
        assert_cmpint (en_rp2.date.get_day_of_month (), CompareOperator.EQ, 17);
        assert_cmpstr (Util.strip_detected_date_text (en_p2, en_rp2.start_index, en_rp2.end_index), CompareOperator.EQ, "Pay rent");

        string en_mom = "call from mom tomorrow";
        var r_en_mom = en.parse (en_mom, true);
        assert_nonnull (r_en_mom);
        assert_false (r_en_mom.is_start_date_update);
        assert_cmpstr (Util.strip_detected_date_text (en_mom, r_en_mom.start_index, r_en_mom.end_index), CompareOperator.EQ, "Call from mom");
    }

    public void register_tests () {
        Test.add_func ("/core/date_recognition/russian_month_and_stripping", test_russian_month_and_stripping);
        Test.add_func ("/core/date_recognition/russian_casual_relative_weekday_and_recurrence", test_russian_casual_relative_weekday_and_recurrence);
        Test.add_func ("/core/date_recognition/russian_time_year_disambiguation_and_rollforward", test_russian_time_year_disambiguation_and_rollforward);
        Test.add_func ("/core/date_recognition/space_commit_and_due_replacement", test_space_commit_and_due_replacement);
        Test.add_func ("/core/date_recognition/russian_relative_words_and_time", test_russian_relative_words_and_time);
        Test.add_func ("/core/date_recognition/russian_recurrence_variants_and_duedate", test_russian_recurrence_variants_and_duedate);
        Test.add_func ("/core/date_recognition/english_recurrence_and_bilingual_plurals", test_english_recurrence_and_bilingual_plurals);
        Test.add_func ("/core/date_recognition/step_by_step_and_start_date_recurrence", test_step_by_step_and_start_date_recurrence);
    }
}
