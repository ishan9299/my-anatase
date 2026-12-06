# =====================================================================
# Stage 1: Builder (Throwaway environment for compiling)
# =====================================================================
FROM i.anatase.org/base:stable AS builder

# Allow DNF to resolve -devel versions freely in this throwaway stage
RUN dnf5 -y install \
    clang gcc make cmake ninja-build meson just git \
    # Hyprland & ecosystem build deps
    cairo-devel mesa-libEGL-devel mesa-libgbm-devel mesa-libGL-devel \
    mesa-libGLES-devel libdrm-devel libinput-devel libseat-devel \
    systemd-devel pango-devel pixman-devel vulkan-headers \
    wayland-devel wayland-protocols-devel wayland-utils \
    libxcb-devel xcb-util-wm-devel xcb-util-renderutil-devel \
    libxkbcommon-devel xcb-util-errors-devel glslang-devel libheif-devel \
    tomlplusplus-devel pugixml-devel libjpeg-turbo-devel file-devel \
    hwdata-devel libzip-devel giflib-devel iniparser-devel abseil-cpp-devel \
    libuuid-devel libXcursor-devel libeis-devel re2-devel muParser-devel \
    libcanberra-devel readline-devel lua lua-devel libnotify-devel \
    # Luciole & Noctalia build deps
    libglvnd-devel glib2-devel freetype-devel fontconfig-devel \
    harfbuzz-devel gdk-pixbuf2-devel librsvg2-devel libpng-devel \
    libarchive-devel xz-devel libacl-devel stb_image_resize2-devel \
    libEGL-devel libsecret-devel libsodium-devel pipewire-devel \
    wireplumber-devel pam-devel polkit-devel libcurl-devel \
    libwebp-devel libjxl-devel libsndfile-devel libqalculate-devel \
    libxml2-devel md4c-devel libical-devel json-devel \
    stb_image_write-devel jemalloc-devel wlroots-devel sdbus-cpp-devel \
    && dnf5 clean all

WORKDIR /src
RUN mkdir -p /out

# 1. Build Hyprland stack in strict dependency order
# Note: Installing to /usr inside builder so downstream repos find headers/libs,
# AND installing to /out so we can cleanly copy only compiled artifacts later.
RUN set -e; \
    for repo in \
        hyprland-protocols \
        hyprwayland-scanner \
        hyprutils \
        hyprgraphics \
        hyprlang \
        hyprcursor \
        aquamarine \
        hyprtoolkit \
        xdg-desktop-portal-hyprland \
        hyprwire \
        hyprland \
        hyprland-guiutils \
        hyprscreenshot; \
    do \
        git clone --depth=1 \
        --recurse-submodules \
        --shallow-submodules \
        "https://github.com/hyprwm/${repo}.git" && \
        cmake -S "${repo}" -B "${repo}/build" \
            -DCMAKE_INSTALL_PREFIX=/usr \
            -DCMAKE_BUILD_TYPE=Release && \
        cmake --build "${repo}/build" -j"$(nproc)" && \
        cmake --install "${repo}/build" && \
        DESTDIR=/out cmake --install "${repo}/build"; \
    done

# 2. Build Luciole
RUN git clone --depth=1 https://github.com/noctalia-dev/luciole.git && \
    cd luciole && \
    just build release && \
    DESTDIR=/out just install release

# 3. Build Noctalia
RUN git clone --depth=1 https://github.com/noctalia-dev/noctalia --branch main && \
    cd noctalia && \
    just configure release && \
    just build release && \
    DESTDIR=/out just install release

# 4. Build Noctalia Greeter
RUN git clone --depth=1 https://github.com/noctalia-dev/noctalia-greeter && \
    cd noctalia-greeter && \
    meson setup build-release --prefix=/usr --buildtype=release && \
    just build-release && \
    DESTDIR=/out meson install -C build-release


# =====================================================================
# Stage 2: Final Bootc Image (Clean runtime, no Mesa downgrades)
# =====================================================================
FROM i.anatase.org/base:stable

# Install ONLY runtime packages (skips already-installed ludos Mesa & Xwayland)
RUN dnf5 -y install --setopt=allow_downgrade=False \
    wl-clipboard stow ripgrep fd-find tree-sitter-cli @virtualization \
    xdg-desktop-portal-gtk xwayland-satellite xwaylandvideobridge \
    brightnessctl playerctl oo7-daemon oo7-portal pam_oo7 greetd \
    android-tools adw-gtk3-theme shared-mime-info glycin-loaders \
    gsettings-desktop-schemas dconf adwaita-icon-theme \
    gvfs gvfs-afc gvfs-fuse gvfs-gphoto2 gvfs-mtp gvfs-smb \
    udiskie glib-networking ffmpeg ffmpegthumbnailer poppler-utils \
    7zip xdg-terminal-exec tomlplusplus libzip muParser libqalculate \
    md4c libical && \
    dnf5 clean all

# Copy compiled binaries, libraries, and data from the builder stage
COPY --from=builder /out/usr /usr

# Apply Noctalia Greeter system appearance now that binaries and greetd exist
RUN noctalia-greeter-apply-appearance --setup-system

COPY files/ /

RUN systemctl --global enable oo7-daemon.service || true && \
    systemctl enable greetd.service libvirtd && \
    systemctl set-default graphical.target

RUN install -d /etc/sysctl.d && \
    printf '%s\n' 'net.ipv4.ip_forward = 1' > /etc/sysctl.d/99-libvirt-forward.conf

RUN systemctl enable \
    virtqemud.service virtqemud.socket virtqemud-ro.socket virtqemud-admin.socket \
    virtnetworkd.service virtnetworkd.socket virtnetworkd-ro.socket virtnetworkd-admin.socket \
    virtstoraged.socket virtstoraged-ro.socket virtstoraged-admin.socket \
    virtsecretd.socket virtsecretd-ro.socket virtsecretd-admin.socket \
    virtnodedevd.socket virtnodedevd-ro.socket virtnodedevd-admin.socket \
    virtnwfilterd.socket virtnwfilterd-ro.socket virtnwfilterd-admin.socket

# Cleanup required for bootc-style images
RUN rm -rf /var && mkdir -p /var/tmp
