#!/usr/bin/env blarg

targets=(
  libvirtd-enabled
  libvirt-group-configured
  scratch/main
  docker/main
  proxy/main
  halloumi/main
)

depends_on "${targets[@]}"
