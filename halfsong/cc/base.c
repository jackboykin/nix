// What every program here leans on: memory, text, files.

enum { READ, WRITE, OPEN, CLOSE, EXIT = 60 };
enum { HEAP = 500000000, OUTPUT = 65536 };

char heap[HEAP];
long heap_top;
char output[OUTPUT];
long output_top;
long output_file;

long sys(long n, long a, long b, long c);

long length(char *s) {
  long n = 0;
  while (s[n]) n = n + 1;
  return n;
}

long complain(char *s) { sys(WRITE, 2, s, length(s)); return 0; }

long fail(char *what) {
  complain(what);
  complain("\n");
  sys(EXIT, 1, 0, 0);
  return 0;
}

// Fresh memory is zero, and starts at a multiple of 8.
long alloc(long size) {
  long at = heap_top;
  heap_top = heap_top + (size + 7 & -8);
  if (heap_top > HEAP) fail("out of memory");
  return heap + at;
}

long same(char *a, char *b, long n) {
  long i = 0;
  while (i < n) {
    if (a[i] != b[i]) return 0;
    i = i + 1;
  }
  return 1;
}

long copy(char *to, char *from, long n) {
  long i = 0;
  while (i < n) {
    to[i] = from[i];
    i = i + 1;
  }
  return n;
}

// A whole file, with zeros after it; 0 if there is none. Its size is in read_size.
long read_size;
long read_file(char *name) {
  long file = sys(OPEN, name, 0, 0);
  long at;
  long n;
  if (file < 0) return 0;
  at = heap + heap_top;
  read_size = 0;
  while (1) {
    if (heap_top + read_size + 1000000 > HEAP) fail("out of memory");
    n = sys(READ, file, at + read_size, 1000000);
    if (n < 0) return 0;
    if (n == 0) break;
    read_size = read_size + n;
  }
  sys(CLOSE, file, 0, 0);
  alloc(read_size + 8);
  return at;
}

long flush() {
  long at = 0;
  long n;
  while (at < output_top) {
    n = sys(WRITE, output_file, output + at, output_top - at);
    if (n <= 0) fail("cannot write");
    at = at + n;
  }
  output_top = 0;
  return 0;
}

long create(char *name) {
  output_file = sys(OPEN, name, 577, 493);
  if (output_file < 0) fail("cannot create the output");
  return 0;
}

long put(long c) {
  if (output_top == OUTPUT) flush();
  output[output_top] = c;
  output_top = output_top + 1;
  return 0;
}
