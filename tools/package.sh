#!/usr/bin/env bash
# Builds a release: dist/KeystoneKeep.zip, the addon folder of a tagged
# commit, ready to unpack into Interface/AddOns.
#
# Usage: tools/package.sh <tag>     (v and the version: v0.1.0)
#
# Refuses a tag whose a.b.c is not both the TOC's version and the first
# heading of CHANGELOG.md in that commit. A refused build leaves no zip.
set -euo pipefail

fail() {
    echo "error: $*" >&2
    exit 1
}

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dist="$repo_dir/dist"
zip="$dist/KeystoneKeep.zip"
# First, so that no refusal below leaves an older release's zip to publish.
rm -f "$zip"

[[ $# -eq 1 ]] || fail "usage: tools/package.sh <tag>, such as v0.1.0"
tag="$1"
[[ "$tag" =~ ^v([0-9]+\.[0-9]+\.[0-9]+)$ ]] || fail "'$tag' is not v and a plain a.b.c, such as v0.1.0"
version="${BASH_REMATCH[1]}"
commit="$(git -C "$repo_dir" rev-parse --quiet --verify "refs/tags/$tag^{commit}")" || fail "there is no tag $tag"

toc="$(git -C "$repo_dir" show "$commit:KeystoneKeep/KeystoneKeep.toc")"
toc_version="$(sed -n 's/^## Version: *//p' <<<"$toc")"
[[ "$toc_version" == "$version" ]] || fail "$tag: KeystoneKeep.toc says version '$toc_version', not $version"

changelog="$(git -C "$repo_dir" show "$commit:CHANGELOG.md")"
heading="$(sed -n '/^## /{s/^## //p;q;}' <<<"$changelog")"
[[ "${heading%%[: ]*}" == "$version" ]] || fail "$tag: CHANGELOG.md opens on '$heading', not $version"

mkdir -p "$dist"
tmp="$(mktemp -d "$dist/.package.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
# A zip entry holds local time: under UTC a tag gives the same file on
# every machine.
TZ=UTC git -C "$repo_dir" archive --format=zip -o "$tmp/release.zip" "$commit" KeystoneKeep

# git archive stamps the hash only when it is given a commit or a tag whose
# .gitattributes asks for it; an unstamped copy keeps the test commands.
core="$(unzip -p "$tmp/release.zip" KeystoneKeep/Core/Namespace.lua)"
[[ "$core" == *"\"$commit\""* ]] || fail "$tag: Core/Namespace.lua is not stamped, so the zip would ship /kk grant, /kk unlock and /kk invincible"

mv "$tmp/release.zip" "$zip"
echo "Keystone Keep $version, commit $commit: $zip"
