# How a package is built
export room=$TMPDIR HOME=$TMPDIR
all() { for p in $near; do [ ! -d $p/$1 ] || printf %s: $p/$1; done; }
C_INCLUDE_PATH=$(all include) LIBRARY_PATH=$(all lib) PKG_CONFIG_PATH=$(all lib/pkgconfig)$(all share/pkgconfig) ACLOCAL_PATH=$(all share/aclocal)
PYTHONPATH=$(all lib/python-release/lib/python3.15/site-packages)
C_INCLUDE_PATH=${C_INCLUDE_PATH%:}
# headers of others are the system's, and no reason to warn
export C_INCLUDE_PATH CPLUS_INCLUDE_PATH=$C_INCLUDE_PATH OBJC_INCLUDE_PATH=$C_INCLUDE_PATH OBJCPLUS_INCLUDE_PATH=$C_INCLUDE_PATH
export LIBRARY_PATH=${LIBRARY_PATH%:} PKG_CONFIG_PATH=${PKG_CONFIG_PATH%:} ACLOCAL_PATH=${ACLOCAL_PATH%:} PYTHONPATH=${PYTHONPATH%:}
export CMAKE_PREFIX_PATH=${near// /:}
llvm-strip() { strip -S -x "$1" 2>$room/said || { cat $room/said >&2; exit 1; }; }

# until it is done its place leads to where it is installed meanwhile, so what was built can run
mkdir -p $room/out$out; ln -s $room/out$out $out
if [ -n "$source" ]; then /bin/cp -cRp $source $room/work; chmod -R u+w $room/work; else mkdir $room/work; fi
/usr/bin/perl -p $1 $recipePath >$room/recipe
cd $room/work
. $room/recipe

# a path that begins where the file is, and whether NAME is in one of those FILE looks in
beside() { case $2 in @loader_path* | @executable_path*) echo "$(dirname "$1")${2#@*_path}" ;; *) echo "$2" ;; esac; }
found() { otool -l "$1" | sed -n 's/^ *path \(.*\) (offset.*/\1/p' | while read -r r; do r=$(beside "$1" "$r"); case $r in /usr/lib/*) echo ;; *) [ ! -e "$r/$2" ] || echo ;; esac; done | grep -q ''; }

# what was installed becomes the package. All of it belongs in its place, or it is not ours to give
cd $room/out
if [ -n "$(find . ! -type d ! -path ".$out/*")" ]; then echo "outside of its place:"; find . ! -type d ! -path ".$out/*"; exit 1; fi
cd ./$out
for d in lib64 sbin; do if [ -d $d ] && [ ! -L $d ]; then t=lib; [ $d = sbin ] && t=bin; mkdir -p $t; mv $d/* $t/; rmdir $d; fi; done
chmod -R u+w .
rm -rf share/info share/doc share/gtk-doc share/locale
find . -name '*.la' -exec rm {} +
for a in lib/*.a; do [ ! -e "${a%.a}.dylib" ] || rm "$a"; done
# the compiler is no part of what it makes. Its name stays as long as it was, as programs have it inside
nobody() { echo "/nix/store/eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee-${1#/nix/store/*-}"; }
find . -type f | while read -r f; do
  ! grep -qF -e $DEVELOPER_DIR -e $known "$f" || from=$DEVELOPER_DIR to=$(nobody $DEVELOPER_DIR) from2=$known to2=$(nobody $known) /usr/bin/perl -pi -e 's/\Q$ENV{from}\E/$ENV{to}/g; s/\Q$ENV{from2}\E/$ENV{to2}/g' "$f"
  kind=$(head -c 4 "$f" | /usr/bin/xxd -p)
  # of what is for more than one machine, this one's
  if [ "$kind" = cafebabe ] && lipo "$f" -thin arm64 -output $room/thin 2>/dev/null; then cat $room/thin >"$f"; kind=cffaedfe; fi
  case "$kind" in
    cffaedfe)
      case $f in *.o) continue ;; esac
      llvm-strip "$f"
      # a library is known by its place
      me=$(otool -D "$f" | sed -n 2p)
      case $f in ./lib/*/*) ;; ./lib/*.dylib) [ "${me#$out/}" != "$me" ] || { me=$out/${f#./}; install_name_tool -id $me "$f"; } ;; esac
      # so are those beside it
      otool -L "$f" | sed -n 's/^\t\([^/@ ]*\) (compat.*/\1/p' | while read -r l; do [ ! -e "lib/$l" ] || install_name_tool -change $l $out/lib/$l "$f"; done
      codesign -v "$f" 2>/dev/null || codesign -f -s - "$f"
      # whom it asks for has to be there: Apple's, ours, or beside it
      otool -L "$f" | sed -n 's/^\t\(.*\) (compat.*/\1/p' | while read -r l; do
        case $l in
          "$me") ;;
          /usr/lib/* | /System/*) ;;
          @rpath/*) found "$f" "${l#@rpath/}" || echo "$f: $l is nowhere it looks" ;;
          @*) [ -e "$(beside "$f" "$l")" ] || echo "$f: $l is not there" ;;
          $out/*) [ -e "$room/out$l" ] || echo "$f: $l is not there" ;;
          /nix/store/*) [ -e "$l" ] || echo "$f: $l is not there" ;;
          *) echo "$f: $l is nobody's" ;;
        esac
      done ;;
    2321*) # a script. Who reads it can be one of those it uses
      [ -x "$f" ] || continue
      read -r first <"$f" || true; by=${first#??}; by=${by# }; by=${by%% *}
      case $by in
        /usr/bin/env) # asks who is there, which nobody here can know
          by=${first#*env }; by=${by%% *}
          for p in $runs; do [ ! -x $p/bin/$by ] || { sed -i "1s|.*|#!$p/bin/$by|" "$f"; continue 2; }; done ;;
        $out/*)
          [ ! -e "$room/out$by" ] || continue
          for p in $near; do if [ -e "$p${by#$out}" ]; then sed -i "1s|$by|$p${by#$out}|" "$f"; continue 2; fi; done; echo "$f: nobody at $by" ;;
        $room/*) echo "$f: read by what is gone, $by" ;;
        *) [ -e "$by" ] || echo "$f: nobody at $by" ;;
      esac ;;
  esac
done >$room/wrong
if [ -s $room/wrong ]; then cat $room/wrong; exit 1; fi
cd $room; rm $out; mv ./out/$out $out
