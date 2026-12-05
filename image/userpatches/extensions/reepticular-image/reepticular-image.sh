#!/usr/bin/env bash

function reepticular__q() {
	printf '%q' "$1"
}

function extension_prepare_config__100_reepticular_defaults() {
	: "${REEPTICULAR_HOSTNAME:=reepticular}"
	: "${REEPTICULAR_LOGIN_USER:=reep}"
	: "${REEPTICULAR_SERVICE_USER:=reticulum}"
	: "${REEPTICULAR_ENABLE_SSH:=yes}"
	: "${REEPTICULAR_AUTHORIZED_KEYS:=}"
	: "${REEPTICULAR_ENABLE_PROPAGATION:=yes}"
	: "${REEPTICULAR_LORA_REGION:=}"
	: "${REEPTICULAR_OPEN_PORTS:=22/tcp 4242/tcp 29716/udp 29717/udp 42671/udp 5353/udp}"

	declare -g REEPTICULAR_OVERLAY_DIR="${EXTENSION_DIR}/overlay"
	declare -g REEPTICULAR_REQUIREMENTS="${EXTENSION_DIR}/requirements.txt"
	declare -g REEPTICULAR_AUTHORIZED_KEYS_RESOLVED=""

	[[ -d "${REEPTICULAR_OVERLAY_DIR}" ]] || exit_with_error "Extension: ${EXTENSION}: missing overlay at ${REEPTICULAR_OVERLAY_DIR}"
	[[ -f "${REEPTICULAR_REQUIREMENTS}" ]] || exit_with_error "Extension: ${EXTENSION}: missing ${REEPTICULAR_REQUIREMENTS}"

	if [[ -n "${REEPTICULAR_LORA_REGION}" ]]; then
		[[ "${REEPTICULAR_LORA_REGION}" =~ ^[a-z0-9-]+$ && -f "${REEPTICULAR_OVERLAY_DIR}/etc/reepticular/regions/${REEPTICULAR_LORA_REGION}.conf" ]] ||
			exit_with_error "Extension: ${EXTENSION}: unknown REEPTICULAR_LORA_REGION '${REEPTICULAR_LORA_REGION}'"
	fi

	if [[ -n "${REEPTICULAR_AUTHORIZED_KEYS}" ]]; then
		REEPTICULAR_AUTHORIZED_KEYS_RESOLVED="$(realpath -e "${REEPTICULAR_AUTHORIZED_KEYS}" 2> /dev/null || realpath -e "${SRC}/${REEPTICULAR_AUTHORIZED_KEYS}" 2> /dev/null)" ||
			exit_with_error "Extension: ${EXTENSION}: authorized keys file '${REEPTICULAR_AUTHORIZED_KEYS}' not found"
	fi
}

function extension_prepare_config__200_reepticular_packages() {
	EXTRA_IMAGE_SUFFIXES+=("-reepticular")
	add_packages_to_image python3 python3-venv python3-pip avahi-daemon ufw sudo openssh-server openssl
}

function pre_customize_image__500_reepticular_payload() {
	display_alert "Extension: ${EXTENSION}" "copying overlay and requirements" "info"
	run_host_command_logged cp -a "${REEPTICULAR_OVERLAY_DIR}/." "${SDCARD}/"
	run_host_command_logged install -Dm644 "${REEPTICULAR_REQUIREMENTS}" "${SDCARD}/opt/reepticular/requirements.txt"
	run_host_command_logged chmod 755 "${SDCARD}/usr/local/bin/reep" "${SDCARD}/usr/local/libexec/reepticular/render-config"
	if [[ -n "${REEPTICULAR_LORA_REGION}" ]]; then
		run_host_command_logged sed -i "s/^LORA_REGION=.*/LORA_REGION=${REEPTICULAR_LORA_REGION}/" "${SDCARD}/etc/reepticular/lora.conf"
	fi
}

function post_customize_image__500_reepticular_provision() {
	local svc login host
	svc="$(reepticular__q "${REEPTICULAR_SERVICE_USER}")"
	login="$(reepticular__q "${REEPTICULAR_LOGIN_USER}")"
	host="${REEPTICULAR_HOSTNAME}"

	display_alert "Extension: ${EXTENSION}" "provisioning reticulum appliance" "info"

	chroot_sdcard "getent group ${svc} >/dev/null || groupadd --system ${svc}"
	chroot_sdcard "id -u ${svc} >/dev/null 2>&1 || useradd --system --home-dir /var/lib/reticulum --shell /usr/sbin/nologin --gid ${svc} --groups dialout ${svc}"
	chroot_sdcard "install -d -o ${svc} -g ${svc} -m 750 /var/lib/reticulum"

	chroot_sdcard "id -u ${login} >/dev/null 2>&1 || useradd --create-home --shell /bin/bash --groups sudo,dialout,${svc} ${login}"
	chroot_sdcard "passwd -l ${login}"
	chroot_sdcard "passwd -l root"

	if [[ -n "${REEPTICULAR_AUTHORIZED_KEYS_RESOLVED}" ]]; then
		run_host_command_logged install -d -m 700 "${SDCARD}/home/${REEPTICULAR_LOGIN_USER}/.ssh"
		run_host_command_logged install -m 600 "${REEPTICULAR_AUTHORIZED_KEYS_RESOLVED}" "${SDCARD}/home/${REEPTICULAR_LOGIN_USER}/.ssh/authorized_keys"
		chroot_sdcard "chown -R ${login}:${login} /home/${login}/.ssh"
	fi

	chroot_sdcard "python3 -m venv /opt/reepticular/venv"
	chroot_sdcard "/opt/reepticular/venv/bin/pip install --no-cache-dir --upgrade pip"
	chroot_sdcard "/opt/reepticular/venv/bin/pip install --no-cache-dir -r /opt/reepticular/requirements.txt"

	printf '%s\n' "${host}" > "${SDCARD}/etc/hostname"
	run_host_command_logged sed -i '/^127\.0\.1\.1[[:space:]]/d' "${SDCARD}/etc/hosts"
	printf '127.0.1.1\t%s\n' "${host}" >> "${SDCARD}/etc/hosts"

	run_host_command_logged rm -f "${SDCARD}"/etc/ssh/ssh_host_*
	run_host_command_logged truncate -s 0 "${SDCARD}/etc/machine-id"
	chroot_sdcard "systemctl --no-reload enable reepticular-firstboot.service rnsd.service avahi-daemon.service"
	if [[ "${REEPTICULAR_ENABLE_PROPAGATION}" == "yes" ]]; then
		chroot_sdcard "systemctl --no-reload enable lxmd.service"
	fi

	if [[ "${REEPTICULAR_ENABLE_SSH}" == "yes" ]]; then
		chroot_sdcard "systemctl --no-reload enable ssh.service"
	else
		chroot_sdcard "systemctl --no-reload disable ssh.service ssh.socket >/dev/null 2>&1 || true"
	fi

	chroot_sdcard "ufw --force reset"
	chroot_sdcard "ufw default deny incoming"
	chroot_sdcard "ufw default allow outgoing"
	local port
	for port in ${REEPTICULAR_OPEN_PORTS}; do
		if [[ "${port}" == "22/tcp" && "${REEPTICULAR_ENABLE_SSH}" != "yes" ]]; then
			continue
		fi
		chroot_sdcard "ufw allow $(reepticular__q "${port}")"
	done
	chroot_sdcard "ufw --force enable"

	run_host_command_logged rm -f "${SDCARD}/etc/profile.d/armbian-check-first-login.sh"
	run_host_command_logged rm -f "${SDCARD}/root/.not_logged_in_yet"
}
