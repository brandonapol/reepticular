#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly ROOT
readonly EXT="${ROOT}/image/userpatches/extensions/reepticular-image"
readonly RENDER="${EXT}/overlay/usr/local/libexec/reepticular/render-config"
WORK="$(mktemp -d)"
readonly WORK
trap 'rm -rf "${WORK}"' EXIT

export REEPTICULAR_ETC_DIR="${WORK}/etc"
export REEPTICULAR_STATE_DIR="${WORK}/state"

failures=0

fresh() {
	rm -rf "${REEPTICULAR_ETC_DIR}"
	cp -a "${EXT}/overlay/etc/reepticular" "${REEPTICULAR_ETC_DIR}"
	touch "${WORK}/fake-radio"
	sed -i "s|^LORA_PORT=.*|LORA_PORT=${WORK}/fake-radio|" "${REEPTICULAR_ETC_DIR}/lora.conf"
}

setting() {
	sed -i "s|^$1=.*|$1=$2|" "${REEPTICULAR_ETC_DIR}/lora.conf"
}

lora() {
	bash "${RENDER}" print-lora 2> "${WORK}/stderr"
}

check() {
	local name="$1" ok="$2"
	if [[ "${ok}" == "yes" ]]; then
		printf 'ok    %s\n' "${name}"
	else
		printf 'FAIL  %s\n' "${name}"
		failures=$((failures + 1))
	fi
}

has() {
	grep -qF -- "$1" <<< "$2" && echo yes || echo no
}

lacks() {
	grep -qF -- "$1" <<< "$2" && echo no || echo yes
}

fresh
out="$(lora)"
check "no region keeps the radio off" "$(lacks RNodeInterface "${out}")"
check "no region explains itself" "$(has 'LORA_REGION is not set' "$(cat "${WORK}/stderr")")"

fresh
setting LORA_REGION us915
out="$(lora)"
check "us915 enables the radio" "$(has 'type = RNodeInterface' "${out}")"
check "us915 frequency" "$(has 'frequency = 914875000' "${out}")"
check "us915 has no airtime cap" "$(lacks airtime_limit "${out}")"

fresh
setting LORA_REGION eu868
out="$(lora)"
check "eu868 1% duty cycle" "$(has 'airtime_limit_long = 1' "${out}")"
check "eu868 14 dBm" "$(has 'txpower = 14' "${out}")"

fresh
setting LORA_REGION eu868
setting LORA_TXPOWER 22
setting LORA_AIRTIME_LIMIT_LONG 50
out="$(lora)"
check "txpower clamped to region max" "$(has 'txpower = 14' "${out}")"
check "airtime clamped to region max" "$(has 'airtime_limit_long = 1' "${out}")"

fresh
setting LORA_REGION eu868
setting LORA_AIRTIME_LIMIT_LONG 0.5
out="$(lora)"
check "stricter airtime is kept" "$(has 'airtime_limit_long = 0.5' "${out}")"

fresh
setting LORA_REGION eu868
setting LORA_FREQUENCY 915000000
out="$(lora)"
check "out-of-band frequency refused" "$(lacks RNodeInterface "${out}")"

fresh
setting LORA_REGION eu869
setting LORA_BANDWIDTH 500000
out="$(lora)"
check "bandwidth spilling out of the sub-band refused" "$(lacks RNodeInterface "${out}")"

fresh
setting LORA_REGION ../../etc/passwd
out="$(lora)"
check "path traversal in region refused" "$(lacks RNodeInterface "${out}")"

fresh
setting LORA_REGION us915
setting LORA_PORT /dev/does-not-exist
out="$(lora)"
check "missing radio keeps the radio off" "$(lacks RNodeInterface "${out}")"

fresh
setting LORA_REGION us915
setting LORA_PORT tcp://rnode.local
out="$(lora)"
check "network radio accepted without a local device" "$(has 'port = tcp://rnode.local' "${out}")"

fresh
setting LORA_ENABLED no
setting LORA_REGION us915
out="$(lora)"
check "LORA_ENABLED=no keeps the radio off" "$(lacks RNodeInterface "${out}")"

fresh
bash "${RENDER}" set-region au915
check "set-region writes the region" "$(has 'LORA_REGION=au915' "$(cat "${REEPTICULAR_ETC_DIR}/lora.conf")")"
if bash "${RENDER}" set-region mars 2> /dev/null; then
	check "set-region rejects unknown region" no
else
	check "set-region rejects unknown region" yes
fi

fresh
check "regions are listed" "$(has 'eu869' "$(bash "${RENDER}" regions)")"

printf '\n%d failure(s)\n' "${failures}"
((failures == 0))
