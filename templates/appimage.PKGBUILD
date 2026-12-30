pkgname=@NAME@
pkgver=@VERSION@
pkgrel=1
pkgdesc="@DESC@"
arch=('x86_64')
url="@URL@"
license=('@LICENSE@')
@DEPENDS@
provides=("${pkgname}")
conflicts=("${pkgname}")
options=(!strip !debug)

source=("${pkgname}-${pkgver}@EXT@::@SOURCE@")
sha256sums=('@SHA256@')

prepare() {
  # Runs the vendor file only to unpack it
  chmod +x "${pkgname}-${pkgver}.AppImage"
  ./"${pkgname}-${pkgver}.AppImage" --appimage-extract > /dev/null
}

package() {
  install -d "${pkgdir}/opt" "${pkgdir}/usr/bin"
  cp -a squashfs-root "${pkgdir}/opt/${pkgname}"
  chmod -R u=rwX,go=rX "${pkgdir}/opt/${pkgname}"
  ln -s "/opt/${pkgname}/AppRun" "${pkgdir}/usr/bin/${pkgname}"

  # TODO: install the .desktop file and the icon from squashfs-root
}
