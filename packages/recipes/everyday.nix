# Everyday commands
{
  p, # NAME, and what is special about it: a package
  ...
}: self:
with self; {
  grep = p "grep" {flags = ["--disable-nls" "--disable-perl-regexp"];};
  sed = p "sed" {flags = ["--disable-nls" "--disable-acl"];};
  findutils = p "findutils" {flags = ["--disable-nls"];};
  gawk = p "gawk" {flags = ["--disable-nls" "--without-mpfr"]; after = "rm -r /build/out/etc";};
  diffutils = p "diffutils" {flags = ["--disable-nls"];};
  gzip = p "gzip" {};
  patch = p "patch" {flags = ["--disable-xattr"];};
  less = p "less" {uses = [ncurses];};
  which = p "which" {};
  pamtester = p "pamtester" {
    uses = [pam];
    environment.CFLAGS = "-O2 -std=gnu17 -Wno-error -Wno-implicit-function-declaration -Wno-incompatible-pointer-types";
  };

  # for those who ship no configure
  autoconf = p "autoconf" {uses = [m4 perl];};
  automake = p "automake" {uses = [autoconf];};
  libtool = p "libtool" {uses = [m4];};
}
