# provision a VM and all its infra
# [tag:snippet/arch-vm-provisioned]

VM_NAME="${VM_NAME:?must specify vm name at least}"
NETWORK_NAME="${VM_NAME}br0"
NETWORK_ACL_NAME="network-isolation"
CPU_COUNT="${CPU_COUNT:-2}"
MEMORY="${MEMORY:-2GiB}"
ROOT_DISK_SIZE="${ROOT_DISK_SIZE:-30GiB}"
INCUS_IMAGE="images:archlinux"
PACMAN_KEYRING_MARKER_FILE="/opt/pacman-keyring-initialized"
SUDOERS_FILE="/etc/sudoers.d/00_${USER}"
SUDOERS_RULE="${USER} ALL=(ALL) NOPASSWD: ALL"

depends_on vm/incus-initialized vm/network-acl-created

satisfied_if() {
  vm_network_is_created \
    && vm_network_is_isolated \
    && vm_exists \
    && vm_is_running \
    && vm_keyring_is_initialized \
    && vm_nonroot_user_exists \
    && vm_sudoers_are_configured \
    && vm_tailscale_is_installed \
    && vm_tailscale_is_provisioned
}

vm_network_is_created() {
  ipv4="$(incus network get "${NETWORK_NAME}" ipv4.address)" || return 1
  [ -n "${ipv4}" ] || return 1
  ipv6="$(incus network get "${NETWORK_NAME}" ipv6.address)" || return 1
  [ "${ipv6}" = "none" ] || return 1
}

vm_network_is_isolated() {
  test "$(incus network get "${NETWORK_NAME}" security.acls)" == "${NETWORK_ACL_NAME}" \
    && test "$(incus network get "${NETWORK_NAME}" security.acls.default.ingress.action)" == "drop" \
    && test "$(incus network get "${NETWORK_NAME}" security.acls.default.egress.action)" == "drop"
}

vm_exists() {
  incus info "${VM_NAME}" &>/dev/null
}

vm_is_running() {
  vm_run true &>/dev/null
}

vm_keyring_is_initialized() {
  vm_run test -f "${PACMAN_KEYRING_MARKER_FILE}"
}

vm_nonroot_user_exists() {
  vm_run id --user "${USER}" \
    && vm_run test -d "/home/${USER}"
}

vm_sudoers_are_configured() {
  vm_run grep --quiet --fixed-strings "${SUDOERS_RULE}" "${SUDOERS_FILE}"
}

vm_tailscale_is_installed() {
  vm_run pacman --query tailscale
}

vm_tailscale_is_provisioned() {
  vm_run tailscale status
}

apply() {
  if ! vm_network_is_created; then
    incus network create "${NETWORK_NAME}" ipv4.address=auto ipv6.address=none \
      || incus network set "${NETWORK_NAME}" ipv6.address=none
  fi

  if ! vm_network_is_isolated; then
    incus network set "${NETWORK_NAME}" \
      "security.acls=${NETWORK_ACL_NAME}" \
      "security.acls.default.ingress.action=drop" \
      "security.acls.default.egress.action=drop"
  fi

  if ! vm_exists; then
    incus create "${INCUS_IMAGE}" "${VM_NAME}" \
      --vm \
      --config limits.cpu="${CPU_COUNT}" \
      --config limits.memory="${MEMORY}" \
      --config security.secureboot=false \
      --device root,size="${ROOT_DISK_SIZE}" \
      --network "${NETWORK_NAME}"
  fi

  if ! vm_is_running; then
    incus start "${VM_NAME}"

    local state="waiting"
    for _ in $(seq 30); do
      sleep 1
      if vm_is_running; then
        state="up"
        break
      fi
    done

    test "${state}" == "up" || panic "${VM_NAME} startup timed out."
  fi

  if ! vm_keyring_is_initialized; then
    vm_run pacman -Sy --needed --noconfirm archlinux-keyring
    vm_run pacman-key --init
    vm_run pacman-key --populate archlinux
    vm_run touch "${PACMAN_KEYRING_MARKER_FILE}"
  fi

  if ! vm_nonroot_user_exists; then
    vm_run useradd --create-home "${USER}"
  fi

  if ! vm_sudoers_are_configured; then
    printf '%s\n' "${SUDOERS_RULE}" | vm_run tee "${SUDOERS_FILE}" >/dev/null
    vm_run chmod 0440 "${SUDOERS_FILE}"
    vm_run visudo --check --file "${SUDOERS_FILE}"
    # tee exits cleanly even if nothing comes through the incus stdin pipe, so
    # verify the rule actually landed
    vm_sudoers_are_configured || panic "Unable to configure sudoers for VM ${VM_NAME}"
  fi

  if ! vm_tailscale_is_installed; then
    vm_run pacman -Syu --needed --noconfirm tailscale
  fi

  if ! vm_tailscale_is_provisioned; then
    satisfy bitwarden/synced
    bw_load_item "machine.${VM_NAME}"
    TS_AUTH_KEY="$(bw_value tailscale.auth-key)"

    vm_run systemctl enable --now tailscaled.service
    vm_run tailscale up --ssh --accept-dns --auth-key="${TS_AUTH_KEY}"
  fi
}
