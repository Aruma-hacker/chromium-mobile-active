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
git apply --check "$config_dir/mobile-extension-webui.patch"
git apply "$config_dir/mobile-extension-webui.patch"
./build/install-build-deps.sh --no-prompt
gclient runhooks
mkdir -p out/MobileExtensionsExperiment
cp "$config_dir/args.gn" out/MobileExtensionsExperiment/args.gn
# Only generate the APK dependency graph. The default all-target graph also
# evaluates desktop extension browser tests requiring the desktop WebUI NTP.
# Do not enable that NTP: the phone's native new-tab UI must stay in place.
gn gen out/MobileExtensionsExperiment \
  --root-target=//chrome/android:chrome_public_apk \
  --root-pattern=//chrome/android:chrome_public_apk
autoninja -C out/MobileExtensionsExperiment chrome_public_apk -j4
printf '\nCompile completed. Experimental output:\n'
find out/MobileExtensionsExperiment/apks -maxdepth 1 -name '*.apk' -print
printf 'Not installed or verified on Galaxy; extension and UI checks remain.\n'
