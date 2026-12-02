# create a dedicated incus network for a VM
# [tag:vm/networks-created]
# see [ref:vm/networking-strategy]

depends_on vm/incus-initialized vm/network-acl-created

VM_NAME="${VM_NAME:?must specify vm name at least}"
NETWORK_NAME="${VM_NAME}br0"

satisfied_if() {
  ipv4="$(incus network get "${NETWORK_NAME}" ipv4.address)" || return 1
  [ -n "${ipv4}" ] || return 1
  ipv6="$(incus network get "${NETWORK_NAME}" ipv6.address)" || return 1
  [ "${ipv6}" = "none" ] || return 1
}

apply() {
  incus network create "${NETWORK_NAME}" ipv4.address=auto ipv6.address=none \
    || incus network set "${NETWORK_NAME}" ipv6.address=none
}
