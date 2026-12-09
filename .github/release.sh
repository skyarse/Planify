#!/usr/bin/env bash
set -euo pipefail

version_pattern='^v[0-9]+\.[0-9]+\.[0-9]+$'
release_tag=$(git tag --points-at "$GITHUB_SHA" | awk -v re="$version_pattern" '$0 ~ re {print; exit}')
if [[ -n "$release_tag" ]] && gh release view "$release_tag" --repo "$GITHUB_REPOSITORY" >/dev/null 2>&1; then
  exit 0
fi

base_version=$(awk -F"'" '/version:/ {print $2; exit}' meson.build)
if [[ -z "$base_version" ]]; then
  base_version="4.20.0"
fi
IFS=. read -r base_major base_minor base_patch <<< "$base_version"
base_patch=${base_patch:-0}

if [[ -z "$release_tag" ]]; then
  previous_series_tag=$(git tag --merged "$GITHUB_SHA" --sort=-version:refname \
    | awk -v prefix="v${base_major}.${base_minor}." 'index($0, prefix) == 1 {print; exit}')
  if [[ -n "$previous_series_tag" ]]; then
    IFS=. read -r major minor patch <<< "${previous_series_tag#v}"
    next_patch=$((patch + 1))
    if (( base_patch > next_patch )); then
      next_patch=$base_patch
    fi
    release_tag="v${major}.${minor}.${next_patch}"
  else
    release_tag="v${base_major}.${base_minor}.${base_patch}"
  fi
fi

ver="${release_tag#v}"
appimage_asset="Planlet-x86_64.AppImage"
zsync_asset="Planlet-x86_64.AppImage.zsync"
flatpak_asset="Planlet-${ver}-x86_64.flatpak"
flatpakref_asset="Planlet.flatpakref"
flatpakrepo_asset="Planlet.flatpakrepo"

mv Planlet-x86_64.flatpak "$flatpak_asset"
chmod +x "$appimage_asset"

release_assets=("$appimage_asset" "$zsync_asset" "$flatpak_asset")
if [[ -f "$flatpakref_asset" ]]; then
  release_assets+=("$flatpakref_asset")
fi
if [[ -f "$flatpakrepo_asset" ]]; then
  release_assets+=("$flatpakrepo_asset")
fi
sha256sum "${release_assets[@]}" > SHA256SUMS

cat > release-notes.md <<EOF
## Planlet ${release_tag}

Lightweight Linux task manager (fork of [Planify](https://github.com/alainm23/planify)).

Built from commit \`${GITHUB_SHA}\`.

SHA-256 checksums are in \`SHA256SUMS\`.
EOF

gh release create "$release_tag" "${release_assets[@]}" SHA256SUMS \
  --repo "$GITHUB_REPOSITORY" \
  --target "$GITHUB_SHA" \
  --title "Planlet ${release_tag}" \
  --notes-file release-notes.md
