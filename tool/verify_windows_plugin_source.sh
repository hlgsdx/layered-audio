#!/usr/bin/env bash

set -euo pipefail

project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
submodule_path="third_party/just_audio_windows"
package_path="${submodule_path}/just_audio_windows"

fail() {
  printf 'Windows plugin source check failed: %s\n' "$1" >&2
  exit 1
}

test -f "${project_root}/.gitmodules" || fail '.gitmodules is missing'
test -d "${project_root}/${submodule_path}" || fail 'submodule directory is missing; run git submodule update --init --recursive'
test -f "${project_root}/${package_path}/pubspec.yaml" || fail 'nested just_audio_windows package is missing; initialize the submodule'

submodule_status="$(git -C "$project_root" submodule status -- "$submodule_path")"
case "$submodule_status" in
  -*) fail 'submodule is registered but not initialized' ;;
  +*) fail 'submodule has local changes or is not at the recorded parent commit' ;;
esac

grep -Fq 'url = https://github.com/hlgsdx/just_audio_windows.git' "${project_root}/.gitmodules" || fail 'unexpected submodule URL'
grep -Fq 'path: third_party/just_audio_windows/just_audio_windows' "${project_root}/pubspec.yaml" || fail 'pubspec does not target the nested package'
grep -Fq 'name: just_audio_windows' "${project_root}/${package_path}/pubspec.yaml" || fail 'nested package name is not just_audio_windows'

lockfile="${project_root}/pubspec.lock"
test -f "$lockfile" || fail 'pubspec.lock is missing; run flutter pub get'
grep -A8 -F '  just_audio_windows:' "$lockfile" | grep -Fq 'source: path' || fail 'lockfile does not resolve just_audio_windows from a path'
grep -A8 -F '  just_audio_windows:' "$lockfile" | grep -Fq 'third_party/just_audio_windows/just_audio_windows' || fail 'lockfile path is not the nested package'
grep -A10 -F '  just_audio:' "$lockfile" | grep -Fq 'version: "0.10.6"' || fail 'lockfile does not keep just_audio at 0.10.6'

submodule_commit="$(printf '%s\n' "$submodule_status" | awk '{print $1}')"
printf 'Windows plugin source check passed: %s at %s\n' "$package_path" "$submodule_commit"
