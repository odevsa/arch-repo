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

build() {
  cd "@BINARY@"
  # TODO: build offline from the pinned source (add the tools to makedepends)
  make PREFIX=/usr
}

package() {
  cd "@BINARY@"
  make PREFIX=/usr DESTDIR="${pkgdir}" install
}
