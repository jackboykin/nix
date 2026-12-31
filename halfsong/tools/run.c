/* run OUT CMD ARGS...          what it prints goes to OUT
   run -in OUT [-with NAME PATH]... CMD ARGS...
                                it runs in a new directory OUT, where each NAME leads to PATH
   run -text OUT TEXT...        OUT is that text
   run -tree OUT (NAME PATH)... a new directory OUT, where every NAME leads to its PATH;
                                a NAME that is or ends in . means all in PATH */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <dirent.h>
#include <sys/stat.h>

static int fail(const char *what) { perror(what); return 1; }

static int lead(const char *name, const char *path) {
  char *s;
  char all[4096];
  strcpy(all, name);
  for (s = strchr(all, '/'); s; s = strchr(s + 1, '/')) { *s = 0; mkdir(all, 0755); *s = '/'; }
  return symlink(path, name);
}

int main(int argc, char **argv) {
  int i, fd;
  if (argc < 3) return 2;
  if (!strcmp(argv[1], "-in")) {
    if (mkdir(argv[2], 0755) || chdir(argv[2])) return fail(argv[2]);
    argv += 3;
    for (; !strcmp(argv[0], "-with"); argv += 3) if (lead(argv[1], argv[2])) return fail(argv[1]);
  } else if (!strcmp(argv[1], "-text")) {
    FILE *f = fopen(argv[2], "w");
    if (!f) return fail(argv[2]);
    for (i = 3; i < argc; i++) fputs(argv[i], f);
    return fclose(f) != 0;
  } else if (!strcmp(argv[1], "-tree")) {
    if (mkdir(argv[2], 0755) || chdir(argv[2])) return fail(argv[2]);
    for (i = 3; i + 1 < argc; i += 2) {
      char *name = argv[i];
      size_t n = strlen(name);
      if (name[n - 1] == '.' && (n == 1 || name[n - 2] == '/')) {
        DIR *d = opendir(argv[i + 1]);
        struct dirent *e;
        if (!d) return fail(argv[i + 1]);
        while ((e = readdir(d))) {
          char path[4096], to[4096];
          if (e->d_name[0] == '.') continue;
          sprintf(path, "%s/%s", argv[i + 1], e->d_name);
          sprintf(to, "%.*s%s", (int)n - 1, name, e->d_name);
          if (lead(to, path)) return fail(to);
        }
      } else if (lead(name, argv[i + 1])) return fail(name);
    }
    return 0;
  } else {
    fd = open(argv[1], O_WRONLY | O_CREAT | O_TRUNC, 0755);
    if (fd < 0) return fail(argv[1]);
    dup2(fd, 1);
    close(fd);
    argv += 2;
  }
  execv(argv[0], argv);
  return fail(argv[0]);
}
