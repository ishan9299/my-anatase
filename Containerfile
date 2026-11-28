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
# Make libvirt + UFW play nicely (the real fix for "VM has no internet")
# ------------------------------------------------------------------

# 1. Force libvirt to use the iptables backend (most reliable with UFW)
RUN mkdir -p /etc/libvirt && \
    cat > /etc/libvirt/network.conf << 'EOF'
# Prefer the classic iptables backend – works much better with UFW
firewall_backend = "iptables"
EOF

# Also add the high-level UFW interface rules (they become permanent)
RUN ufw allow in on virbr0 || true
RUN ufw allow out on virbr0 || true
RUN ufw route allow in on virbr0 || true
RUN ufw route allow out on virbr0 || true

# Optional: make the default network autostart (safe)
RUN systemctl enable libvirtd || true

# ------------------------------------------------------------------
# Your custom files
# ------------------------------------------------------------------
COPY files/ /

# Cleanup (leave this here – required for bootc-style images)
RUN rm -rf /var && \
    mkdir -p /var/tmp
