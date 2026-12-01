FROM i.anatase.org/anatase:stable

# Install virtualization stack + useful tools
RUN . /etc/os-release && \
    dnf -y --setopt=install_weak_deps=False install \
        wl-clipboard \
        stow \
        ripgrep \
        fd-find \
        tree-sitter-cli \
        @virtualization \
        clang \
        gcc \
        make \
        cmake \
        ninja \
        qemu-kvm \
        libvirt \
        virt-manager \
        virglrenderer \
        iptables-nft \
        dnsmasq \
        ufw \
    && dnf clean all

RUN systemctl enable greetd.service && \
    systemctl set-default graphical.target

# Enable libvirtd
RUN systemctl enable libvirtd

# ------------------------------------------------------------------
# SELinux: fix labels for libvirt directories (must be before rm -rf /var)
# ------------------------------------------------------------------
RUN restorecon -RFv /var/lib/libvirt || true
RUN restorecon -RFv /var/log/libvirt || true
# Also cover the common config location
RUN restorecon -RFv /etc/libvirt || true

# ------------------------------------------------------------------
# IP forwarding
# ------------------------------------------------------------------
RUN install -d /etc/sysctl.d && \
    printf '%s\n' \
        'net.ipv4.ip_forward = 1' \
        > /etc/sysctl.d/99-libvirt-forward.conf

# ------------------------------------------------------------------
# Enable modular libvirt daemons
# ------------------------------------------------------------------

RUN systemctl enable \
    virtqemud.service \
    virtqemud.socket \
    virtqemud-ro.socket \
    virtqemud-admin.socket \
    virtnetworkd.service \
    virtnetworkd.socket \
    virtnetworkd-ro.socket \
    virtnetworkd-admin.socket \
    virtstoraged.socket \
    virtstoraged-ro.socket \
    virtstoraged-admin.socket \
    virtsecretd.socket \
    virtsecretd-ro.socket \
    virtsecretd-admin.socket \
    virtnodedevd.socket \
    virtnodedevd-ro.socket \
    virtnodedevd-admin.socket \
    virtnwfilterd.socket \
    virtnwfilterd-ro.socket \
    virtnwfilterd-admin.socket

# Cleanup (leave this here – required for bootc-style images)
RUN rm -rf /var && \
    mkdir -p /var/tmp
