/*
 * Copyright © 2023 Alain M. (https://github.com/alainm23/planify)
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

namespace Constants {
    public const string SOUP_USER_AGENT = "Planlet";
#if DEVELOPMENT
    public const bool IS_DEVELOPMENT = true;
#else
    public const bool IS_DEVELOPMENT = false;
#endif
    public const string BACKUP_VERSION = "2.0";
    public const int UPDATE_TIMEOUT = 1500;
    public const int DESTROY_TIMEOUT = 750;
    public const int STARTUP_SYNC_TIMEOUT = 2500;
    public const int SHORT_NAME_SIZE = 20;
    public const int PRIORITY_1 = 4;
    public const int PRIORITY_2 = 3;
    public const int PRIORITY_3 = 2;
    public const int PRIORITY_4 = 1;
    public const int SCROLL_STEPS = 6;
    public const string ISSUE_URL = "https://github.com/skyarse/Planlet/issues";
    public const string NEW_ISSUE_URL = "https://github.com/skyarse/Planlet/issues/new";
    public const string WEBLATE_URL = "https://github.com/skyarse/Planlet";
    public const string FLATHUB_URL = "https://github.com/skyarse/Planlet/releases";
    public const bool BLOCK_PAST_DAYS = true;
    public const int COMPLETED_PAGE_SIZE = 30;
    public const int HEADERBAR_TITLE_SCROLL_THRESHOLD = 24;
    public const string DEFAULT_ACCENT_COLOR = "#3584e4";
}
