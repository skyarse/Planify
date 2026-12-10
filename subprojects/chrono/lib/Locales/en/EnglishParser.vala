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
 
namespace Chrono {
    public class EnglishParser : LanguageParser {
        private ENRecurrenceParser recurrence_parser;
        private ENDateTimeComboParser combo_parser;
        private ISOParser iso_parser;
        private SlashParser slash_parser;
        private TimeParser time_parser;
        private ENCasualDateParser casual_parser;
        private ENCasualTimeParser casual_time_parser;
        private ENMonthNameParser month_parser;
        private ENRelativeDateFormatParser relative_parser;
        private ENTimeExpressionParser time_expr_parser;
        private Regex start_prep_suffix_regex;
        
        public EnglishParser () {
            recurrence_parser = new ENRecurrenceParser ();
            combo_parser = new ENDateTimeComboParser ();
            iso_parser = new ISOParser ();
            slash_parser = new SlashParser ();
            time_parser = new TimeParser ();
            casual_parser = new ENCasualDateParser ();
            casual_time_parser = new ENCasualTimeParser ();
            month_parser = new ENMonthNameParser ();
            relative_parser = new ENRelativeDateFormatParser ();
            time_expr_parser = new ENTimeExpressionParser ();

            try {
                start_prep_suffix_regex = new Regex (
                    "(?<![A-Za-z0-9_])(?:starting(?:\\s+on)?|from)\\s+$",
                    RegexCompileFlags.CASELESS | RegexCompileFlags.OPTIMIZE
                );
            } catch (Error e) {
                warning ("Error creating English start-preposition regex: %s", e.message);
            }
        }
        
        public override ParseResult? parse (string text, bool parse_recurrence = false) {
            ParseResult? result = null;
            
            if (parse_recurrence) {
                result = recurrence_parser.parse (text, new DateTime.now_local ());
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
            
            result = parse_en_date_with_optional_start (text);
            if (result != null) {
                return result;
            }
            
            result = time_parser.parse (text);
            if (result != null) {
                result.has_explicit_time = true;
                return result;
            }
            
            result = casual_time_parser.parse (text);
            if (result != null) {
                result.has_explicit_time = true;
                return result;
            }
            
            result = time_expr_parser.parse (text);
            if (result != null) {
                return result;
            }
            
            return null;
        }

        private ParseResult? parse_en_date_with_optional_start (string text) {
            ParseResult? result = combo_parser.parse (text);
            if (result != null) {
                result.has_explicit_time = true;
                attach_start_preposition (text, result);
                return result;
            }

            result = iso_parser.parse (text);
            if (result == null) {
                result = slash_parser.parse (text);
            }
            if (result == null) {
                result = casual_parser.parse (text);
            }
            if (result == null) {
                result = month_parser.parse (text);
            }
            if (result == null) {
                result = relative_parser.parse (text);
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

        private ParseResult? try_combine_recurrence_with_adjacent_date (string text, ParseResult rec_res) {
            // Case A: "<date> <recurrence>" or "from/starting <date> <recurrence>"
            if (rec_res.start_index > 0) {
                string before_text = text.substring (0, rec_res.start_index);
                var date_res = parse_en_date_with_optional_start (before_text);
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

                        var combined = new ParseResult ();
                        combined.date = new DateTime.local (
                            date_res.date.get_year (),
                            date_res.date.get_month (),
                            date_res.date.get_day_of_month (),
                            hour,
                            minute,
                            0
                        );
                        combined.recurrence = rec_res.recurrence;
                        combined.start_index = date_res.start_index;
                        combined.end_index = rec_res.end_index;
                        combined.matched_text = text.substring (date_res.start_index, rec_res.end_index - date_res.start_index);
                        combined.has_explicit_time = combined_has_time;
                        combined.is_recurrence_without_date = false;
                        return combined;
                    }
                }
            }

            // Case B: "<recurrence> from/starting [on] <date>"
            if (rec_res.end_index < text.length) {
                string after_text = text.substring (rec_res.end_index);
                var date_res = parse_en_date_with_optional_start (after_text);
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

                        int new_end = rec_res.end_index + date_res.end_index;
                        var combined = new ParseResult ();
                        combined.date = new DateTime.local (
                            date_res.date.get_year (),
                            date_res.date.get_month (),
                            date_res.date.get_day_of_month (),
                            hour,
                            minute,
                            0
                        );
                        combined.recurrence = rec_res.recurrence;
                        combined.start_index = rec_res.start_index;
                        combined.end_index = new_end;
                        combined.matched_text = text.substring (rec_res.start_index, new_end - rec_res.start_index);
                        combined.has_explicit_time = combined_has_time;
                        combined.is_recurrence_without_date = false;
                        return combined;
                    }
                }
            }

            return null;
        }
    }
}
