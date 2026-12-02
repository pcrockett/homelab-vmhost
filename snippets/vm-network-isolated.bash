# setup isolation ACLs for a VM network
# [tag:vm/networks-isolated]
# see [ref:vm/networking-strategy]

depends_on network-created

VM_NAME="${VM_NAME:?must specify vm name at least}"
NETWORK_NAME="${VM_NAME}br0"
ACL_NAME="network-isolation"

satisfied_if() {
  test "$(incus network get "${NETWORK_NAME}" security.acls)" == "${ACL_NAME}" \
    && test "$(incus network get "${NETWORK_NAME}" security.acls.default.ingress.action)" == "drop" \
    && test "$(incus network get "${NETWORK_NAME}" security.acls.default.egress.action)" == "drop"
}

apply() {
  incus network set "${NETWORK_NAME}" \
    "security.acls=${ACL_NAME}" \
    "security.acls.default.ingress.action=drop" \
    "security.acls.default.egress.action=drop"
}
