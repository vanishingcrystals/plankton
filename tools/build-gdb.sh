#!/bin/sh
# build-gdb.sh WORKDIR - the gdb.exe in gdb\, cross-built on Linux
# (win64, no Python, GMP and MPFR linked in statically)
set -e
T=x86_64-w64-mingw32
mkdir -p "$1" && cd "$1"   # a work folder
P=$PWD/prefix
dl() { [ -f "$2" ] || curl -sSL -m 600 -o "$2" "$1"; }
dl https://ftp.gnu.org/gnu/gmp/gmp-6.3.0.tar.xz gmp.tar.xz
dl https://ftp.gnu.org/gnu/mpfr/mpfr-4.2.2.tar.xz mpfr.tar.xz
dl https://ftp.gnu.org/gnu/gdb/gdb-16.3.tar.xz gdb.tar.xz
export CC=$T-gcc-posix CXX=$T-g++-posix
for p in gmp mpfr gdb; do [ -d $p-src ] || { mkdir $p-src; tar -xf $p.tar.xz -C $p-src --strip-components=1; }; done
if [ ! -f $P/lib/libgmp.a ]; then
  (cd gmp-src && ./configure --host=$T --prefix=$P --disable-shared --enable-static >/dev/null && make -j2 >/dev/null && make install >/dev/null)
fi
echo gmp ok
if [ ! -f $P/lib/libmpfr.a ]; then
  (cd mpfr-src && ./configure --host=$T --prefix=$P --disable-shared --enable-static --with-gmp=$P >/dev/null && make -j2 >/dev/null && make install >/dev/null)
fi
echo mpfr ok
mkdir -p gdb-build && cd gdb-build
../gdb-src/configure --host=$T --target=$T --prefix=/plankton/gdb \
  --with-gmp=$P --with-mpfr=$P --without-expat \
  --without-python --without-guile --disable-tui --disable-sim --disable-gdbserver \
  --disable-nls --disable-werror --disable-source-highlight --without-debuginfod \
  --without-lzma --without-zstd --without-babeltrace --without-intel-pt --without-xxhash \
  LDFLAGS="-static -static-libgcc -static-libstdc++ -s" >/dev/null
echo configured
make -j2 all-gdb >../make.log 2>&1
echo GDB BUILD OK
