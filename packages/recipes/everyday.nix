# Everyday commands
{
  p, # NAME, and what is special about it: a package
  ...
}: self:
with self; {
  grep = p "grep" {uses = [pcre2]; tools = [pkgconf]; flags = ["--disable-nls"];};
  sed = p "sed" {uses = [acl]; flags = ["--disable-nls"];};
  findutils = p "findutils" {flags = ["--disable-nls"];};
  gawk = p "gawk" {uses = [mpfr readline]; flags = ["--disable-nls"]; after = "rm -r /build/out/etc";};
  diffutils = p "diffutils" {flags = ["--disable-nls"];};
  gzip = p "gzip" {};
  patch = p "patch" {uses = [attr];};
  less = p "less" {uses = [ncurses];};
  which = p "which" {};
  pamtester = p "pamtester" {
    uses = [pam];
    c = "-std=gnu17 -Wno-error -Wno-implicit-function-declaration -Wno-incompatible-pointer-types";
  };

  # for those who ship no configure
  autoconf = p "autoconf" {uses = [m4 perl];};
  automake = p "automake" {uses = [autoconf];};
  libtool = p "libtool" {uses = [m4];};
}
