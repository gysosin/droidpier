#!/usr/bin/env bash
set -euo pipefail

repository_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
flutter_bin="${FLUTTER_BIN:-flutter}"
gradle_bin="${GRADLE_BIN:-${repository_dir}/android/gradlew}"
scrcpy_dir="${SCRCPY_DIR:-}"
adb_bin="${ADB_PATH:-$(command -v adb || true)}"
version="${OPEN_DEX_VERSION:-0.1.0-dev}"
architecture="$(uname -m)"
dist_dir="${repository_dir}/dist"
archive_path="${dist_dir}/open-android-dex-macos-${architecture}-${version}.tar.gz"

if [[ -z "${scrcpy_dir}" || ! -x "${scrcpy_dir}/scrcpy" || ! -f "${scrcpy_dir}/scrcpy-server" ]]; then
  echo "SCRCPY_DIR must contain the official scrcpy executable and scrcpy-server." >&2
  exit 2
fi
if [[ -z "${adb_bin}" || ! -x "${adb_bin}" ]]; then
  echo "ADB_PATH or an adb executable on PATH is required." >&2
  exit 2
fi

"${gradle_bin}" -p "${repository_dir}/android" \
  agentJar :companion:assembleDebug test --no-daemon
(
  cd "${repository_dir}/apps/desktop"
  "${flutter_bin}" pub get
  "${flutter_bin}" build macos --release
)

stage_dir="$(mktemp -d)"
trap 'rm -rf -- "${stage_dir}"' EXIT
bundle_dir="${stage_dir}/open-android-dex"
source_app="${repository_dir}/apps/desktop/build/macos/Build/Products/Release/open_android_dex.app"
app_dir="${bundle_dir}/open_android_dex.app"
resource_dir="${app_dir}/Contents/MacOS/resources"
mkdir -p "${bundle_dir}"
cp -a "${source_app}" "${app_dir}"
mkdir -p "${resource_dir}/android" "${resource_dir}/licenses" "${resource_dir}/scrcpy"
cp -a "${scrcpy_dir}/." "${resource_dir}/scrcpy/"
cp "${adb_bin}" "${resource_dir}/scrcpy/adb"
cp "${repository_dir}/android/agent/build/outputs/open-dex-agent.jar" \
  "${resource_dir}/android/open-dex-agent.jar"
cp "${repository_dir}/android/companion/build/outputs/apk/debug/companion-debug.apk" \
  "${resource_dir}/android/companion.apk"
cp "${repository_dir}/apps/desktop/assets/fonts/OFL.txt" \
  "${resource_dir}/licenses/OFL-1.1.txt"
cp "${repository_dir}/LICENSE" "${repository_dir}/NOTICE" "${bundle_dir}/"

codesign --force --deep --sign "${CODESIGN_IDENTITY:--}" "${app_dir}"
(
  cd "${bundle_dir}"
  find . -type f ! -name SHA256SUMS -print0 \
    | sort -z \
    | xargs -0 shasum -a 256 >SHA256SUMS
)

mkdir -p "${dist_dir}"
tar -C "${stage_dir}" -czf "${archive_path}" open-android-dex
echo "Created ${archive_path}"
