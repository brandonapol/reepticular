#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly HERE
readonly ARMBIAN_REPO="${ARMBIAN_REPO:-https://github.com/armbian/build}"
readonly ARMBIAN_REF="${ARMBIAN_REF:-v26.5.1}"
readonly ARMBIAN_DIR="${ARMBIAN_DIR:-${HERE}/../build/armbian}"
readonly RELEASE="${RELEASE:-noble}"
readonly KERNEL_BRANCH="${KERNEL_BRANCH:-current}"

usage() {
	printf 'usage: %s <board> [extra compile.sh KEY=VALUE ...]\n' "$0" >&2
	printf 'boards: odroidm1s odroidc4 odroidn2 odroidm1 rpi4b (any Armbian BOARD works)\n' >&2
	exit 2
}

fetch_armbian() {
	if [[ -d "${ARMBIAN_DIR}/.git" ]]; then
		git -C "${ARMBIAN_DIR}" fetch --depth 1 origin "${ARMBIAN_REF}"
		git -C "${ARMBIAN_DIR}" checkout --force --quiet FETCH_HEAD
	else
		git clone --depth 1 --branch "${ARMBIAN_REF}" "${ARMBIAN_REPO}" "${ARMBIAN_DIR}"
	fi
}

sync_userpatches() {
	rm -rf "${ARMBIAN_DIR}/userpatches"
	cp -a "${HERE}/userpatches" "${ARMBIAN_DIR}/userpatches"
}

reepticular_params() {
	env | grep -E '^REEPTICULAR_[A-Z_]+=' || true
}

compile() {
	local board="$1"
	shift
	local -a params
	mapfile -t params < <(reepticular_params)
	cd "${ARMBIAN_DIR}"
	./compile.sh build \
		BOARD="${board}" \
		BRANCH="${KERNEL_BRANCH}" \
		RELEASE="${RELEASE}" \
		BUILD_MINIMAL=yes \
		BUILD_DESKTOP=no \
		KERNEL_CONFIGURE=no \
		COMPRESS_OUTPUTIMAGE=sha,xz \
		ENABLE_EXTENSIONS=reepticular-image \
		"${params[@]}" \
		"$@"
}

main() {
	[[ $# -ge 1 ]] || usage
	fetch_armbian
	sync_userpatches
	compile "$@"
	ls -1 "${ARMBIAN_DIR}/output/images/"
}

main "$@"
