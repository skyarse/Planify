#!/usr/bin/env python3
"""Generate a synthetic Planify SQLite DB and benchmark CLI load/query + RSS/PSS."""

import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time
import uuid
from pathlib import Path


def build_synthetic_db(db_path: Path, num_projects: int = 20, active_tasks: int = 1000, completed_tasks: int = 500):
    db_path.parent.mkdir(parents=True, exist_ok=True)
    if db_path.exists():
        db_path.unlink()

    con = sqlite3.connect(db_path)
    cur = con.cursor()
    cur.executescript(
        """
        PRAGMA journal_mode = WAL;
        CREATE TABLE IF NOT EXISTS Sources (
            id TEXT PRIMARY KEY, source_type TEXT NOT NULL, display_name TEXT,
            added_at TEXT, updated_at TEXT, is_visible INTEGER, child_order INTEGER,
            sync_server INTEGER, last_sync TEXT, data TEXT
        );
        CREATE TABLE IF NOT EXISTS Projects (
            id TEXT PRIMARY KEY, name TEXT, color TEXT, backend_type TEXT,
            inbox_project INTEGER, team_inbox INTEGER, child_order INTEGER,
            is_deleted INTEGER, is_archived INTEGER, is_favorite INTEGER,
            shared INTEGER, view_style TEXT, sort_order INTEGER, parent_id TEXT,
            collapsed INTEGER, icon_style TEXT, emoji TEXT, show_completed INTEGER,
            description TEXT, due_date TEXT, inbox_section_hidded INTEGER,
            sync_id TEXT, source_id TEXT, calendar_url TEXT, sorted_by TEXT,
            calendar_source_uid TEXT, markdown_setting TEXT, extra_data TEXT
        );
        CREATE TABLE IF NOT EXISTS Sections (
            id TEXT PRIMARY KEY, name TEXT, archived_at TEXT, added_at TEXT,
            project_id TEXT, section_order INTEGER, collapsed INTEGER,
            is_deleted INTEGER, is_archived INTEGER, color TEXT, description TEXT,
            hidded INTEGER, extra_data TEXT
        );
        CREATE TABLE IF NOT EXISTS Items (
            id TEXT PRIMARY KEY, content TEXT, description TEXT, due TEXT,
            added_at TEXT, completed_at TEXT, updated_at TEXT, section_id TEXT,
            project_id TEXT, parent_id TEXT, priority INTEGER, child_order INTEGER,
            checked INTEGER, is_deleted INTEGER, day_order INTEGER, collapsed INTEGER,
            pinned INTEGER, labels TEXT, extra_data TEXT, item_type TEXT,
            deadline TEXT, calendar_event_uid TEXT, is_trash INTEGER
        );
        CREATE TABLE IF NOT EXISTS Labels (
            id TEXT PRIMARY KEY, name TEXT, color TEXT, item_order INTEGER,
            is_deleted INTEGER, is_favorite INTEGER, backend_type TEXT, source_id TEXT
        );
        CREATE TABLE IF NOT EXISTS Reminders (
            id TEXT PRIMARY KEY, notify_uid INTEGER, item_id TEXT, service TEXT,
            type TEXT, due TEXT, mm_offset INTEGER, is_deleted INTEGER
        );
        CREATE TABLE IF NOT EXISTS Attachments (
            id TEXT PRIMARY KEY, item_id TEXT, file_type TEXT, file_name TEXT,
            file_size INTEGER, file_path TEXT
        );
        CREATE INDEX IF NOT EXISTS idx_items_project_id ON Items(project_id);
        CREATE INDEX IF NOT EXISTS idx_items_section_id ON Items(section_id);
        CREATE INDEX IF NOT EXISTS idx_items_parent_id ON Items(parent_id);
        CREATE INDEX IF NOT EXISTS idx_items_state ON Items(is_deleted, is_trash, checked);
        """
    )

    now = "2026-12-06T00:00:00Z"
    cur.execute(
        "INSERT INTO Sources VALUES (?,?,?,?,?,?,?,?,?,?)",
        ("local", "local", "Local", now, now, 1, 0, 0, "", "{}"),
    )

    project_ids = []
    for p in range(num_projects):
        pid = str(uuid.uuid4())
        project_ids.append(pid)
        cur.execute(
            "INSERT INTO Projects VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
            (
                pid, f"Benchmark Project {p + 1}", "blue", "local",
                1 if p == 0 else 0, 0, p, 0, 0, 0, 0, "list", 0, "",
                0, "progress", "", 0, "", "", 0, "", "local", "", "manual",
                "", "global_default", "{}",
            ),
        )

    total = active_tasks + completed_tasks
    rows = []
    for i in range(total):
        is_done = 1 if i >= active_tasks else 0
        pid = project_ids[i % num_projects]
        rows.append((
            str(uuid.uuid4()),
            f"Task #{i + 1} with **bold** and `code` and [link](https://example.org/{i})",
            f"Description line for task {i + 1} _italic_ https://example.org/doc/{i}",
            "", now, now if is_done else "", now, "", pid, "",
            (i % 4) + 1, i, is_done, 0, 0, 0, 1 if i % 50 == 0 else 0,
            "", "{}", "task", "", "", 0,
        ))

    cur.executemany(
        "INSERT INTO Items VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
        rows,
    )
    con.commit()
    con.close()
    return project_ids[0]


def run_cli_bench(cli_bin: Path, appdir: Path, data_home: Path, project_id: str, runs: int = 5):
    env = os.environ.copy()
    env["XDG_DATA_HOME"] = str(data_home)
    env["XDG_DATA_DIRS"] = f"{appdir / 'share'}:/usr/local/share:/usr/share"
    env["GSETTINGS_BACKEND"] = "memory"
    env["LD_LIBRARY_PATH"] = f"{appdir / 'lib'}:{env.get('LD_LIBRARY_PATH', '')}"

    times = []
    peak_rss_kb = 0
    for _ in range(runs):
        with tempfile.TemporaryFile() as err_file:
            t0 = time.perf_counter()
            proc = subprocess.Popen(
                [str(cli_bin), "list", "--project-id", project_id],
                env=env,
                stdout=subprocess.DEVNULL,
                stderr=err_file,
            )
            _, status, rusage = os.wait4(proc.pid, 0)
            elapsed_ms = (time.perf_counter() - t0) * 1000.0
            if os.WIFEXITED(status) and os.WEXITSTATUS(status) != 0:
                err_file.seek(0)
                err = err_file.read().decode("utf-8", "replace")
                raise RuntimeError(f"CLI exited {os.WEXITSTATUS(status)}: {err}")
            times.append(elapsed_ms)
            peak_rss_kb = max(peak_rss_kb, rusage.ru_maxrss)
    return min(times), sum(times) / len(times), max(times), peak_rss_kb / 1024.0


if __name__ == "__main__":
    if len(sys.argv) < 2:
        raise SystemExit("Usage: bench-planify.py APPDIR_PATH")
    appdir = Path(sys.argv[1]).resolve()
    cli_bin = appdir / "bin" / "io.github.alainm23.planify.cli"

    with tempfile.TemporaryDirectory(prefix="planify-bench-") as tmp:
        data_home = Path(tmp) / "data"
        db_path = data_home / "io.github.alainm23.planify" / "database.db"
        first_project = build_synthetic_db(db_path)
        lo, avg, hi, peak_mib = run_cli_bench(cli_bin, appdir, data_home, first_project)
        print(f"Synthetic DB (20 projects, 1000 active + 500 completed tasks):")
        print(f"  CLI load+query (5 runs): min={lo:.1f} ms  avg={avg:.1f} ms  max={hi:.1f} ms  peak_RSS={peak_mib:.1f} MiB")
