#!/usr/bin/env bash
# Run only in a disposable Ubuntu cloud build machine, not on the phone.
# This is a first compile experiment, not a finished browser.
set -euo pipefail
version=158.0.8127.44
config_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
build_root="${CHROMIUM_EXPERIMENT_ROOT:-$HOME/chromium-mobile-experiment}"
mkdir -p "$build_root"
free_kib=$(df -Pk "$build_root" | awk 'NR == 2 {print $4}')
ram_kib=$(awk '/MemTotal:/ {print $2}' /proc/meminfo)
if (( free_kib < 100 * 1024 * 1024 || ram_kib < 8 * 1024 * 1024 )); then
  printf 'Insufficient resources: free=%s KiB RAM=%s KiB. Need >=100 GiB free and >=8 GiB RAM.\n' "$free_kib" "$ram_kib" >&2
  exit 2
fi
if [[ -e "$build_root/depot_tools" || -e "$build_root/checkout" ]]; then
  printf 'Use a fresh build directory; existing checkout will not be overwritten.\n' >&2
  exit 2
fi
git clone --depth 1 https://chromium.googlesource.com/chromium/tools/depot_tools.git "$build_root/depot_tools"
export PATH="$build_root/depot_tools:$PATH"
mkdir "$build_root/checkout"
cd "$build_root/checkout"
gclient config --unmanaged https://chromium.googlesource.com/chromium/src.git
printf '\ntarget_os = ["android"]\n' >> .gclient
gclient sync --nohooks --no-history --revision "src@refs/tags/$version"
cd src
applied_patch="$build_root/mobile-extension-webui.applied.patch"
cp "$config_dir/mobile-extension-webui.patch" "$applied_patch"
git apply --check "$applied_patch"
git apply "$applied_patch"
./build/install-build-deps.sh --no-prompt
gclient runhooks
mkdir -p out/MobileExtensionsExperiment
cp "$config_dir/args.gn" out/MobileExtensionsExperiment/args.gn
patch_blob=$(git -C "$config_dir" rev-parse HEAD:mobile-extension-webui.patch)
args_blob=$(git -C "$config_dir" rev-parse HEAD:args.gn)
last_seen_signature="$patch_blob:$args_blob"
control_commit=$(git -C "$config_dir" rev-parse HEAD)
printf 'Chromium %s\nControl commit %s\nPatch %s\nArgs %s\n' \
  "$version" "$control_commit" "$patch_blob" "$args_blob" > "$config_dir/build-provenance.txt"

# On a failed GN/compile attempt, accept only committed patch/args updates from
# this same repository. Reuse this disposable runner and existing object files.
# Record the exact control commit so a successful result remains reproducible.
# The workflow's overall timeout remains the hard limit; no paid runner is used.
wait_for_committed_repair() {
  local repair_deadline=$((SECONDS + 1800))
  local candidate_commit candidate_patch_blob candidate_args_blob candidate_signature
  echo '::notice::BUILD_REPAIR_WAIT: waiting up to 30 minutes for a committed source repair.'
  while (( SECONDS < repair_deadline )); do
    sleep 30
    if ! git -C "$config_dir" fetch --quiet --depth=1 origin main; then
      echo 'Source update check failed; retrying within the same idle limit.'
      continue
    fi
    candidate_commit=$(git -C "$config_dir" rev-parse FETCH_HEAD) || continue
    candidate_patch_blob=$(git -C "$config_dir" rev-parse "$candidate_commit:mobile-extension-webui.patch") || continue
    candidate_args_blob=$(git -C "$config_dir" rev-parse "$candidate_commit:args.gn") || continue
    candidate_signature="$candidate_patch_blob:$candidate_args_blob"
    if [[ "$candidate_signature" == "$last_seen_signature" ]]; then continue; fi
    last_seen_signature="$candidate_signature"
    git -C "$config_dir" show "$candidate_commit:mobile-extension-webui.patch" > "$build_root/candidate.patch" || continue
    git -C "$config_dir" show "$candidate_commit:args.gn" > "$build_root/candidate.args.gn" || continue
    git apply --reverse --check "$applied_patch" || return 2
    git apply --reverse "$applied_patch" || return 2
    if git apply --check "$build_root/candidate.patch"; then
      git apply "$build_root/candidate.patch" || return 2
      cp "$build_root/candidate.patch" "$applied_patch" || return 2
      cp "$build_root/candidate.args.gn" out/MobileExtensionsExperiment/args.gn || return 2
      printf '\nControl commit %s\nPatch %s\nArgs %s\n' \
        "$candidate_commit" "$candidate_patch_blob" "$candidate_args_blob" >> "$config_dir/build-provenance.txt"
      echo "BUILD_REPAIR_APPLIED: $candidate_commit"
      return 0
    fi
    git apply "$applied_patch" || return 2
    echo 'Candidate patch did not match the pinned source; previous patch restored.'
  done
  echo 'No applicable source repair arrived within the 30-minute idle limit.' >&2
  return 1
}

while true; do
  # Generate only the mobile APK graph, excluding unrelated desktop tests.
  if gn gen out/MobileExtensionsExperiment \
      --root-target=//chrome/android:chrome_public_apk \
      --root-pattern=//chrome/android:chrome_public_apk; then
    if autoninja -C out/MobileExtensionsExperiment chrome_public_apk -j4; then
      break
    fi
  fi
  wait_for_committed_repair || exit 1
done
printf '\nCompile completed. Experimental output:\n'
find out/MobileExtensionsExperiment/apks -maxdepth 1 -name '*.apk' -print
printf 'Not installed or verified on Galaxy; extension and UI checks remain.\n'
