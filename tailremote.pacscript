pkgname="tailremote"
pkgver="2.2.0+kde3"
pkgdesc="Zero-client remote desktop host for Wayland over Tailscale"
url="https://github.com/vitkin/tailremote"
arch=("amd64" "arm64")
license=("AGPL-3.0-only")
maintainer=("vitkin <vitkin@users.noreply.github.com>")
repology=("project: ${pkgname}")

# The build downloads the pinned Mbed TLS 3.6.4 tarball inside build()
external_connection=true

source=(
  "@${pkgname}~${pkgver}::${url}/archive/refs/tags/v${pkgver}.tar.gz"
)
sha256sums=(
  "b28871e4805a48bba3149f3ea49a9a6d378f5684463f3b255da91f99b738ea81"
)

makedepends=(
  "cmake"
  "ninja-build"
  "gcc"
  "make"
  "pkg-config"
  "perl"
  "curl"
  "bzip2"
  "libwayland-dev"
  "libwayland-bin"
  "wayland-protocols"
  "libpipewire-0.3-dev"
  "libei-dev"
  "libxkbcommon-dev"
  "libsystemd-dev"
  "libcurl4-openssl-dev"
  "python3"
)

depends=(
  "libc6>=2.43"
  "libwayland-client0"
  "libpipewire-0.3-0t64"
  "libei1"
  "libxkbcommon0"
  "libsystemd0"
  "libcurl4t64"
  "wl-clipboard"
  "libva2"
  "libva-drm2"
)

optdepends=(
  "mesa-va-drivers: VA-API hardware encoding for AMD and Intel GPUs"
  "intel-media-va-driver: VA-API hardware encoding for Intel Gen8+ GPUs"
  "i965-va-driver: VA-API hardware encoding for older Intel GPUs"
  "nvidia-vaapi-driver: VA-API interop for NVIDIA GPUs"
  "tailscale: zero-config Tailnet HTTPS access"
  "xdg-desktop-portal: desktop portal for screen sharing on KDE/GNOME"
  "xdg-desktop-portal-kde: KDE Plasma portal backend"
  "libnotify-bin: desktop connection notifications"
)

prepare() {
  cd "${pkgname}~${pkgver}"
  # Patch the systemd unit so it autostarts on KDE Plasma / GNOME Wayland,
  # not only on Hyprland (hyprland-session.target does not exist there).
  sed -i 's/^WantedBy=.*/WantedBy=graphical-session.target/' \
    linux/packaging/tailremote-host.service
  sed -i 's/^Description=.*/Description=TailRemote Native Linux Host/' \
    linux/packaging/tailremote-host.service
}

build() {
  cd "${pkgname}~${pkgver}"
  # Builds/installs the pinned minimal Mbed TLS into tailrtc/.deps/mbedtls-min
  ./tailrtc/scripts/build_mbedtls_min.sh
  cmake -S linux -B linux/build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DTAILREMOTE_VERSION="${pkgver}"
  cmake --build linux/build --parallel "${NCPU}"
}

check() {
  cd "${pkgname}~${pkgver}"
  ctest --test-dir linux/build --output-on-failure
}

package() {
  cd "${pkgname}~${pkgver}"

  install -Dm755 "linux/build/tailremote" "${pkgdir}/usr/bin/${pkgname}"

  install -Dm644 "linux/packaging/tailremote-host.service" \
    "${pkgdir}/usr/lib/systemd/user/tailremote-host.service"

  install -Dm644 "linux/packaging/tailremote.desktop" \
    "${pkgdir}/usr/share/applications/tailremote.desktop"

  if [[ -d "web" ]]; then
    install -dm755 "${pkgdir}/usr/share/tailremote/web"
    cp -a "web/." "${pkgdir}/usr/share/tailremote/web/"
    if [[ -f "web/icon.svg" ]]; then
      install -Dm644 "web/icon.svg" \
        "${pkgdir}/usr/share/icons/hicolor/scalable/apps/tailremote.svg"
    fi
    if [[ -f "web/icon-180.png" ]]; then
      install -Dm644 "web/icon-180.png" \
        "${pkgdir}/usr/share/icons/hicolor/180x180/apps/tailremote.png"
    fi
  fi

  install -Dm644 "LICENSE" "${pkgdir}/usr/share/licenses/${pkgname}/LICENSE"
  install -Dm644 "README.md" "${pkgdir}/usr/share/doc/${pkgname}/README.md"
}

post_install() {
  echo "TailRemote has been installed."
  echo
  echo "Enable the host service for your desktop session:"
  echo "  systemctl --user enable --now tailremote-host.service"
  echo
  echo "Tailscale integration:"
  echo "  sudo tailscale set --operator=\$USER"
  echo
  echo "Hardware encoding (VA-API) needs a driver, for example:"
  echo "  Intel: sudo apt install intel-media-va-driver"
  echo "  AMD:   sudo apt install mesa-va-drivers"
  echo
  echo "Check the detected encoder with: tailremote status"
  echo
  echo "This KDE build captures via the xdg-desktop-portal ScreenCast API:"
  echo "the first viewer connection shows the Plasma screen-sharing dialog,"
  echo "pick the screen to share there. Later connections reuse the saved"
  echo "restore token and connect without prompting. Virtual displays use a"
  echo "long-lived portal VIRTUAL session (fixed 1920x1080 by KWin)."
}

pre_remove() {
  # Stop and disable the desktop-session host service before its binary
  # disappears. dpkg maintainer scripts run as root, and apt/sudo usually clear
  # SUDO_USER, so locate the desktop user via the active user manager runtime
  # dirs instead of guessing from the environment.
  local runtime uid user
  for runtime in /run/user/[0-9]*; do
    [[ -d "${runtime}" && -S "${runtime}/bus" ]] || continue
    uid="${runtime##*/}"
    user="$(getent passwd "${uid}" | cut -d: -f1 || true)"
    [[ -n "${user}" && "${user}" != "root" ]] || continue
    runuser -u "${user}" -- env \
      XDG_RUNTIME_DIR="${runtime}" \
      DBUS_SESSION_BUS_ADDRESS="unix:path=${runtime}/bus" \
      systemctl --user disable --now tailremote-host.service \
      >/dev/null 2>&1 || true
  done
}

post_remove() {
  echo "TailRemote has been removed."
  echo
  echo "If the host service was running in a desktop session that was not"
  echo "active during removal, stop it with:"
  echo "  systemctl --user disable --now tailremote-host.service"
  echo
  echo "Dependencies that were pulled in for hardware encoding or Tailscale"
  echo "(for example tailscale, intel-media-va-driver, nvidia-vaapi-driver)"
  echo "are not removed automatically. Remove them manually if unneeded."
}
