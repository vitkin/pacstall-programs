pkgname="scrcpy"
pkgver="5.2"
pkgdesc="Display and control your Android device"
repology=("project: ${pkgname}")
url='https://github.com/Genymobile/scrcpy'
arch=("amd64" "arm64")
makedepends=("libavcodec-dev" "libavdevice-dev" "libavformat-dev" "libavutil-dev" "libdrm-dev" "libsdl3-dev" "libswresample-dev" "libusb-1.0-0-dev" "meson" "ninja-build")
depends=("adb" "ffmpeg" "libsdl3-0" "libusb-1.0-0")
replaces=("${pkgname}")
source=(
  "@${pkgname}~${pkgver}::https://github.com/Genymobile/${pkgname}/archive/refs/tags/v${pkgver}.tar.gz"
  "${pkgname}-server::https://github.com/Genymobile/${pkgname}/releases/download/v${pkgver}/${pkgname}-server-v${pkgver}"
)
sha256sums=(
  "c920f5d70b2eec242cf8f227e68ad01a8e75e2e7328ee579940d937986f2ff34"
  "24c077cb675b72adfa759e9d46a561585201a999fba172e196de85c71aae7e56"
)

prepare() {
  cd "${pkgname}~${pkgver}"
  meson setup build --buildtype=release --strip -Db_lto=true -Dprebuilt_server="${srcdir}/${pkgname}-server"
}

build() {
  cd "${pkgname}~${pkgver}"
  ninja -Cbuild -j"${NCPU}"
}

package() {
  cd "${pkgname}~${pkgver}"
  DESTDIR="${pkgdir}" ninja -Cbuild install
}
