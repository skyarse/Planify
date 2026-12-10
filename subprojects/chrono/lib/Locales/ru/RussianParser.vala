/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Russian natural language date, time, and recurrence parser for Chrono.
 */

namespace Chrono {
    public class RUConstants : Object {
        private static Gee.HashMap<string, int>? _month_names = null;
        private static Gee.HashMap<string, int>? _weekdays = null;

        public static int? get_month (string name) {
            if (_month_names == null) {
                _month_names = new Gee.HashMap<string, int> ();
                _month_names["январь"] = 1;
                _month_names["января"] = 1;
                _month_names["январе"] = 1;
                _month_names["янв"] = 1;

                _month_names["февраль"] = 2;
                _month_names["февраля"] = 2;
                _month_names["феврале"] = 2;
                _month_names["фев"] = 2;
                _month_names["февр"] = 2;

                _month_names["март"] = 3;
                _month_names["марта"] = 3;
                _month_names["марте"] = 3;
                _month_names["мар"] = 3;

                _month_names["апрель"] = 4;
                _month_names["апреля"] = 4;
                _month_names["апреле"] = 4;
                _month_names["апр"] = 4;

                _month_names["май"] = 5;
                _month_names["мая"] = 5;
                _month_names["мае"] = 5;

                _month_names["июнь"] = 6;
                _month_names["июня"] = 6;
                _month_names["июне"] = 6;
                _month_names["июн"] = 6;

                _month_names["июль"] = 7;
                _month_names["июля"] = 7;
                _month_names["июле"] = 7;
                _month_names["июл"] = 7;

                _month_names["август"] = 8;
                _month_names["августа"] = 8;
                _month_names["августе"] = 8;
                _month_names["авг"] = 8;

                _month_names["сентябрь"] = 9;
                _month_names["сентября"] = 9;
                _month_names["сентябре"] = 9;
                _month_names["сен"] = 9;
                _month_names["сент"] = 9;

                _month_names["октябрь"] = 10;
                _month_names["октября"] = 10;
                _month_names["октябре"] = 10;
                _month_names["окт"] = 10;

                _month_names["ноябрь"] = 11;
                _month_names["ноября"] = 11;
                _month_names["ноябре"] = 11;
                _month_names["ноя"] = 11;
                _month_names["нояб"] = 11;

                _month_names["декабрь"] = 12;
                _month_names["декабря"] = 12;
                _month_names["декабре"] = 12;
                _month_names["дек"] = 12;
            }

            string key = name.down ();
            if (_month_names.has_key (key)) {
                return _month_names[key];
            }
            return null;
        }

        // Returns ISO weekday: 1 = Monday .. 7 = Sunday
        public static int? get_weekday (string name) {
            if (_weekdays == null) {
                _weekdays = new Gee.HashMap<string, int> ();
                _weekdays["понедельник"] = 1;
                _weekdays["пн"] = 1;
                _weekdays["вторник"] = 2;
                _weekdays["вт"] = 2;
                _weekdays["среда"] = 3;
                _weekdays["среду"] = 3;
                _weekdays["ср"] = 3;
                _weekdays["четверг"] = 4;
                _weekdays["чт"] = 4;
                _weekdays["пятница"] = 5;
                _weekdays["пятницу"] = 5;
                _weekdays["пт"] = 5;
                _weekdays["суббота"] = 6;
                _weekdays["субботу"] = 6;
                _weekdays["сб"] = 6;
                _weekdays["воскресенье"] = 7;
                _weekdays["вс"] = 7;
            }

            string key = name.down ();
            if (_weekdays.has_key (key)) {
                return _weekdays[key];
            }
            return null;
        }
    }

    public class RussianParser : LanguageParser {
        private ISOParser iso_parser;
        private SlashParser slash_parser;
        private TimeParser time_parser;

        private Regex recurrence_regex;
        private Regex month_date_regex;
        private Regex numeric_date_time_regex;
        private Regex casual_date_regex;
        private Regex weekday_regex;
        private Regex relative_regex;
        private Regex ru_time_regex;

        private const string MONTHS_PATTERN =
            "январ[ьяе]|янв|феврал[ьяе]|февр|фев|март[ае]?|мар|апрел[ьяе]|апр|" +
            "ма[йяе]|июн[ьяе]|июн|июл[ьяе]|июл|август[ае]?|авг|" +
            "сентябр[ьяе]|сент|сен|октябр[ьяе]|окт|ноябр[ьяе]|нояб|ноя|декабр[ьяе]|дек";

        private const string WEEKDAYS_PATTERN =
            "понедельник|вторник|среду|среда|четверг|пятницу|пятница|субботу|суббота|воскресенье|пн|вт|ср|чт|пт|сб|вс";

        public RussianParser () {
            iso_parser = new ISOParser ();
            slash_parser = new SlashParser ();
            time_parser = new TimeParser ();

            try {
                var flags = RegexCompileFlags.CASELESS | RegexCompileFlags.OPTIMIZE;

                recurrence_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])(?:" +
                    "(ежедневно|еженедельно|ежемесячно|ежегодно)|" +
                    "(?:кажд(?:ый|ую|ое|ые))\\s+(?:(\\d+)\\s+)?(день|дня|дней|неделю|недели|недель|месяц|месяца|месяцев|год|года|лет)" +
                    ")(?![\\p{L}\\p{N}_])",
                    flags
                );

                month_date_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])(\\d{1,2})\\s+(" + MONTHS_PATTERN + ")" +
                    "(?:\\s+(\\d{4}|\\d{2})(?![\\p{L}\\p{N}_:]))?" +
                    "(?:\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:])))?" +
                    "(?![\\p{L}\\p{N}_:])",
                    flags
                );

                numeric_date_time_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_/\\.])(\\d{1,2})[/\\.](\\d{1,2})(?:[/\\.](\\d{4}|\\d{2}))?" +
                    "\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:]))(?![\\p{L}\\p{N}_:])",
                    flags
                );

                casual_date_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])(сейчас|сегодня|послезавтра|завтра|вчера)" +
                    "(?:\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:])))?(?![\\p{L}\\p{N}_:])",
                    flags
                );

                weekday_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])(?:(?:в|во)\\s+)?(" + WEEKDAYS_PATTERN + ")" +
                    "(?:\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:])))?(?![\\p{L}\\p{N}_:])",
                    flags
                );

                relative_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])через\\s+(?:(\\d+)\\s+)?" +
                    "(минуту|минуты|минут|час|часа|часов|день|дня|дней|неделю|недели|недель|месяц|месяца|месяцев|год|года|лет)(?![\\p{L}\\p{N}_])",
                    flags
                );

                ru_time_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_:])(?:в\\s+)?(\\d{1,2}):(\\d{2})(?![\\p{L}\\p{N}_:])",
                    flags
                );
            } catch (Error e) {
                warning ("Error creating Russian Chrono regexes: %s", e.message);
            }
        }

        public override ParseResult? parse (string text, bool parse_recurrence = false) {
            ParseResult? result = null;

            if (parse_recurrence) {
                result = parse_ru_recurrence (text);
                if (result != null) {
                    return result;
                }
            }

            result = iso_parser.parse (text);
            if (result != null) {
                return result;
            }

            result = parse_month_date (text);
            if (result != null) {
                return result;
            }

            result = parse_numeric_date_time (text);
            if (result != null) {
                return result;
            }

            result = parse_casual_date (text);
            if (result != null) {
                return result;
            }

            result = parse_relative_date (text);
            if (result != null) {
                return result;
            }

            result = parse_weekday (text);
            if (result != null) {
                return result;
            }

            result = slash_parser.parse (text);
            if (result != null) {
                return result;
            }

            result = parse_ru_time (text);
            if (result != null) {
                return result;
            }

            result = time_parser.parse (text);
            if (result != null) {
                return result;
            }

            return null;
        }

        private ParseResult? make_result (MatchInfo match, DateTime? date, RecurrenceRule? rule = null, bool is_time_only = false) {
            if (date == null) {
                return null;
            }

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);
            return make_result_span (start_pos, end_pos, match.fetch (0), date, rule, is_time_only);
        }

        private ParseResult? make_result_span (
            int start_pos,
            int end_pos,
            string matched_text,
            DateTime? date,
            RecurrenceRule? rule = null,
            bool is_time_only = false
        ) {
            if (date == null) {
                return null;
            }

            var result = new ParseResult ();
            result.date = date;
            result.recurrence = rule;
            result.is_time_only = is_time_only;
            result.start_index = start_pos;
            result.end_index = end_pos;
            result.matched_text = matched_text;
            return result;
        }

        private DateTime? build_date_smart_year (int day, int month, string? year_str, int hour, int minute) {
            if (month < 1 || month > 12 || day < 1 || day > 31 || hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                return null;
            }

            var now = new DateTime.now_local ();
            var today_start = new DateTime.local (now.get_year (), now.get_month (), now.get_day_of_month (), 0, 0, 0);
            int year = now.get_year ();
            bool explicit_year = false;

            if (year_str != null && year_str.length > 0) {
                if (year_str.length == 2) {
                    int short_year = int.parse (year_str);
                    if (short_year <= 24) {
                        return null;
                    }
                    year = 2000 + short_year;
                } else if (year_str.length == 4) {
                    year = int.parse (year_str);
                } else {
                    return null;
                }
                explicit_year = true;
            }

            DateTime? date = new DateTime.local (year, month, day, hour, minute, 0);
            if (date == null) {
                return null;
            }

            if (explicit_year) {
                if (date.compare (today_start) < 0) {
                    return null;
                }
            } else if (date.compare (today_start) < 0) {
                date = new DateTime.local (year + 1, month, day, hour, minute, 0);
            }

            return date;
        }

        private ParseResult? parse_month_date (string text) {
            MatchInfo match;
            if (!month_date_regex.match (text, 0, out match)) {
                return null;
            }

            int day = int.parse (match.fetch (1));
            int? month_val = RUConstants.get_month (match.fetch (2));
            if (month_val == null) {
                return null;
            }

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);

            int month_start_pos, month_end_pos;
            match.fetch_pos (2, out month_start_pos, out month_end_pos);

            string? year_str = match.fetch (3);
            int hour = 0;
            int minute = 0;
            bool truncated_to_month = false;

            // A 2-digit number <= 24 right after a month (without "в" or ":") is not a year;
            // keep it untouched in the task title and parse only "<day> <month>".
            if (year_str != null && year_str.length == 2 && int.parse (year_str) <= 24) {
                year_str = null;
                end_pos = month_end_pos;
                truncated_to_month = true;
            }

            if (!truncated_to_month) {
                string? hour_str = match.fetch (4);
                string? min_str = match.fetch (5);
                string? v_hour_str = match.fetch (6);

                if (hour_str != null && hour_str.length > 0 && min_str != null && min_str.length > 0) {
                    hour = int.parse (hour_str);
                    minute = int.parse (min_str);
                    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                        return null;
                    }
                } else if (v_hour_str != null && v_hour_str.length > 0) {
                    int parsed_hour = int.parse (v_hour_str);
                    if (parsed_hour >= 0 && parsed_hour <= 23) {
                        hour = parsed_hour;
                        minute = 0;
                    } else {
                        // e.g. "17 июля в 25 кабинете" -> keep "в 25 кабинете" as task text
                        if (year_str != null && year_str.length > 0) {
                            int y_start, y_end;
                            match.fetch_pos (3, out y_start, out y_end);
                            end_pos = y_end;
                        } else {
                            end_pos = month_end_pos;
                        }
                    }
                }
            }

            var date = build_date_smart_year (day, month_val, year_str, hour, minute);
            string matched = text.substring (start_pos, end_pos - start_pos);
            return make_result_span (start_pos, end_pos, matched, date);
        }

        private ParseResult? parse_numeric_date_time (string text) {
            MatchInfo match;
            if (!numeric_date_time_regex.match (text, 0, out match)) {
                return null;
            }

            int day = int.parse (match.fetch (1));
            int month = int.parse (match.fetch (2));
            string? year_str = match.fetch (3);
            int hour = 0;
            int minute = 0;

            string? hour_str = match.fetch (4);
            string? min_str = match.fetch (5);
            string? v_hour_str = match.fetch (6);
            if (hour_str != null && hour_str.length > 0 && min_str != null && min_str.length > 0) {
                hour = int.parse (hour_str);
                minute = int.parse (min_str);
            } else if (v_hour_str != null && v_hour_str.length > 0) {
                hour = int.parse (v_hour_str);
                minute = 0;
            } else {
                return null;
            }

            var date = build_date_smart_year (day, month, year_str, hour, minute);
            return make_result (match, date);
        }

        private ParseResult? parse_casual_date (string text) {
            MatchInfo match;
            if (!casual_date_regex.match (text, 0, out match)) {
                return null;
            }

            string word = match.fetch (1).down ();
            var now = new DateTime.now_local ();
            DateTime base_date;

            if (word == "сейчас") {
                return make_result (match, now);
            } else if (word == "сегодня") {
                base_date = now;
            } else if (word == "завтра") {
                base_date = now.add_days (1);
            } else if (word == "послезавтра") {
                base_date = now.add_days (2);
            } else if (word == "вчера") {
                base_date = now.add_days (-1);
            } else {
                return null;
            }

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);

            int hour = 0;
            int minute = 0;
            string? hour_str = match.fetch (2);
            string? min_str = match.fetch (3);
            string? v_hour_str = match.fetch (4);
            if (hour_str != null && hour_str.length > 0 && min_str != null && min_str.length > 0) {
                hour = int.parse (hour_str);
                minute = int.parse (min_str);
                if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                    return null;
                }
            } else if (v_hour_str != null && v_hour_str.length > 0) {
                int parsed_hour = int.parse (v_hour_str);
                if (parsed_hour >= 0 && parsed_hour <= 23) {
                    hour = parsed_hour;
                    minute = 0;
                } else {
                    int w_start, w_end;
                    match.fetch_pos (1, out w_start, out w_end);
                    end_pos = w_end;
                }
            }

            var date = new DateTime.local (
                base_date.get_year (),
                base_date.get_month (),
                base_date.get_day_of_month (),
                hour,
                minute,
                0
            );
            string matched = text.substring (start_pos, end_pos - start_pos);
            return make_result_span (start_pos, end_pos, matched, date);
        }

        private ParseResult? parse_weekday (string text) {
            MatchInfo match;
            if (!weekday_regex.match (text, 0, out match)) {
                return null;
            }

            int? target_dow = RUConstants.get_weekday (match.fetch (1));
            if (target_dow == null) {
                return null;
            }

            var now = new DateTime.now_local ();
            int diff = target_dow - now.get_day_of_week ();
            if (diff <= 0) {
                diff += 7;
            }
            var target = now.add_days (diff);

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);

            int hour = 0;
            int minute = 0;
            string? hour_str = match.fetch (2);
            string? min_str = match.fetch (3);
            string? v_hour_str = match.fetch (4);
            if (hour_str != null && hour_str.length > 0 && min_str != null && min_str.length > 0) {
                hour = int.parse (hour_str);
                minute = int.parse (min_str);
                if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                    return null;
                }
            } else if (v_hour_str != null && v_hour_str.length > 0) {
                int parsed_hour = int.parse (v_hour_str);
                if (parsed_hour >= 0 && parsed_hour <= 23) {
                    hour = parsed_hour;
                    minute = 0;
                } else {
                    int w_start, w_end;
                    match.fetch_pos (1, out w_start, out w_end);
                    end_pos = w_end;
                }
            }

            var date = new DateTime.local (
                target.get_year (),
                target.get_month (),
                target.get_day_of_month (),
                hour,
                minute,
                0
            );
            string matched = text.substring (start_pos, end_pos - start_pos);
            return make_result_span (start_pos, end_pos, matched, date);
        }

        private ParseResult? parse_ru_time (string text) {
            MatchInfo match;
            if (!ru_time_regex.match (text, 0, out match)) {
                return null;
            }

            int hour = int.parse (match.fetch (1));
            int minute = int.parse (match.fetch (2));
            if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                return null;
            }

            var now = new DateTime.now_local ();
            var target = new DateTime.local (
                now.get_year (),
                now.get_month (),
                now.get_day_of_month (),
                hour,
                minute,
                0
            );
            if (target == null) {
                return null;
            }
            if (target.compare (now) <= 0) {
                target = target.add_days (1);
            }

            return make_result (match, target, null, true);
        }

        private ParseResult? parse_relative_date (string text) {
            MatchInfo match;
            if (!relative_regex.match (text, 0, out match)) {
                return null;
            }

            int amount = 1;
            string? num_str = match.fetch (1);
            if (num_str != null && num_str.length > 0) {
                amount = int.parse (num_str);
            }
            if (amount <= 0) {
                return null;
            }

            string unit = match.fetch (2).down ();
            var now = new DateTime.now_local ();
            DateTime date;

            if (unit.has_prefix ("мин")) {
                date = now.add_minutes (amount);
            } else if (unit.has_prefix ("час")) {
                date = now.add_hours (amount);
            } else if (unit == "день" || unit == "дня" || unit == "дней") {
                var target = now.add_days (amount);
                date = new DateTime.local (target.get_year (), target.get_month (), target.get_day_of_month (), 0, 0, 0);
            } else if (unit.has_prefix ("недел")) {
                var target = now.add_weeks (amount);
                date = new DateTime.local (target.get_year (), target.get_month (), target.get_day_of_month (), 0, 0, 0);
            } else if (unit.has_prefix ("месяц")) {
                var target = now.add_months (amount);
                date = new DateTime.local (target.get_year (), target.get_month (), target.get_day_of_month (), 0, 0, 0);
            } else if (unit == "год" || unit == "года" || unit == "лет") {
                var target = now.add_years (amount);
                date = new DateTime.local (target.get_year (), target.get_month (), target.get_day_of_month (), 0, 0, 0);
            } else {
                return null;
            }

            return make_result (match, date);
        }

        private ParseResult? parse_ru_recurrence (string text) {
            MatchInfo match;
            if (!recurrence_regex.match (text, 0, out match)) {
                return null;
            }

            var now = new DateTime.now_local ();
            var today = new DateTime.local (now.get_year (), now.get_month (), now.get_day_of_month (), 0, 0, 0);

            string? adverb = match.fetch (1);
            if (adverb != null && adverb.length > 0) {
                string key = adverb.down ();
                RecurrenceType rtype;
                if (key == "ежедневно") {
                    rtype = RecurrenceType.DAILY;
                } else if (key == "еженедельно") {
                    rtype = RecurrenceType.WEEKLY;
                } else if (key == "ежемесячно") {
                    rtype = RecurrenceType.MONTHLY;
                } else {
                    rtype = RecurrenceType.YEARLY;
                }
                return make_result (match, today, new RecurrenceRule (rtype));
            }

            int interval = 1;
            string? num_str = match.fetch (2);
            if (num_str != null && num_str.length > 0) {
                interval = int.parse (num_str);
            }
            if (interval <= 0) {
                return null;
            }

            string unit = match.fetch (3).down ();
            RecurrenceType rtype;
            if (unit == "день" || unit == "дня" || unit == "дней") {
                rtype = RecurrenceType.DAILY;
            } else if (unit.has_prefix ("недел")) {
                rtype = RecurrenceType.WEEKLY;
            } else if (unit.has_prefix ("месяц")) {
                rtype = RecurrenceType.MONTHLY;
            } else {
                rtype = RecurrenceType.YEARLY;
            }

            var rule = new RecurrenceRule (rtype);
            rule.interval = interval;
            return make_result (match, today, rule);
        }
    }
}
