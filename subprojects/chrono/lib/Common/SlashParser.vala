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
    public class SlashParser : Object {
        private Regex slash_regex;

        //  Date format with slash "/" (or dot ".") between numbers.
        //  For examples:
        //   - 7/10
        //  - 7/12/2020
        //  - 7.12.2020
        
        public SlashParser () {
            try {
                // Matches: d/m, d/m/y, d.m, d.m.y
                slash_regex = new Regex (
                    "(*UCP)(?<![\\p{L}\\p{N}_/\\.])(\\d{1,2})[/\\.](\\d{1,2})(?:[/\\.](\\d{2,4}))?(?![\\p{L}\\p{N}_/\\.])",
                    RegexCompileFlags.CASELESS | RegexCompileFlags.OPTIMIZE
                );
            } catch (Error e) {
                warning ("Error creating slash regex: %s", e.message);
            }
        }
        
        public ParseResult? parse (string text) {
            MatchInfo match;
            if (!slash_regex.match (text, 0, out match)) {
                return null;
            }
            
            int day = int.parse (match.fetch (1));
            int month = int.parse (match.fetch (2));
            if (month < 1 || month > 12 || day < 1 || day > 31) {
                return null;
            }
            
            var now = new DateTime.now_local ();
            var today_start = new DateTime.local (now.get_year (), now.get_month (), now.get_day_of_month (), 0, 0, 0);
            int year = now.get_year ();
            bool explicit_year = false;
            
            string? year_str = match.fetch (3);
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
            
            DateTime? parsed_date = new DateTime.local (year, month, day, 0, 0, 0);
            if (parsed_date == null) {
                return null;
            }

            if (explicit_year) {
                if (parsed_date.compare (today_start) < 0) {
                    return null;
                }
            } else if (parsed_date.compare (today_start) < 0) {
                parsed_date = new DateTime.local (year + 1, month, day, 0, 0, 0);
                if (parsed_date == null) {
                    return null;
                }
            }

            var result = new ParseResult ();
            result.date = parsed_date;
            
            int start_pos, end_pos;
            match.fetch_pos (0, out start_pos, out end_pos);
            result.start_index = start_pos;
            result.end_index = end_pos;
            result.matched_text = match.fetch (0);
            
            return result;
        }
    }
}
