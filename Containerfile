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

# 2. Enable IP forwarding persistently
RUN mkdir -p /etc/sysctl.d && \
    echo "net.ipv4.ip_forward = 1" > /etc/sysctl.d/99-libvirt-forward.conf && \
    echo "net.ipv6.conf.all.forwarding = 1" >> /etc/sysctl.d/99-libvirt-forward.conf

# 3. Pre-configure UFW rules for the default libvirt network (virbr0)
#    These survive first boot
RUN mkdir -p /etc/ufw && \
    cat >> /etc/ufw/before.rules << 'EOF'

# === libvirt / QEMU NAT (virbr0) support ===
# Allow DHCP + DNS from guests to host
-A ufw-before-input -i virbr0 -p udp --dport 53 -j ACCEPT
-A ufw-before-input -i virbr0 -p tcp --dport 53 -j ACCEPT
-A ufw-before-input -i virbr0 -p udp --dport 67 -j ACCEPT

# Allow all traffic to/from the virtual bridge
-A ufw-before-forward -i virbr0 -j ACCEPT
-A ufw-before-forward -o virbr0 -j ACCEPT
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
