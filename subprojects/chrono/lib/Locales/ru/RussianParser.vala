/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Russian natural language date, time, and recurrence parser for Chrono.
 */

namespace Chrono {
    public class RUConstants : Object {
        private static Gee.HashMap<string, int>? _month_names = null;
        private static Gee.HashMap<string, int>? _weekdays = null;
        private static Gee.HashMap<string, int>? _number_words = null;

        public static int parse_number (string raw) {
            string trimmed = raw.strip ().down ();
            if (trimmed.length == 0) {
                return 0;
            }
            if (trimmed[0].isdigit ()) {
                return int.parse (trimmed);
            }

            if (_number_words == null) {
                _number_words = new Gee.HashMap<string, int> ();
                _number_words["один"] = 1;
                _number_words["одну"] = 1;
                _number_words["одно"] = 1;
                _number_words["два"] = 2;
                _number_words["две"] = 2;
                _number_words["пару"] = 2;
                _number_words["пара"] = 2;
                _number_words["три"] = 3;
                _number_words["четыре"] = 4;
                _number_words["пять"] = 5;
                _number_words["шесть"] = 6;
                _number_words["семь"] = 7;
                _number_words["восемь"] = 8;
                _number_words["девять"] = 9;
                _number_words["десять"] = 10;
                _number_words["одиннадцать"] = 11;
                _number_words["двенадцать"] = 12;
                _number_words["тринадцать"] = 13;
                _number_words["четырнадцать"] = 14;
                _number_words["пятнадцать"] = 15;
                _number_words["шестнадцать"] = 16;
                _number_words["семнадцать"] = 17;
                _number_words["восемнадцать"] = 18;
                _number_words["девятнадцать"] = 19;
                _number_words["двадцать"] = 20;
                _number_words["тридцать"] = 30;
                _number_words["сорок"] = 40;
                _number_words["пятьдесят"] = 50;
                _number_words["шестьдесят"] = 60;
            }

            if (_number_words.has_key (trimmed)) {
                return _number_words[trimmed];
            }

            int total = 0;
            foreach (string part in trimmed.split (" ")) {
                string token = part.strip ();
                if (token.length == 0) {
                    continue;
                }
                if (!_number_words.has_key (token)) {
                    return 0;
                }
                total += _number_words[token];
            }
            return total;
        }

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
                _weekdays["понедельника"] = 1;
                _weekdays["пн"] = 1;
                _weekdays["вторник"] = 2;
                _weekdays["вторника"] = 2;
                _weekdays["вт"] = 2;
                _weekdays["среда"] = 3;
                _weekdays["среду"] = 3;
                _weekdays["среды"] = 3;
                _weekdays["ср"] = 3;
                _weekdays["четверг"] = 4;
                _weekdays["четверга"] = 4;
                _weekdays["чт"] = 4;
                _weekdays["пятница"] = 5;
                _weekdays["пятницу"] = 5;
                _weekdays["пятницы"] = 5;
                _weekdays["пт"] = 5;
                _weekdays["суббота"] = 6;
                _weekdays["субботу"] = 6;
                _weekdays["субботы"] = 6;
                _weekdays["сб"] = 6;
                _weekdays["воскресенье"] = 7;
                _weekdays["воскресенья"] = 7;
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
        private Regex recurrence_day_of_month_regex;
        private Regex recurrence_month_day_regex;
        private Regex recurrence_weekday_regex;
        private Regex month_date_regex;
        private Regex numeric_date_time_regex;
        private Regex casual_date_regex;
        private Regex weekday_regex;
        private Regex relative_regex;
        private Regex ru_time_regex;
        private Regex start_prep_suffix_regex;
        private Regex start_genitive_date_regex;

        private const string MONTHS_PATTERN =
            "январ[ьяе]|янв|феврал[ьяе]|февр|фев|март[ае]?|мар|апрел[ьяе]|апр|" +
            "ма[йяе]|июн[ьяе]|июн|июл[ьяе]|июл|август[ае]?|авг|" +
            "сентябр[ьяе]|сент|сен|октябр[ьяе]|окт|ноябр[ьяе]|нояб|ноя|декабр[ьяе]|дек";

        private const string WEEKDAYS_PATTERN =
            "понедельник|вторник|среду|среда|четверг|пятницу|пятница|субботу|суббота|воскресенье|пн|вт|ср|чт|пт|сб|вс";

        private const string NUMBER_WORDS_PATTERN =
            "одиннадцать|двенадцать|тринадцать|четырнадцать|пятнадцать|шестнадцать|семнадцать|восемнадцать|девятнадцать|" +
            "(?:двадцать|тридцать|сорок|пятьдесят|шестьдесят)(?:\\s+(?:один|одну|одно|два|две|три|четыре|пять|шесть|семь|восемь|девять))?|" +
            "один|одну|одно|два|две|пару|пара|три|четыре|пять|шесть|семь|восемь|девять|десять";

        public RussianParser () {
            iso_parser = new ISOParser ();
            slash_parser = new SlashParser ();
            time_parser = new TimeParser ();

            try {
                var flags = RegexCompileFlags.CASELESS | RegexCompileFlags.OPTIMIZE;

                recurrence_day_of_month_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])(" +
                    "кажд(?:ое|ого)\\s+(\\d{1,2})(?:-?(?:го|е))?\\s+(?:числ[оа]|день\\s+месяца)|" +
                    "(\\d{1,2})(?:-?(?:го|е))?\\s+числа\\s+каждого\\s+месяца|" +
                    "каждый\\s+месяц\\s+(\\d{1,2})(?:-?(?:го|е))?(?:\\s+числ[оа])?" +
                    ")(?:\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:])))?(?![\\p{L}\\p{N}_:])",
                    flags
                );

                recurrence_month_day_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])кажд(?:ое|ого|ый\\s+год)\\s+(\\d{1,2})\\s+(" + MONTHS_PATTERN + ")" +
                    "(?:\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:])))?(?![\\p{L}\\p{N}_:])",
                    flags
                );

                recurrence_weekday_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])кажд(?:ый|ую|ое|ые)\\s+(" + WEEKDAYS_PATTERN + ")" +
                    "(?:\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:])))?(?![\\p{L}\\p{N}_:])",
                    flags
                );

                recurrence_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])(?:" +
                    "(ежедневно|еженедельно|ежемесячно|ежегодно)|" +
                    "(?:кажд(?:ый|ую|ое|ые))\\s+(?:(\\d+|" + NUMBER_WORDS_PATTERN + ")\\s+)?(день|дня|дней|неделю|недели|недель|месяц|месяца|месяцев|год|года|лет)" +
                    ")(?:\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:])))?(?![\\p{L}\\p{N}_:])",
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
                    "(*UCP)(?<![\\p{L}\\p{N}_])через\\s+(?:" +
                    "(полчаса|полгода)|" +
                    "(?:(\\d+|" + NUMBER_WORDS_PATTERN + ")\\s+)?" +
                    "(минуту|минуты|минут|час|часа|часов|день|дня|дней|неделю|недели|недель|месяц|месяца|месяцев|год|года|лет)" +
                    ")(?:\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:])))?(?![\\p{L}\\p{N}_:])",
                    flags
                );

                ru_time_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_:])(?:в\\s+)?(\\d{1,2}):(\\d{2})(?![\\p{L}\\p{N}_:])",
                    flags
                );

                start_prep_suffix_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])(?:с|со)\\s+$",
                    flags
                );

                start_genitive_date_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_])(?:с|со)\\s+" +
                    "(сегодняшнего\\s+дня|завтрашнего\\s+дня|понедельника|вторника|среды|четверга|пятницы|субботы|воскресенья)" +
                    "(?:\\s+(?:(?:в\\s+)?(\\d{1,2}):(\\d{2})|в\\s+(\\d{1,2})(?![\\p{L}\\p{N}_:])))?(?![\\p{L}\\p{N}_:])",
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
                    if (result.is_recurrence_without_date) {
                        var combined = try_combine_recurrence_with_adjacent_date (text, result);
                        if (combined != null) {
                            return combined;
                        }
                    }
                    return result;
                }
            }

            result = parse_ru_date_with_optional_start (text);
            if (result != null) {
                return result;
            }

            result = parse_ru_time (text);
            if (result != null) {
                return result;
            }

            result = time_parser.parse (text);
            if (result != null) {
                result.has_explicit_time = true;
                return result;
            }

            return null;
        }

        private ParseResult? parse_ru_date_with_optional_start (string text) {
            var result = parse_start_genitive_date (text);
            if (result != null) {
                return result;
            }

            result = iso_parser.parse (text);
            if (result == null) {
                result = parse_month_date (text);
            }
            if (result == null) {
                result = parse_numeric_date_time (text);
            }
            if (result == null) {
                result = parse_casual_date (text);
            }
            if (result == null) {
                result = parse_relative_date (text);
            }
            if (result == null) {
                result = parse_weekday (text);
            }
            if (result == null) {
                result = slash_parser.parse (text);
            }

            if (result != null) {
                attach_start_preposition (text, result);
            }
            return result;
        }

        private void attach_start_preposition (string text, ParseResult date_res) {
            if (date_res.start_index <= 0 || start_prep_suffix_regex == null) {
                return;
            }

            string prefix = text.substring (0, date_res.start_index);
            MatchInfo match;
            if (start_prep_suffix_regex.match (prefix, 0, out match)) {
                int prep_start, prep_end;
                match.fetch_pos (0, out prep_start, out prep_end);
                date_res.start_index = prep_start;
                date_res.matched_text = text.substring (prep_start, date_res.end_index - prep_start);
                date_res.is_start_date_update = true;
            }
        }

        private ParseResult? parse_start_genitive_date (string text) {
            if (start_genitive_date_regex == null) {
                return null;
            }

            MatchInfo match;
            if (!start_genitive_date_regex.match (text, 0, out match)) {
                return null;
            }

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);

            int token_start, token_end;
            match.fetch_pos (1, out token_start, out token_end);

            string token = match.fetch (1).down ();
            var now = new DateTime.now_local ();
            DateTime base_date;

            if (token.has_prefix ("сегодняшнего")) {
                base_date = now;
            } else if (token.has_prefix ("завтрашнего")) {
                base_date = now.add_days (1);
            } else {
                int? target_dow = RUConstants.get_weekday (token);
                if (target_dow == null) {
                    return null;
                }
                int diff = target_dow - now.get_day_of_week ();
                if (diff <= 0) {
                    diff += 7;
                }
                base_date = now.add_days (diff);
            }

            int hour, minute;
            bool has_time;
            if (!extract_optional_time (match, 2, 3, 4, token_end, ref end_pos, out hour, out minute, out has_time)) {
                return null;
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
            var res = make_result_span (start_pos, end_pos, matched, date);
            if (res != null) {
                res.is_start_date_update = true;
                res.has_explicit_time = has_time;
            }
            return res;
        }

        private ParseResult? try_combine_recurrence_with_adjacent_date (string text, ParseResult rec_res) {
            // Case A: "<date> <recurrence>" or "с <date> <recurrence>"
            if (rec_res.start_index > 0) {
                string before_text = text.substring (0, rec_res.start_index);
                var date_res = parse_ru_date_with_optional_start (before_text);
                if (date_res != null && date_res.date != null) {
                    string gap = before_text.substring (date_res.end_index).strip ().replace (",", "").strip ();
                    if (gap.length == 0) {
                        bool combined_has_time = rec_res.has_explicit_time || date_res.has_explicit_time;
                        int hour = rec_res.has_explicit_time
                            ? rec_res.date.get_hour ()
                            : (date_res.has_explicit_time ? date_res.date.get_hour () : 0);
                        int minute = rec_res.has_explicit_time
                            ? rec_res.date.get_minute ()
                            : (date_res.has_explicit_time ? date_res.date.get_minute () : 0);

                        var combined_date = new DateTime.local (
                            date_res.date.get_year (),
                            date_res.date.get_month (),
                            date_res.date.get_day_of_month (),
                            hour,
                            minute,
                            0
                        );
                        string matched = text.substring (date_res.start_index, rec_res.end_index - date_res.start_index);
                        var combined = make_result_span (date_res.start_index, rec_res.end_index, matched, combined_date, rec_res.recurrence);
                        if (combined != null) {
                            combined.has_explicit_time = combined_has_time;
                            combined.is_recurrence_without_date = false;
                        }
                        return combined;
                    }
                }
            }

            // Case B: "<recurrence> с/со <date>"
            if (rec_res.end_index < text.length) {
                string after_text = text.substring (rec_res.end_index);
                var date_res = parse_ru_date_with_optional_start (after_text);
                if (date_res != null && date_res.date != null && date_res.is_start_date_update) {
                    string gap = after_text.substring (0, date_res.start_index).strip ().replace (",", "").strip ();
                    if (gap.length == 0) {
                        bool combined_has_time = date_res.has_explicit_time || rec_res.has_explicit_time;
                        int hour = date_res.has_explicit_time
                            ? date_res.date.get_hour ()
                            : (rec_res.has_explicit_time ? rec_res.date.get_hour () : 0);
                        int minute = date_res.has_explicit_time
                            ? date_res.date.get_minute ()
                            : (rec_res.has_explicit_time ? rec_res.date.get_minute () : 0);

                        var combined_date = new DateTime.local (
                            date_res.date.get_year (),
                            date_res.date.get_month (),
                            date_res.date.get_day_of_month (),
                            hour,
                            minute,
                            0
                        );
                        int new_end = rec_res.end_index + date_res.end_index;
                        string matched = text.substring (rec_res.start_index, new_end - rec_res.start_index);
                        var combined = make_result_span (rec_res.start_index, new_end, matched, combined_date, rec_res.recurrence);
                        if (combined != null) {
                            combined.has_explicit_time = combined_has_time;
                            combined.is_recurrence_without_date = false;
                        }
                        return combined;
                    }
                }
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
            bool has_time = false;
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
                    has_time = true;
                } else if (v_hour_str != null && v_hour_str.length > 0) {
                    int parsed_hour = int.parse (v_hour_str);
                    if (parsed_hour >= 0 && parsed_hour <= 23) {
                        hour = parsed_hour;
                        minute = 0;
                        has_time = true;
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
            var res = make_result_span (start_pos, end_pos, matched, date);
            if (res != null) {
                res.has_explicit_time = has_time;
            }
            return res;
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
            var res = make_result (match, date);
            if (res != null) {
                res.has_explicit_time = true;
            }
            return res;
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
                var now_res = make_result (match, now);
                if (now_res != null) {
                    now_res.has_explicit_time = true;
                }
                return now_res;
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
            bool has_time = false;
            string? hour_str = match.fetch (2);
            string? min_str = match.fetch (3);
            string? v_hour_str = match.fetch (4);
            if (hour_str != null && hour_str.length > 0 && min_str != null && min_str.length > 0) {
                hour = int.parse (hour_str);
                minute = int.parse (min_str);
                if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                    return null;
                }
                has_time = true;
            } else if (v_hour_str != null && v_hour_str.length > 0) {
                int parsed_hour = int.parse (v_hour_str);
                if (parsed_hour >= 0 && parsed_hour <= 23) {
                    hour = parsed_hour;
                    minute = 0;
                    has_time = true;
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
            var res = make_result_span (start_pos, end_pos, matched, date);
            if (res != null) {
                res.has_explicit_time = has_time;
            }
            return res;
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
            bool has_time = false;
            string? hour_str = match.fetch (2);
            string? min_str = match.fetch (3);
            string? v_hour_str = match.fetch (4);
            if (hour_str != null && hour_str.length > 0 && min_str != null && min_str.length > 0) {
                hour = int.parse (hour_str);
                minute = int.parse (min_str);
                if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                    return null;
                }
                has_time = true;
            } else if (v_hour_str != null && v_hour_str.length > 0) {
                int parsed_hour = int.parse (v_hour_str);
                if (parsed_hour >= 0 && parsed_hour <= 23) {
                    hour = parsed_hour;
                    minute = 0;
                    has_time = true;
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
            var res = make_result_span (start_pos, end_pos, matched, date);
            if (res != null) {
                res.has_explicit_time = has_time;
            }
            return res;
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

            var res = make_result (match, target, null, true);
            if (res != null) {
                res.has_explicit_time = true;
            }
            return res;
        }

        private ParseResult? parse_relative_date (string text) {
            MatchInfo match;
            if (!relative_regex.match (text, 0, out match)) {
                return null;
            }

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);

            var now = new DateTime.now_local ();
            string? half_unit = match.fetch (1);
            DateTime target;
            bool is_date_unit = false;
            int unit_end_pos = end_pos;

            if (half_unit != null && half_unit.length > 0) {
                int h_start, h_end;
                match.fetch_pos (1, out h_start, out h_end);
                unit_end_pos = h_end;

                if (half_unit.down () == "полчаса") {
                    var date = now.add_minutes (30);
                    string matched = text.substring (start_pos, unit_end_pos - start_pos);
                    var half_res = make_result_span (start_pos, unit_end_pos, matched, date);
                    if (half_res != null) {
                        half_res.has_explicit_time = true;
                    }
                    return half_res;
                } else {
                    target = now.add_months (6);
                    is_date_unit = true;
                }
            } else {
                int amount = 1;
                string? num_str = match.fetch (2);
                if (num_str != null && num_str.length > 0) {
                    amount = RUConstants.parse_number (num_str);
                }
                if (amount <= 0) {
                    return null;
                }

                int u_start, u_end;
                match.fetch_pos (3, out u_start, out u_end);
                unit_end_pos = u_end;

                string unit = match.fetch (3).down ();
                if (unit.has_prefix ("мин")) {
                    var date = now.add_minutes (amount);
                    string matched = text.substring (start_pos, unit_end_pos - start_pos);
                    var min_res = make_result_span (start_pos, unit_end_pos, matched, date);
                    if (min_res != null) {
                        min_res.has_explicit_time = true;
                    }
                    return min_res;
                } else if (unit.has_prefix ("час")) {
                    var date = now.add_hours (amount);
                    string matched = text.substring (start_pos, unit_end_pos - start_pos);
                    var hr_res = make_result_span (start_pos, unit_end_pos, matched, date);
                    if (hr_res != null) {
                        hr_res.has_explicit_time = true;
                    }
                    return hr_res;
                } else if (unit == "день" || unit == "дня" || unit == "дней") {
                    target = now.add_days (amount);
                    is_date_unit = true;
                } else if (unit.has_prefix ("недел")) {
                    target = now.add_weeks (amount);
                    is_date_unit = true;
                } else if (unit.has_prefix ("месяц")) {
                    target = now.add_months (amount);
                    is_date_unit = true;
                } else if (unit == "год" || unit == "года" || unit == "лет") {
                    target = now.add_years (amount);
                    is_date_unit = true;
                } else {
                    return null;
                }
            }

            if (!is_date_unit) {
                return null;
            }

            int hour = 0;
            int minute = 0;
            bool has_time = false;
            string? hour_str = match.fetch (4);
            string? min_str = match.fetch (5);
            string? v_hour_str = match.fetch (6);
            if (hour_str != null && hour_str.length > 0 && min_str != null && min_str.length > 0) {
                hour = int.parse (hour_str);
                minute = int.parse (min_str);
                if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                    return null;
                }
                has_time = true;
            } else if (v_hour_str != null && v_hour_str.length > 0) {
                int parsed_hour = int.parse (v_hour_str);
                if (parsed_hour >= 0 && parsed_hour <= 23) {
                    hour = parsed_hour;
                    minute = 0;
                    has_time = true;
                } else {
                    end_pos = unit_end_pos;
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
            var res = make_result_span (start_pos, end_pos, matched, date);
            if (res != null) {
                res.has_explicit_time = has_time;
            }
            return res;
        }

        private bool extract_optional_time (
            MatchInfo match,
            int hh_group,
            int mm_group,
            int vh_group,
            int fallback_end_pos,
            ref int end_pos,
            out int hour,
            out int minute,
            out bool has_time
        ) {
            hour = 0;
            minute = 0;
            has_time = false;

            string? hour_str = match.fetch (hh_group);
            string? min_str = match.fetch (mm_group);
            string? v_hour_str = match.fetch (vh_group);

            if (hour_str != null && hour_str.length > 0 && min_str != null && min_str.length > 0) {
                hour = int.parse (hour_str);
                minute = int.parse (min_str);
                if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
                    return false;
                }
                has_time = true;
            } else if (v_hour_str != null && v_hour_str.length > 0) {
                int parsed_hour = int.parse (v_hour_str);
                if (parsed_hour >= 0 && parsed_hour <= 23) {
                    hour = parsed_hour;
                    minute = 0;
                    has_time = true;
                } else {
                    end_pos = fallback_end_pos;
                }
            }
            return true;
        }

        private ParseResult? parse_ru_recurrence (string text) {
            var res = parse_ru_recurrence_day_of_month (text);
            if (res != null) {
                return res;
            }

            res = parse_ru_recurrence_month_day (text);
            if (res != null) {
                return res;
            }

            res = parse_ru_recurrence_weekday (text);
            if (res != null) {
                return res;
            }

            MatchInfo match;
            if (!recurrence_regex.match (text, 0, out match)) {
                return null;
            }

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);

            var now = new DateTime.now_local ();
            string? adverb = match.fetch (1);
            int fallback_end = end_pos;
            RecurrenceRule rule;

            if (adverb != null && adverb.length > 0) {
                int a_start, a_end;
                match.fetch_pos (1, out a_start, out a_end);
                fallback_end = a_end;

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
                rule = new RecurrenceRule (rtype);
            } else {
                int u_start, u_end;
                match.fetch_pos (3, out u_start, out u_end);
                fallback_end = u_end;

                int interval = 1;
                string? num_str = match.fetch (2);
                if (num_str != null && num_str.length > 0) {
                    interval = RUConstants.parse_number (num_str);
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

                rule = new RecurrenceRule (rtype);
                rule.interval = interval;
            }

            int hour, minute;
            bool has_time;
            if (!extract_optional_time (match, 4, 5, 6, fallback_end, ref end_pos, out hour, out minute, out has_time)) {
                return null;
            }

            var target = new DateTime.local (now.get_year (), now.get_month (), now.get_day_of_month (), hour, minute, 0);
            if (target == null) {
                return null;
            }
            if (has_time && target.compare (now) <= 0) {
                target = target.add_days (1);
            }

            string matched = text.substring (start_pos, end_pos - start_pos);
            var res = make_result_span (start_pos, end_pos, matched, target, rule);
            if (res != null) {
                res.is_recurrence_without_date = true;
                res.has_explicit_time = has_time;
            }
            return res;
        }

        private ParseResult? parse_ru_recurrence_day_of_month (string text) {
            MatchInfo match;
            if (!recurrence_day_of_month_regex.match (text, 0, out match)) {
                return null;
            }

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);

            int d_start, fallback_end;
            match.fetch_pos (1, out d_start, out fallback_end);

            string? day_str = match.fetch (2);
            if (day_str == null || day_str.length == 0) {
                day_str = match.fetch (3);
            }
            if (day_str == null || day_str.length == 0) {
                day_str = match.fetch (4);
            }
            if (day_str == null || day_str.length == 0) {
                return null;
            }

            int day = int.parse (day_str);
            if (day < 1 || day > 31) {
                return null;
            }

            int hour, minute;
            bool has_time;
            if (!extract_optional_time (match, 5, 6, 7, fallback_end, ref end_pos, out hour, out minute, out has_time)) {
                return null;
            }

            var now = new DateTime.now_local ();
            var today_start = new DateTime.local (now.get_year (), now.get_month (), now.get_day_of_month (), 0, 0, 0);
            int year = now.get_year ();
            int month = now.get_month ();

            DateTime? target = null;
            for (int offset = 0; offset < 12; offset++) {
                int y = year + (month - 1 + offset) / 12;
                int m = (month - 1 + offset) % 12 + 1;
                uint8 max_days = Date.get_days_in_month ((DateMonth) m, (DateYear) y);
                int clamped_day = day <= max_days ? day : (int) max_days;
                var candidate = new DateTime.local (y, m, clamped_day, hour, minute, 0);
                if (candidate == null) {
                    continue;
                }
                if (has_time ? candidate.compare (now) > 0 : candidate.compare (today_start) >= 0) {
                    target = candidate;
                    break;
                }
            }
            if (target == null) {
                return null;
            }

            var rule = new RecurrenceRule (RecurrenceType.MONTHLY);
            rule.interval = 1;
            rule.day_of_month = day;

            string matched = text.substring (start_pos, end_pos - start_pos);
            var res = make_result_span (start_pos, end_pos, matched, target, rule);
            if (res != null) {
                res.has_explicit_time = has_time;
            }
            return res;
        }

        private ParseResult? parse_ru_recurrence_month_day (string text) {
            MatchInfo match;
            if (!recurrence_month_day_regex.match (text, 0, out match)) {
                return null;
            }

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);

            int m_start, m_end;
            match.fetch_pos (2, out m_start, out m_end);

            int day = int.parse (match.fetch (1));
            int? month_val = RUConstants.get_month (match.fetch (2));
            if (month_val == null) {
                return null;
            }

            int hour, minute;
            bool has_time;
            if (!extract_optional_time (match, 3, 4, 5, m_end, ref end_pos, out hour, out minute, out has_time)) {
                return null;
            }

            var target = build_date_smart_year (day, month_val, null, hour, minute);
            if (target == null) {
                return null;
            }

            var rule = new RecurrenceRule (RecurrenceType.YEARLY);
            rule.interval = 1;
            rule.day_of_month = day;
            rule.month_of_year = month_val;

            string matched = text.substring (start_pos, end_pos - start_pos);
            var res = make_result_span (start_pos, end_pos, matched, target, rule);
            if (res != null) {
                res.has_explicit_time = has_time;
            }
            return res;
        }

        private ParseResult? parse_ru_recurrence_weekday (string text) {
            MatchInfo match;
            if (!recurrence_weekday_regex.match (text, 0, out match)) {
                return null;
            }

            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);

            int w_start, w_end;
            match.fetch_pos (1, out w_start, out w_end);

            int? target_dow = RUConstants.get_weekday (match.fetch (1));
            if (target_dow == null) {
                return null;
            }

            int hour, minute;
            bool has_time;
            if (!extract_optional_time (match, 2, 3, 4, w_end, ref end_pos, out hour, out minute, out has_time)) {
                return null;
            }

            var now = new DateTime.now_local ();
            int diff = target_dow - now.get_day_of_week ();
            if (diff < 0) {
                diff += 7;
            }
            var candidate = now.add_days (diff);
            var target = new DateTime.local (
                candidate.get_year (),
                candidate.get_month (),
                candidate.get_day_of_month (),
                hour,
                minute,
                0
            );
            if (target == null) {
                return null;
            }
            if (diff == 0 && has_time && target.compare (now) <= 0) {
                target = target.add_days (7);
            }

            var rule = new RecurrenceRule (RecurrenceType.WEEKLY);
            rule.interval = 1;
            rule.days_of_week = new Gee.ArrayList<int> ();
            rule.days_of_week.add (target_dow == 7 ? 0 : target_dow);

            string matched = text.substring (start_pos, end_pos - start_pos);
            var res = make_result_span (start_pos, end_pos, matched, target, rule);
            if (res != null) {
                res.has_explicit_time = has_time;
            }
            return res;
        }
    }
}
