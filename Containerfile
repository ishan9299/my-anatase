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
        python \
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

# Cleanup (leave this here – required for bootc-style images)
RUN rm -rf /var && \
    mkdir -p /var/tmp
