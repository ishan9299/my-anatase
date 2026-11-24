FROM i.anatase.org/anatase:stable

# Do your thing...
# Install btop
# RUN dnf -y install btop

# Install coolercontrol
# # For COPRs specify fedora-* as dnf will try to look for an anatase COPR
# RUN . /etc/os-release && \
#     dnf -y copr enable codifryed/CoolerControl "fedora-${VERSION_ID}-$(arch)" && \
#     dnf -y install coolercontrol && \
#     systemctl enable coolercontrold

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
    virglrenderer

RUN systemctl enable libvirtd
RUN restorecon -RFv /var/lib/libvirt
RUN restorecon -RFv /var/log/libvirt

COPY files/ /

# Cleanup (leave this here)
RUN rm -rf /var && \
    mkdir -p /var/tmp
