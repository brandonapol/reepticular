#!/usr/bin/env bash
set -euo pipefail

readonly LOGIN_USER="${REEPTICULAR_LOGIN_USER:-reep}"
readonly HOST_PREFIX="${REEPTICULAR_HOSTNAME:-reepticular}"

usage() {
	printf 'usage: sudo %s <base image (.img or .img.xz)> <output dir>\n' "$0" >&2
	exit 2
}

die() {
	printf 'provision-unit: %s\n' "$*" >&2
	exit 1
}

random_password() {
	openssl rand -base64 96 | LC_ALL=C tr -dc 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789' | cut -c1-16
}

random_suffix() {
	od -An -N2 -tx1 /dev/urandom | tr -d ' \n'
}

copy_image() {
	local src="$1" dst="$2"
	case "${src}" in
		*.xz) xz -dc "${src}" > "${dst}" ;;
		*) cp --sparse=always "${src}" "${dst}" ;;
	esac
}

root_partition() {
	local loop="$1"
	lsblk -lnpo NAME,FSTYPE "${loop}" | awk '$2 == "ext4" || $2 == "btrfs" { p = $1 } END { print p }'
}

set_shadow_password() {
	local root="$1" user="$2" hash="$3"
	awk -F: -v OFS=: -v u="${user}" -v h="${hash}" '$1 == u { $2 = h; $3 = 0 } { print }' \
		"${root}/etc/shadow" > "${root}/etc/shadow.new"
	chmod --reference="${root}/etc/shadow" "${root}/etc/shadow.new"
	chown --reference="${root}/etc/shadow" "${root}/etc/shadow.new"
	mv -f "${root}/etc/shadow.new" "${root}/etc/shadow"
	grep -q "^${user}:" "${root}/etc/shadow" || die "user ${user} not found in image"
}

set_hostname() {
	local root="$1" name="$2"
	printf '%s\n' "${name}" > "${root}/etc/hostname"
	sed -i "s/^127\.0\.1\.1[[:space:]].*/127.0.1.1\t${name}/" "${root}/etc/hosts"
}

scrub_identity() {
	local root="$1"
	rm -f "${root}"/etc/ssh/ssh_host_*
	truncate -s 0 "${root}/etc/machine-id"
	rm -rf "${root}/var/lib/reticulum/rns" "${root}/var/lib/reticulum/lxmd"
}

main() {
	[[ $# -eq 2 ]] || usage
	[[ ${EUID} -eq 0 ]] || die "must run as root (needs loop devices)"
	local base="$1" outdir="$2"
	[[ -f "${base}" ]] || die "no such image: ${base}"

	local suffix name password hash out loop part mnt
	suffix="$(random_suffix)"
	name="${HOST_PREFIX}-${suffix}"
	password="$(random_password)"
	hash="$(openssl passwd -6 "${password}")"
	mkdir -p "${outdir}"
	out="${outdir}/${name}.img"
	mnt="$(mktemp -d)"

	copy_image "${base}" "${out}"
	loop="$(losetup --find --show --partscan "${out}")"
	trap 'umount -q "${mnt}" 2>/dev/null || true; losetup -d "${loop}" 2>/dev/null || true; rmdir "${mnt}" 2>/dev/null || true' EXIT
	udevadm settle 2> /dev/null || sleep 1
	part="$(root_partition "${loop}")"
	[[ -n "${part}" ]] || die "could not find a root partition in ${base}"
	mount "${part}" "${mnt}"

	set_shadow_password "${mnt}" "${LOGIN_USER}" "${hash}"
	set_hostname "${mnt}" "${name}"
	scrub_identity "${mnt}"
	sync

	printf '%s,%s,%s,%s\n' "$(date -u +%FT%TZ)" "${name}" "${LOGIN_USER}" "${password}" >> "${outdir}/units.csv"
	chmod 600 "${outdir}/units.csv"
	printf 'image:    %s\nhostname: %s.local\nuser:     %s\npassword: %s  (must be changed at first login)\n' \
		"${out}" "${name}" "${LOGIN_USER}" "${password}"
}

main "$@"
