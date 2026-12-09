/*
 * Copyright © 2026 Alain M. (https://github.com/alainm23/planify)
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
 */

/**
 * Core Test Runner
 *
 * Main test runner for the core library. Each component has its own test file in the
 * test/core/ directory.
 */

void test_language_resolution () {
    assert_cmpstr (Util.resolve_app_language ("ru", "en_US:en", "C", "C", "en_US.UTF-8"), CompareOperator.EQ, "ru");
    assert_cmpstr (Util.resolve_app_language ("en", "ru_RU:ru", "ru_RU.UTF-8", "ru_RU.UTF-8", "ru_RU.UTF-8"), CompareOperator.EQ, "en");
    // KDE Plasma commonly sets LANGUAGE=en_US:ru; primary must stay English rather than falling through to ru.
    assert_cmpstr (Util.resolve_app_language ("", "en_US:ru", null, null, "en_US.UTF-8"), CompareOperator.EQ, "en");
    assert_cmpstr (Util.resolve_app_language ("", "ru_RU:en_US", null, null, "en_US.UTF-8"), CompareOperator.EQ, "ru");
    assert_cmpstr (Util.resolve_app_language ("", null, "ru_RU.UTF-8", null, "en_US.UTF-8"), CompareOperator.EQ, "ru");
    assert_cmpstr (Util.resolve_app_language ("", null, null, "ru_RU.UTF-8", "C"), CompareOperator.EQ, "ru");
    assert_cmpstr (Util.resolve_app_language ("", null, null, null, "de_DE.UTF-8"), CompareOperator.EQ, "en");
}

void test_caldav_emoji_description () {
    string emoji, rest;

    // Bare emoji
    assert_true (Objects.Project.extract_leading_emoji ("🎬", out emoji, out rest));
    assert_cmpstr (emoji, CompareOperator.EQ, "🎬");
    assert_cmpstr (rest, CompareOperator.EQ, "");

    // Single-line space-separated emoji + description
    assert_true (Objects.Project.extract_leading_emoji ("🎬 Watchlist notes", out emoji, out rest));
    assert_cmpstr (emoji, CompareOperator.EQ, "🎬");
    assert_cmpstr (rest, CompareOperator.EQ, "Watchlist notes");

    // Multi-codepoint VS16 emoji
    assert_true (Objects.Project.extract_leading_emoji ("🛠️ Server maintenance", out emoji, out rest));
    assert_cmpstr (emoji, CompareOperator.EQ, "🛠️");
    assert_cmpstr (rest, CompareOperator.EQ, "Server maintenance");

    // ZWJ sequence emoji
    assert_true (Objects.Project.extract_leading_emoji ("👨‍💻 Coding", out emoji, out rest));
    assert_cmpstr (emoji, CompareOperator.EQ, "👨‍💻");
    assert_cmpstr (rest, CompareOperator.EQ, "Coding");

    // Regional indicator flag pair
    assert_true (Objects.Project.extract_leading_emoji ("🇯🇵 Trip", out emoji, out rest));
    assert_cmpstr (emoji, CompareOperator.EQ, "🇯🇵");
    assert_cmpstr (rest, CompareOperator.EQ, "Trip");

    // Keycap sequence
    assert_true (Objects.Project.extract_leading_emoji ("1️⃣ First", out emoji, out rest));
    assert_cmpstr (emoji, CompareOperator.EQ, "1️⃣");
    assert_cmpstr (rest, CompareOperator.EQ, "First");

    // Newline-separated fallback still works
    assert_true (Objects.Project.extract_leading_emoji ("🎬\nSecond line", out emoji, out rest));
    assert_cmpstr (emoji, CompareOperator.EQ, "🎬");
    assert_cmpstr (rest, CompareOperator.EQ, "Second line");

    // Plain text and digits must NOT be parsed as emoji
    assert_false (Objects.Project.extract_leading_emoji ("Медиа: Смотрю", out emoji, out rest));
    assert_cmpstr (rest, CompareOperator.EQ, "Медиа: Смотрю");
    assert_false (Objects.Project.extract_leading_emoji ("123 tasks", out emoji, out rest));
    assert_cmpstr (rest, CompareOperator.EQ, "123 tasks");

    // Formatting rules: bare emoji when description empty, single-line space-separated otherwise
    assert_cmpstr (Objects.Project.format_caldav_description (ProjectIconStyle.EMOJI, "🎬", ""), CompareOperator.EQ, "🎬");
    assert_cmpstr (Objects.Project.format_caldav_description (ProjectIconStyle.EMOJI, "🎬", "Watchlist"), CompareOperator.EQ, "🎬 Watchlist");
    assert_cmpstr (Objects.Project.format_caldav_description (ProjectIconStyle.PROGRESS, "🎬", "Watchlist"), CompareOperator.EQ, "Watchlist");
    assert_cmpstr (Objects.Project.format_caldav_description (ProjectIconStyle.PROGRESS, "🎬", ""), CompareOperator.EQ, "");
}

int main (string[] args) {
    Test.init (ref args);

    Planify.Tests.ItemSorting.register_tests ();
    Planify.Tests.JsonUtils.register_tests ();
    Planify.Tests.DueDate.register_tests ();
    Planify.Tests.DateRecognition.register_tests ();
    Test.add_func ("/core/language_resolution", test_language_resolution);
    Test.add_func ("/core/caldav_emoji_description", test_caldav_emoji_description);

    return Test.run ();
}
