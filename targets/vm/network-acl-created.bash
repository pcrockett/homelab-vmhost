#!/usr/bin/env blarg
# see [ref:vm/networking-strategy]

ACL_NAME="network-isolation"
ACL_FILE="${REPO_CONFIG_DIR}/incus/network-isolation.yaml"

satisfied_if() {
  checkpoint_is_current "${ACL_FILE}"
}

apply() {
  # `create` and `edit` both read the rules from stdin; `edit` doubles as
  # the already-exists case
  incus network acl create "${ACL_NAME}" <"${ACL_FILE}" \
    || incus network acl edit "${ACL_NAME}" <"${ACL_FILE}"
  checkpoint_success
}
