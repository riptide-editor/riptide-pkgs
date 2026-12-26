#!/usr/bin/env bash
# Looks for a newer release of each package than its newest manifest, where
# tools/tracks.txt says.
#   bash tools/updates.sh                 one line per package: STATE NAME VERSION [NEW TAG]
#   bash tools/updates.sh --manifest NAME the newer release's manifest, made from the newest one
#   bash tools/updates.sh --issues        an issue for each newer release that never had one
#   bash tools/updates.sh --issues --dry-run  what --issues would open
# STATE is current, newer, unreachable (its releases cannot be read) or
# untracked (not in tracks.txt); the last two make the exit code 1.
# A manifest's SHA-256 and size are the ones GitHub states; a SHA-256 it does
# not state is left empty, to be computed from the file. Downloads nothing.
# Needs gh (with GH_TOKEN).
set -euo pipefail
cd "$(dirname "$0")/.."

# track NAME: its KIND REPOSITORY TAGS
track() { awk -v n="$1" '$1 == n { print $2, $3, $4 }' tools/tracks.txt; }

# newest NAME: the version of its newest manifest
newest() { basename -a packages/"$1"/*.riptide_package | sed 's/\.riptide_package$//' | sort -V | tail -1; }

# numbers TAG: the version in a tag as its author writes it (Sans2.004: 2.004)
numbers() { sed -E 's/^[^0-9]*//' <<<"$1"; }

# version TAG: the version in a tag as RIPTIDE writes it (Sans2.004: 2.4.0)
version() { numbers "$1" | awk -F. '{ printf "%d.%d.%d\n", $1, $2, $3 }'; }

# latest KIND REPOSITORY TAGS: VERSION TAG of the highest version
latest() {
  local tags t
  case $1 in
    release) tags=$(gh api "repos/$2/releases?per_page=100" --jq '.[] | select(.draft or .prerelease | not) | .tag_name') ;;
    tag) tags=$(gh api --paginate "repos/$2/git/matching-refs/tags" --jq '.[].ref | ltrimstr("refs/tags/")') ;;
    *) echo "tools/tracks.txt: no such kind as $1" >&2; return 1 ;;
  esac || return 1
  while IFS= read -r t; do
    if [[ $t =~ $3 ]]; then echo "$(version "$t") $t"; fi
  done <<<"$tags" | sort -V | tail -1
}

# state NAME: STATE NAME VERSION [NEW TAG]
state() {
  local kind repo tags cur new tag line
  cur=$(newest "$1")
  read -r kind repo tags <<<"$(track "$1")"
  if [ -z "$kind" ]; then echo "untracked $1 $cur"; return; fi
  if ! line=$(latest "$kind" "$repo" "$tags") || [ -z "$line" ]; then echo "unreachable $1 $cur"; return; fi
  read -r new tag <<<"$line"
  if [ "$(printf '%s\n' "$cur" "$new" | sort -V | tail -1)" = "$cur" ]; then
    echo "current $1 $cur"
  else
    echo "newer $1 $cur $new $tag"
  fi
}

# commit REPOSITORY TAG: the commit a tag names
commit() { gh api "repos/$1/commits/$2" --jq .sha; }

# facts KIND REPOSITORY TAG URL: SIZE [SHA256] of a release's file, or nothing
facts() {
  local path
  case $1 in
    release) gh api "repos/$2/releases/tags/$3" --jq ".assets[] | select(.browser_download_url == \"$4\") | \"\(.size) \((.digest // \"\") | ltrimstr(\"sha256:\"))\"" ;;
    tag)
      path=${4#"https://raw.githubusercontent.com/$2/"}
      gh api "repos/$2/contents/${path#*/}?ref=$3" --jq .size ;;
  esac
}

# manifest NAME: prints the manifest of its newer release
manifest() {
  local st cur new tag kind repo tags old_tag old_commit new_commit line url size sha
  read -r st _ cur new tag <<<"$(state "$1")"
  [ "$st" = newer ] || { echo "$1: $st, no newer release" >&2; return 1; }
  read -r kind repo tags <<<"$(track "$1")"
  local text
  text=$(cat "packages/$1/$cur.riptide_package")
  if [ "$kind" = tag ]; then
    # the address names the tag's commit, and the comments its version as written there
    old_tag=$(gh api --paginate "repos/$repo/git/matching-refs/tags" --jq '.[].ref | ltrimstr("refs/tags/")' |
      while IFS= read -r t; do if [[ $t =~ $tags ]] && [ "$(version "$t")" = "$cur" ]; then echo "$t"; fi; done | tail -1)
    [ -n "$old_tag" ] || { echo "$1: no tag of $cur" >&2; return 1; }
    old_commit=$(commit "$repo" "$old_tag")
    new_commit=$(commit "$repo" "$tag")
    text=${text//"$old_commit"/"$new_commit"}
    text=${text//"$(numbers "$old_tag")"/"$(numbers "$tag")"}
  fi
  text=${text//"$cur"/"$new"}
  size='' sha=''
  while IFS= read -r line; do
    case $line in
      *' url: "'*)
        url=${line#*\"} url=${url%\"*}
        read -r size sha <<<"$(facts "$kind" "$repo" "$tag" "$url")"
        [ -n "$size" ] || { echo "$1: $tag has no $url" >&2; return 1; } ;;
      *' sha256: "'*) line="${line%%\"*}\"$sha\"" ;;
      *' size: '*) line="${line%%size:*}size: $size" ;;
    esac
    printf '%s\n' "$line"
  done <<<"$text"
}

# body NAME VERSION TAG: the issue's text
body() {
  local kind repo text from
  read -r kind repo _ <<<"$(track "$1")"
  from="https://github.com/$repo/tree/$3"
  if [ "$kind" = release ]; then from="https://github.com/$repo/releases/tag/$3"; fi
  echo "\`$1\` $2 is out, and the newest manifest here is of $(newest "$1"): $from"
  echo
  if text=$(manifest "$1"); then
    echo "The manifest, \`packages/$1/$2.riptide_package\`, made from the one before it with the sizes and SHA-256s GitHub states. To check before it is added: its text (what it says of versions and what the package gives), the license, and an empty \`sha256\`, which is computed from the file."
    echo
    printf '%s\n' '~~~text' "$text" '~~~'
  else
    echo "No manifest could be made from the one before it; its files may have other names in this release."
  fi
  echo
  echo "Close this issue where the version is not wanted: the check asks once for each."
}

# issues [--dry-run]: opens an issue for each newer release that never had one
issues() {
  local lines st name cur new tag title titles rc=0
  lines=$(report) || rc=1
  echo "$lines"
  titles=$(gh issue list --state all --limit 1000 --json title --jq '.[].title')
  while read -r st name cur new tag; do
    [ "$st" = newer ] || continue
    title="$name $new is out"
    if grep -qxF "$title" <<<"$titles"; then
      echo "$title: has an issue"
    elif [ "${1:-}" = --dry-run ]; then
      printf '\n%s\n\n' "$title"
      body "$name" "$new" "$tag"
    else
      body "$name" "$new" "$tag" | gh issue create --title "$title" --label enhancement --body-file -
    fi
  done <<<"$lines"
  return $rc
}

# report: every package's state; 1 where one could not be told
report() {
  local d line rc=0
  for d in packages/*/; do
    line=$(state "$(basename "$d")")
    echo "$line"
    case $line in unreachable* | untracked*) rc=1 ;; esac
  done
  return $rc
}

case ${1:-} in
  "") report ;;
  --manifest) manifest "${2:?usage: bash tools/updates.sh --manifest NAME}" ;;
  --issues) issues "${2:-}" ;;
  *) echo "usage: bash tools/updates.sh [--manifest NAME | --issues [--dry-run]]" >&2; exit 2 ;;
esac
