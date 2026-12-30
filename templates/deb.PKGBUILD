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

package() {
  bsdtar -xf data.tar.* -C "${pkgdir}/"
}
