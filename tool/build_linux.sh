#!/usr/bin/env bash
set -euo pipefail

repository_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
flutter_bin="${FLUTTER_BIN:-flutter}"
gradle_bin="${GRADLE_BIN:-${repository_dir}/android/gradlew}"
scrcpy_dir="${SCRCPY_DIR:-${repository_dir}/../open-android-dex-tools/scrcpy-v4.1}"
version="${OPEN_DEX_VERSION:-0.1.0-dev}"
dist_dir="${repository_dir}/dist"
archive_path="${dist_dir}/open-android-dex-linux-x64-${version}.tar.gz"

if [[ ! -x "${scrcpy_dir}/scrcpy" || ! -f "${scrcpy_dir}/scrcpy-server" ]]; then
  echo "SCRCPY_DIR must contain the scrcpy executable and scrcpy-server." >&2
  exit 2
fi

"${gradle_bin}" -p "${repository_dir}/android" \
  agentJar :companion:assembleDebug test --no-daemon
(
  cd "${repository_dir}/apps/desktop"
  "${flutter_bin}" pub get
  # --no-tree-shake-icons: tree-shaking produced garbled Material icon glyphs
  # on this build (wrong codepoints); ship the full icon font.
  "${flutter_bin}" build linux --release --no-tree-shake-icons
)

stage_dir="$(mktemp -d)"
trap 'rm -rf -- "${stage_dir}"' EXIT
bundle_dir="${stage_dir}/open-android-dex"
mkdir -p \
  "${bundle_dir}/resources/android" \
  "${bundle_dir}/resources/licenses" \
  "${bundle_dir}/resources/scrcpy"
cp -a "${repository_dir}/apps/desktop/build/linux/x64/release/bundle/." "${bundle_dir}/"
cp "${repository_dir}/android/agent/build/outputs/open-dex-agent.jar" \
  "${bundle_dir}/resources/android/open-dex-agent.jar"
cp "${repository_dir}/android/companion/build/outputs/apk/debug/companion-debug.apk" \
  "${bundle_dir}/resources/android/companion.apk"
cp -a "${scrcpy_dir}/." "${bundle_dir}/resources/scrcpy/"
cp "${repository_dir}/apps/desktop/assets/fonts/OFL.txt" \
  "${bundle_dir}/resources/licenses/OFL-1.1.txt"
cp "${repository_dir}/LICENSE" "${repository_dir}/NOTICE" "${bundle_dir}/"
(
  cd "${bundle_dir}"
  find . -type f ! -name SHA256SUMS -print0 \
    | sort -z \
    | xargs -0 sha256sum >SHA256SUMS
)

mkdir -p "${dist_dir}"
tar -C "${stage_dir}" -czf "${archive_path}" open-android-dex
echo "Created ${archive_path}"
