#!/usr/bin/env bash
# Package only the tested commit, with the repository's historical tag spelling.
set -euo pipefail

tag=${1:?Usage: package-release.sh TAG OUTPUT_DIRECTORY}
output=${2:?Usage: package-release.sh TAG OUTPUT_DIRECTORY}
if [[ ! "$tag" =~ ^gorm-([0-9]+)_([0-9]+)_([0-9]+)$ ]]; then
    echo "Expected a release tag such as gorm-1_8_0" >&2
    exit 1
fi
version="${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.${BASH_REMATCH[3]}"
# Version is also consumed by GNUmakefile; read its numeric components only.
components=()
for key in MAJOR_VERSION MINOR_VERSION SUBMINOR_VERSION; do
    value=$(sed -n "s/^${key}=//p" Version)
    if [[ ! "$value" =~ ^[0-9]+$ ]]; then
        echo "Missing or invalid $key in Version" >&2
        exit 1
    fi
    components+=("$value")
done
file_version="${components[0]}.${components[1]}.${components[2]}"
if [[ "$version" != "$file_version" ]]; then
    echo "Tag version $version must match Version ($file_version)" >&2
    exit 1
fi
if [[ "$(git rev-parse "refs/tags/$tag^{commit}")" != "$(git rev-parse HEAD)" ]]; then
    echo "Release tag must identify the checked-out commit" >&2
    exit 1
fi

mkdir -p "$output"
archive="gorm-$version.tar.gz"
git archive --format=tar --prefix="gorm-$version/" HEAD | gzip -n > "$output/$archive"
(cd "$output" && sha256sum "$archive" > "$archive.sha256")
