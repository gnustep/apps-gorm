#!/usr/bin/env bash
# Retry draft uploads without replacing assets on a published release.
set -euo pipefail

tag=${1:?Usage: publish-release.sh TAG OUTPUT_DIRECTORY}
output=${2:?Usage: publish-release.sh TAG OUTPUT_DIRECTORY}
if is_draft=$(gh release view "$tag" --json isDraft --jq '.isDraft'); then
    if [ "$is_draft" != true ]; then
        echo "Release $tag is already published; refusing to replace assets" >&2
        exit 1
    fi
    gh release upload "$tag" "$output/"* --clobber
else
    version=${tag#gorm-}
    gh release create "$tag" "$output/"* \
        --verify-tag --draft --title "Gorm ${version//_/.}" \
        --generate-notes
fi
