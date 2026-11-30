#!/usr/bin/env bash
# Start a CI source release, or publish its completed draft.
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: Scripts/release.sh [--dry-run] [--remote NAME] [--publish]

Read the release number from Version, create an annotated gorm-X_Y_Z tag
at HEAD, and push that tag to origin to start CI. The working tree must
be clean. Existing tags at HEAD may be reused after a failed push.
Generate Documentation/{README,NEWS,INSTALL,ANNOUNCE} from Texinfo before
releasing and display ANNOUNCE on success. Requires makeinfo (GNU Texinfo).

  --remote NAME  Push to this Git remote (default: origin).
  --dry-run      Validate, render ANNOUNCE, and preview without changes.
  --publish      Publish the completed GitHub draft instead of pushing a tag.
                 Run after CI finishes and you have reviewed the draft.
                 Requires an authenticated GitHub CLI (gh).
  -h, --help     Show this help.
EOF
}

remote=origin
dry_run=false
publish=false
while [ "$#" -gt 0 ]; do
    case "$1" in
        --remote)
            if [ "$#" -lt 2 ] || [[ "$2" == -* ]] || [ -z "$2" ]; then
                echo '--remote requires a remote name' >&2
                exit 1
            fi
            remote=$2
            shift 2
            ;;
        --dry-run) dry_run=true; shift ;;
        --publish) publish=true; shift ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done

cd "$(dirname "${BASH_SOURCE[0]}")/.."
if [ -n "$(git status --porcelain --untracked-files=normal)" ]; then
    echo 'Commit or stash working-tree changes before releasing.' >&2
    exit 1
fi
components=()
for key in MAJOR_VERSION MINOR_VERSION SUBMINOR_VERSION; do
    value=$(sed -n "s/^${key}=//p" Version)
    if [[ ! "$value" =~ ^[0-9]+$ ]]; then
        echo "Missing or invalid $key in Version" >&2
        exit 1
    fi
    components+=("$value")
done
version="${components[0]}.${components[1]}.${components[2]}"
tag="gorm-${components[0]}_${components[1]}_${components[2]}"
head=$(git rev-parse HEAD)
url=$(git remote get-url --push "$remote")
if git show-ref --verify --quiet "refs/tags/$tag"; then
    if [ "$(git rev-parse "refs/tags/$tag^{commit}")" != "$head" ]; then
        echo "Existing tag $tag does not identify HEAD; refusing to move it." >&2
        exit 1
    fi
    tag_exists=true
else
    tag_exists=false
fi

# Render all text documents before any tag, push, or publication. Stage them
# outside the checkout so a Texinfo error cannot leave partial release text.
if ! command -v makeinfo >/dev/null 2>&1; then
    echo 'Release documentation requires makeinfo; install GNU Texinfo.' >&2
    exit 1
fi
docs=$(mktemp -d)
trap 'rm -rf "$docs"' EXIT
for name in readme news install announce; do
    cp "Documentation/$name.texi" "$docs/"
done
{
    printf '@set GORM-VERSION %s\n' "$version"
    for key in GNUSTEP_CORE_VERSION GNUSTEP_GCC; do
        value=$(sed -n "s/^${key}=//p" Version)
        if [[ ! "$value" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
            echo "Missing or invalid $key in Version" >&2
            exit 1
        fi
        case "$key" in
            GNUSTEP_CORE_VERSION) printf '@set GNUSTEP-VERSION %s\n' "$value" ;;
            GNUSTEP_GCC) printf '@set GNUSTEP-GCC %s\n' "$value" ;;
        esac
    done
} > "$docs/version.texi"
for name in README NEWS INSTALL ANNOUNCE; do
    source_name=$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')
    (cd "$docs" && makeinfo --plaintext --no-headers -D TEXT-ONLY \
        -o "$name" "$source_name.texi")
    test -s "$docs/$name"
done
if [ "$dry_run" = false ]; then
    for name in README NEWS INSTALL ANNOUNCE version.texi; do
        cp "$docs/$name" "Documentation/$name"
    done
    echo 'Generated text release documents in Documentation/.'
fi

show_announcement() {
    printf '\nANNOUNCE\n\n'
    cat "$docs/ANNOUNCE"
}

if [ "$publish" = true ]; then
    if [ "$tag_exists" != true ]; then
        echo "Fetch the release tag $tag before publishing." >&2
        exit 1
    fi
    # gh --repo accepts HOST/OWNER/REPO; normalize common Git remote URLs.
    case "$url" in
        https://*) repository=${url#https://} ;;
        git@*:*) repository=${url#git@}; repository=${repository/:/\/} ;;
        *) echo "Unsupported GitHub remote URL: $url" >&2; exit 1 ;;
    esac
    repository=${repository%.git}
    archive="gorm-$version.tar.gz"
    # A draft may exist while CI is uploading: require both nonempty assets.
    if ! ready=$(gh release view "$tag" --repo "$repository" --json isDraft,assets \
        --jq ".isDraft and (any(.assets[]; .name == \"$archive\" and .size > 0)) and (any(.assets[]; .name == \"$archive.sha256\" and .size > 0))"); then
        echo "Cannot read release $tag in $repository." >&2
        echo 'A pushed tag is not yet a release: CI must finish both compiler jobs and create the draft first.' >&2
        echo "Check https://$repository/actions before retrying --publish." >&2
        echo 'If CI failed, fix or rerun the failed job. If the draft exists, check gh authentication and repository access.' >&2
        exit 1
    fi
    if [ "$ready" != true ]; then
        echo "Release $tag must be a draft with both completed source assets." >&2
        exit 1
    fi
    if [ "$dry_run" = true ]; then
        echo "Would publish draft $tag in $repository."
    else
        gh release edit "$tag" --repo "$repository" --draft=false
    fi
    show_announcement
    exit 0
fi

if [ "$dry_run" = true ]; then
    echo "Would tag commit $head as $tag and push it to $remote ($url)."
    show_announcement
    exit 0
fi
if [ "$tag_exists" = false ]; then
    git tag -a "$tag" "$head" -m "Gorm $version"
fi
# Push only this tag; never force-update an existing remote tag.
git push "$remote" "refs/tags/$tag:refs/tags/$tag"
echo "Pushed $tag. CI will prepare a draft after both compiler jobs pass."
echo 'Review the completed draft, then run Scripts/release.sh --publish with the same --remote.'
show_announcement
