#!/usr/bin/env python3
"""Launches mock_caldav_server.py in an isolated XDG temp dir and runs test-caldav-sync."""

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


def main() -> int:
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <test-caldav-sync-binary>", file=sys.stderr)
        return 2

    test_bin = sys.argv[1]
    server_script = Path(__file__).resolve().parent / "mock_caldav_server.py"
    tmp_dir = Path(tempfile.mkdtemp(prefix="planlet-caldav-test-"))

    server = subprocess.Popen(
        [sys.executable, str(server_script), "--port", "0"],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    try:
        ready_line = server.stdout.readline().strip()
        if not ready_line.startswith("READY "):
            err = server.stderr.read()
            print(f"Mock CalDAV server failed to start: {ready_line!r}\n{err}", file=sys.stderr)
            return 1
        port = int(ready_line.split()[1])

        env = os.environ.copy()
        env["MOCK_CALDAV_URL"] = f"http://127.0.0.1:{port}"
        env["XDG_DATA_HOME"] = str(tmp_dir / "data")
        env["XDG_CONFIG_HOME"] = str(tmp_dir / "config")
        env["XDG_CACHE_HOME"] = str(tmp_dir / "cache")
        env["NO_PROXY"] = "127.0.0.1,localhost"
        env["no_proxy"] = "127.0.0.1,localhost"
        env["GSETTINGS_BACKEND"] = "memory"

        result = subprocess.run([test_bin], env=env, check=False)
        return result.returncode
    finally:
        server.terminate()
        try:
            server.wait(timeout=5)
        except subprocess.TimeoutExpired:
            server.kill()
        shutil.rmtree(tmp_dir, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
