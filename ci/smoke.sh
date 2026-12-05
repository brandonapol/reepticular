#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
readonly EXT="${ROOT}/image/userpatches/extensions/reepticular-image"
WORK="$(mktemp -d)"
readonly WORK

cleanup() {
	local -a pids
	mapfile -t pids < <(jobs -p)
	(( ${#pids[@]} == 0 )) || kill "${pids[@]}" 2>/dev/null || true
	wait 2>/dev/null || true
	rm -rf "${WORK}"
}
trap cleanup EXIT

python3 -m venv "${WORK}/venv"
"${WORK}/venv/bin/pip" install --quiet -r "${EXT}/requirements.txt"

export REEPTICULAR_ETC_DIR="${WORK}/etc"
export REEPTICULAR_STATE_DIR="${WORK}/state"
REEPTICULAR_SERVICE_USER="$(id -un)"
export REEPTICULAR_SERVICE_USER
cp -a "${EXT}/overlay/etc/reepticular" "${REEPTICULAR_ETC_DIR}"

render="${EXT}/overlay/usr/local/libexec/reepticular/render-config"
bash "${render}" rns
bash "${render}" lxmd

"${WORK}/venv/bin/rnsd" --service --config "${WORK}/state/rns" &
sleep 6
"${WORK}/venv/bin/rnstatus" --config "${WORK}/state/rns" | tee "${WORK}/status"
grep -q 'TCPServerInterface\[LAN TCP Server' "${WORK}/status"

"${WORK}/venv/bin/lxmd" --service --config "${WORK}/state/lxmd" --rnsconfig "${WORK}/state/rns" &
sleep 10
grep -q 'Propagation Node started' "${WORK}/state/lxmd/logfile"
echo "smoke ok"
