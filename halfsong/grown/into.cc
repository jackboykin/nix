// into: started as DIR/bin/NAME, it runs bin/NAME of the view whose image DIR/view is, in that
// view, with what it was given. So a system can be asked to do something before its view is one
// that /views has. VIEW says which image it is. It is root's to run
#include "view.h"

int main(int, char **argv, char **env) {
  running_as = "into";
  Text path = started_by(env), name = last(path);
  const char *image = realpath(join(path.upto(path.size - name.size), "../view").at, make<char>(4096));
  if (!image) fail("%s: has no view beside it", path.at);
  alone();
  lay_out(image, "/nix/store", "/usr");
  bind("/usr/etc", "/etc");
  setenv("VIEW", image, 1); setenv("PATH", "/usr/bin", 1);
  argv[0] = (char *)join("/usr/bin/", name).at;
  execv(argv[0], argv);
  fail("%s: cannot be run", argv[0]);
}
