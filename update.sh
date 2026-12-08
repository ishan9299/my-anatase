#!/usr/bin/env bash
set -euo pipefail

# Make sure we run as sudo.
# Bootc needs sudo to deploy the new image.
if (( UID != 0 )); then
    exec sudo -- "$0" "$@"
fi

cd "$(dirname "$0")"
image="localhost/my-anatase:latest"
podman build --network=host --pull=always --file Hyprland.Containerfile --tag "$image" .
bootc switch --transport containers-storage "$image"
bootc update
podman run --rm -it my-anatase:test bash -c "
  ls -la /usr/bin/Hyprland /usr/bin/noctalia* /etc/greetd/config.toml &&
  systemctl is-enabled greetd.service libvirtd virtqemud.socket
"
