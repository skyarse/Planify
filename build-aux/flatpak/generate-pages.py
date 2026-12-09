#!/usr/bin/env python3
import argparse
import base64
from pathlib import Path


def build_flatpakref(repo_url: str, branch: str, gpg_b64: str) -> str:
    return (
        "[Flatpak Ref]\n"
        "Title=Planlet\n"
        "Name=io.github.skyarse.Planlet\n"
        f"Branch={branch}\n"
        f"Url={repo_url}\n"
        "SuggestRemoteName=planlet\n"
        "IsRuntime=false\n"
        "RuntimeRepo=https://dl.flathub.org/repo/flathub.flatpakrepo\n"
        f"GPGKey={gpg_b64}\n"
    )


def build_flatpakrepo(repo_url: str, gpg_b64: str, pages_url: str) -> str:
    icon_url = f"{pages_url.rstrip('/')}/icon.svg"
    return (
        "[Flatpak Repo]\n"
        "Title=Planlet\n"
        f"Url={repo_url}\n"
        "Homepage=https://github.com/skyarse/Planlet\n"
        "Comment=Official Planlet Flatpak repository\n"
        f"Icon={icon_url}\n"
        f"GPGKey={gpg_b64}\n"
    )


def build_index_html(pages_url: str) -> str:
    base = pages_url.rstrip("/")
    repo_file_url = f"{base}/Planlet.flatpakrepo"
    return f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Planlet Flatpak Repository</title>
  <style>
    body {{ font-family: system-ui, sans-serif; max-width: 720px; margin: 3rem auto; padding: 0 1rem; line-height: 1.6; }}
    pre {{ background: #1e1e2e; color: #cdd6f4; padding: 1rem; border-radius: 8px; overflow-x: auto; }}
    a {{ color: #1d4ed8; }}
  </style>
</head>
<body>
  <h1>Planlet Flatpak Repository</h1>
  <p>Install Planlet with automatic updates and full KDE Discover / GNOME Software metadata:</p>
  <pre><code>flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak remote-add --user --if-not-exists planlet {repo_file_url}
flatpak install --user planlet io.github.skyarse.Planlet</code></pre>
  <ul>
    <li><a href="Planlet.flatpakrepo">Planlet.flatpakrepo</a></li>
    <li><a href="Planlet.flatpakref">Planlet.flatpakref</a></li>
    <li><a href="https://github.com/skyarse/Planlet">GitHub Repository</a></li>
  </ul>
</body>
</html>
"""


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate Flatpak Pages files (.flatpakref, .flatpakrepo, index.html).")
    parser.add_argument("--gpg-pub", required=True, type=Path, help="Path to binary OpenPGP public key")
    parser.add_argument("--repo-url", required=True, help="OSTree repository URL (e.g. https://skyarse.github.io/Planlet/repo/)")
    parser.add_argument("--pages-url", default="https://skyarse.github.io/Planlet/", help="Base GitHub Pages URL")
    parser.add_argument("--branch", default="stable", help="Flatpak branch name")
    parser.add_argument("--out-dir", required=True, type=Path, help="Output directory")
    parser.add_argument("--ref-only", type=Path, help="Write only a .flatpakref to this exact file path")
    parser.add_argument("--repo-only", type=Path, help="Write only a .flatpakrepo to this exact file path")
    args = parser.parse_args()

    gpg_b64 = base64.b64encode(args.gpg_pub.read_bytes()).decode("ascii")
    repo_url = args.repo_url if args.repo_url.endswith("/") else f"{args.repo_url}/"

    if args.ref_only is not None:
        args.ref_only.parent.mkdir(parents=True, exist_ok=True)
        args.ref_only.write_text(build_flatpakref(repo_url, args.branch, gpg_b64), encoding="utf-8")
        return

    if args.repo_only is not None:
        args.repo_only.parent.mkdir(parents=True, exist_ok=True)
        args.repo_only.write_text(build_flatpakrepo(repo_url, gpg_b64, args.pages_url), encoding="utf-8")
        return

    args.out_dir.mkdir(parents=True, exist_ok=True)
    (args.out_dir / "Planlet.flatpakref").write_text(build_flatpakref(repo_url, args.branch, gpg_b64), encoding="utf-8")
    (args.out_dir / "Planlet.flatpakrepo").write_text(build_flatpakrepo(repo_url, gpg_b64, args.pages_url), encoding="utf-8")
    (args.out_dir / "index.html").write_text(build_index_html(args.pages_url), encoding="utf-8")
    (args.out_dir / ".nojekyll").write_text("", encoding="utf-8")


if __name__ == "__main__":
    main()
