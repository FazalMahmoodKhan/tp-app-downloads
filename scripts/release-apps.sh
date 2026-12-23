#!/usr/bin/env bash
# Run by .github/workflows/release-apps.yml. Safe to run again with the same inputs.
#
# 1. Download every build and check its SHA-256. Nothing is published if one is wrong.
# 2. Upload the builds beside the current files, under temporary names.
# 3. For each app, rename the current file to tp-<app>-<version>.apk and the new one to
#    tp-<app>.apk. If the script stops in between, the current file gets its name back.
# 4. Check that the fixed links serve the new builds.
set -euo pipefail

TAG=apps
RETRY_SECONDS="${RETRY_SECONDS:-5}"
fail() { echo "::error::$*"; exit 1; }

[[ "$REPLACED_VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]] || fail "The replaced version must look like 1.0.0"

release=$(gh api "repos/$GH_REPO/releases/tags/$TAG" --jq .id)
latest=$(gh api "repos/$GH_REPO/releases/latest" --jq .tag_name)
[[ "$latest" == "$TAG" ]] || fail "The latest release is '$latest', not '$TAG': the fixed links would not serve these files"

retry() {
  local attempt
  for attempt in 1 2 3 4; do
    "$@" && return 0
    [[ $attempt == 4 ]] || sleep "$RETRY_SECONDS"
  done
  return 1
}
asset() { # asset <name> <field>
  gh api "repos/$GH_REPO/releases/$release/assets?per_page=100" --jq ".[] | select(.name == \"$1\") | .$2"
}
rename() {
  gh api -X PATCH "repos/$GH_REPO/releases/assets/$1" -f name="$2" --jq '"  now named \(.name)"'
}

# Whatever stops the script during a switch, the fixed link must not be left without a file.
switching=""
current=""
restore() {
  local status=$?
  trap - EXIT
  if [[ -n "$switching" && -z "$(retry asset "tp-$switching.apk" id)" ]]; then
    if retry rename "$current" "tp-$switching.apk"; then
      echo "::error::$switching: the switch did not finish, the current file is back in place"
    else
      echo "::error::$switching: THE DOWNLOAD LINK IS DOWN. On the '$TAG' release, rename tp-$switching-$REPLACED_VERSION.apk to tp-$switching.apk"
    fi
    [[ $status != 0 ]] || status=1
  fi
  exit "$status"
}
trap restore EXIT
trap 'exit 130' INT TERM

work=$(mktemp -d)
apps=()
pending=()
for app in customer staff scanner; do
  url_var="${app^^}_URL"
  sha_var="${app^^}_SHA256"
  url="${!url_var:-}"
  sha="${!sha_var:-}"
  [[ -n "$url" ]] || { echo "$app: skipped"; continue; }
  [[ "$url" =~ ^https://expo\.dev/artifacts/eas/[A-Za-z0-9_-]+\.apk$ ]] || fail "$app: not an expo.dev build address"
  [[ "$sha" =~ ^[0-9a-f]{64}$ ]] || fail "$app: the SHA-256 must be 64 lowercase hex characters"
  apps+=("$app")
  if [[ "$(asset "tp-$app.apk" digest)" == "sha256:$sha" ]]; then
    echo "$app: this build is already behind the link"
    continue
  fi
  live=$(asset "tp-$app.apk" id)
  kept=$(asset "tp-$app-$REPLACED_VERSION.apk" id)
  [[ -n "$live" || -n "$kept" ]] || fail "$app: the release has no tp-$app.apk to replace"
  [[ -z "$live" || -z "$kept" ]] || fail "$app: tp-$app-$REPLACED_VERSION.apk is already there, check the replaced version"
  curl -fsSL --proto '=https' --proto-redir '=https' --retry 3 -o "$work/tp-$app-new.apk" "$url"
  echo "$sha  $work/tp-$app-new.apk" | sha256sum --check --status || fail "$app: the download does not match its SHA-256"
  echo "$app: downloaded and checked"
  pending+=("$app")
done
[[ ${#apps[@]} -gt 0 ]] || fail "No build address was given"

for app in "${pending[@]}"; do
  retry gh release upload "$TAG" "$work/tp-$app-new.apk" --clobber
  echo "$app: uploaded"
done

for app in "${pending[@]}"; do
  live=$(asset "tp-$app.apk" id)
  # No live file means an earlier run was cut off after the first rename: carry on from there.
  current="${live:-$(asset "tp-$app-$REPLACED_VERSION.apk" id)}"
  new=$(asset "tp-$app-new.apk" id)
  [[ -n "$current" && -n "$new" ]] || fail "$app: a file is missing, its link was not changed"
  echo "$app: switching the link"
  switching=$app
  [[ -z "$live" ]] || retry rename "$current" "tp-$app-$REPLACED_VERSION.apk"
  retry rename "$new" "tp-$app.apk"
  switching=""
done

serves() { # serves <link> <sha256>
  curl -fsSL -o "$work/served.apk" "$1" && echo "$2  $work/served.apk" | sha256sum --check --status
}
for app in "${apps[@]}"; do
  sha_var="${app^^}_SHA256"
  link="https://github.com/$GH_REPO/releases/latest/download/tp-$app.apk"
  retry serves "$link" "${!sha_var}" || fail "$app: $link does not serve the new build yet"
  echo "$app: $link serves the new build"
done
