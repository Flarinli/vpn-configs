#!/usr/bin/env bash
# Обновляет versions.env: закреплённые версии sing-box, xray и WinSW и sha256 их
# релизных архивов для {linux,darwin,windows}×{amd64,arm64}. install.sh ставит
# только то, что совпало с этими суммами.
#
#   tools/update-versions.sh                       # пересчитать суммы для текущих версий
#   tools/update-versions.sh 1.14.7 26.11.9 2.14.2 3.15 # сменить версии (sing-box, xray, WinSW, Python)
#   tools/update-versions.sh --check               # только сверить суммы (CI), код 1 при расхождении
# shellcheck source-path=SCRIPTDIR/..
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK=0
if [[ ${1:-} == --check ]]; then CHECK=1; shift; fi
. "$ROOT/versions.env"
SINGBOX_VERSION="${1:-$SINGBOX_VERSION}"
XRAY_VERSION="${2:-$XRAY_VERSION}"
WINSW_VERSION="${3:-$WINSW_VERSION}"
UV_PYTHON_VERSION="${4:-$UV_PYTHON_VERSION}"

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
  else shasum -a 256 "$1" | awk '{print $1}'; fi
}

# URL-ы и имена архивов — те же функции, что использует install.sh
. "$ROOT/lib/download.sh"

{
  echo "# Сгенерировано tools/update-versions.sh — не править вручную."
  echo "VPN_SPLIT_VERSION=$VPN_SPLIT_VERSION"
  echo "SINGBOX_VERSION=$SINGBOX_VERSION"
  echo "XRAY_VERSION=$XRAY_VERSION"
  echo "UV_PYTHON_VERSION=$UV_PYTHON_VERSION"
  echo "WINSW_VERSION=$WINSW_VERSION"
  url="$(winsw_url)"
  echo "  $url" >&2
  curl -fsSL --retry 3 -o "$WORK/winsw" "$url"
  echo "SHA256_winsw_windows_amd64=$(sha256_of "$WORK/winsw")"
  for tool in singbox xray; do
    for os in linux darwin windows; do
      for arch in amd64 arm64; do
        url=$("${tool}_url" "$os" "$arch")
        echo "  $url" >&2
        curl -fsSL --retry 3 -o "$WORK/pkg" "$url"
        echo "SHA256_${tool}_${os}_${arch}=$(sha256_of "$WORK/pkg")"
      done
    done
  done
} > "$WORK/versions.env"
if [[ $CHECK -eq 1 ]]; then
  diff -u "$ROOT/versions.env" "$WORK/versions.env" || { echo "versions.env не совпадает с релизами" >&2; exit 1; }
  echo "versions.env: все sha256 совпадают"
  exit 0
fi
mv "$WORK/versions.env" "$ROOT/versions.env"
cat "$ROOT/versions.env"
