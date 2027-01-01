# What a package asks the linker for when it starts may only get less if its makers changed it. Else its build lost a library
# without a word, as scripts do that take along what is there. One build for each package that is made anew, from the same
# release: it fails if something is missing. `was` and `now` are this repository, before and after
{
  was,
  now,
}: let
  inherit (now.workshop) base roomWith kit;
  old = was.workshop.packages;
  new = now.workshop.packages;
  again = builtins.filter (n: old ? ${n} && new.${n} ? outPath && old.${n}.outPath or "" != new.${n}.outPath && old.${n}.name or "" == new.${n}.name) (builtins.attrNames new);
  check = name:
    roomWith base "needs-${name}" [
      "/usr/bin/sh"
      "-euc"
      ''
        export PATH=/usr/bin
        needs() { cd $1; find . -type f | while read -r f; do llvm-readelf -d "$f" 2>/dev/null | sed -n "s|.*NEEDED.*\[\(.*\)\.so.*|$f \1|p"; done | sed 's/[0-9.-]* / /' | sort -u; }
        needs $0 >/tmp/was; needs $1 >/tmp/now
        if grep -vxFf /tmp/now /tmp/was; then echo "error: no longer needed, and nobody said why"; exit 1; fi
        : >$2
      ''
      "${old.${name}}"
      "${new.${name}}"
      kit.out
    ];
in
  kit.tree "needs" (map (n: kit.named n "${check n}") again)
