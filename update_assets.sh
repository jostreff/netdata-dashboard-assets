#!/usr/bin/env bash
set -euo pipefail

REPO="${GITHUB_REPOSITORY:-jostreff/netdata-dashboard-assets}"
BASE_URL="https://app.netdata.cloud"
ARCHIVE_FILE="agent.tar.gz"

# Work in a temporary directory, removed on exit
WORK_DIR=$(mktemp -d)
trap 'rm -rf "$WORK_DIR"' EXIT
cd "$WORK_DIR"

# Download once, so the version and the uploaded file always match
curl -fsSL -o "$ARCHIVE_FILE" "${BASE_URL}/agent.tar.gz"

# The longest allFiles.<version>.json name carries the dashboard version
RAW_VERSION=$(tar -tzf "$ARCHIVE_FILE" |
    sed -n 's/.*allFiles\.\(.*\)\.json$/\1/p' |
    awk '{ print length, $0 }' | sort -rn | cut -d' ' -f2- | head -1)

if [ -z "$RAW_VERSION" ]; then
    echo "❌ Грешка: Не можа да се извлече версията" >&2
    exit 1
fi
VERSION="v${RAW_VERSION}"
VERSIONED_ARCHIVE="agent-${VERSION}.tar.gz"

if gh release view "$VERSION" --repo "$REPO" &>/dev/null; then
    echo "✅ Версията $VERSION вече съществува."
    exit 0
fi

# NCUL1 requires every recipient to get a copy of the terms
curl -fsSL -o LICENSE.txt "${BASE_URL}/LICENSE.txt"
curl -fsSL -o 3D_PARTY_LICENSES.txt "${BASE_URL}/3D_PARTY_LICENSES.txt"

# Rename the archive so the asset name carries the version
mv "$ARCHIVE_FILE" "$VERSIONED_ARCHIVE"

cat > release-notes.md <<EOF
Unmodified mirror of the Netdata UI ${VERSION} (${VERSIONED_ARCHIVE}) from ${BASE_URL}.

Licensed under the Netdata Cloud UI License v1.0 (NCUL1), see LICENSE.txt.
For use with Netdata components only. Not affiliated with Netdata Inc.
EOF

gh release create "$VERSION" "$VERSIONED_ARCHIVE" LICENSE.txt 3D_PARTY_LICENSES.txt \
    --repo "$REPO" --title "$VERSION" --notes-file release-notes.md

echo "🎉 Успешно качена версия $VERSION!"
