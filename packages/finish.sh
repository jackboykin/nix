# what was installed becomes the package. All of it belongs in /usr, or it is not ours to give
cd /build/out
if [ -n "$(find . ! -type d ! -path './usr/*')" ]; then echo "outside of /usr:"; find . ! -type d ! -path './usr/*'; exit 1; fi
cd usr
for d in lib64 sbin; do if [ -d $d ] && [ ! -L $d ]; then t=lib; [ $d = sbin ] && t=bin; mkdir -p $t; mv $d/* $t/; rmdir $d; fi; done
rm -rf share/info share/doc share/gtk-doc share/locale
find . -name '*.la' -exec rm {} +
for a in lib/*.a; do [ ! -e "${a%.a}.so" ] || rm "$a"; done
find bin lib libexec -type f 2>/dev/null | while read -r f; do
  if [ "$(head -c 4 "$f" | od -An -tx1 | tr -d ' ')" = 7f454c46 ]; then case $f in *.o | *.ko) ;; *) llvm-strip --strip-unneeded "$f" ;; esac; fi
done
mkdir "$out"
cp -a . "$out"
