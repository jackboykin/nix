#include <libc.h>

long sys(long, long, long, long);
int main(int, char **, char **);

int errno;
char **environ;

static long kernel(long n, long a, long b, long c) {
  long r = sys(n, a, b, c);
  if (r < 0 && r > -4096) { errno = -r; return -1; }
  return r;
}

/* ---- memory and strings */

void *memcpy(void *to, const void *from, size_t n) {
  char *a = to;
  const char *b = from;
  while (n >= 8) { *(long *)a = *(const long *)b; a += 8; b += 8; n -= 8; }
  while (n) { *a++ = *b++; n--; }
  return to;
}
void *memmove(void *to, const void *from, size_t n) {
  char *a = to;
  const char *b = from;
  if (a <= b || a >= b + n) {
    if (a + 8 <= b || a >= b + n) return memcpy(to, from, n);
    while (n--) *a++ = *b++;
  } else while (n--) a[n] = b[n];
  return to;
}
void *memset(void *p, int c, size_t n) {
  char *a = p;
  unsigned long w = (c & 255) * 0x0101010101010101UL;
  while (n >= 8) { *(unsigned long *)a = w; a += 8; n -= 8; }
  while (n) { *a++ = c; n--; }
  return p;
}
int memcmp(const void *p, const void *q, size_t n) {
  const unsigned char *a = p, *b = q;
  for (; n; n--, a++, b++) if (*a != *b) return *a - *b;
  return 0;
}
void *memchr(const void *p, int c, size_t n) {
  const unsigned char *a = p;
  for (; n; n--, a++) if (*a == (unsigned char)c) return (void *)a;
  return 0;
}
void bcopy(const void *from, void *to, size_t n) { memmove(to, from, n); }
void bzero(void *p, size_t n) { memset(p, 0, n); }
int bcmp(const void *a, const void *b, size_t n) { return memcmp(a, b, n); }
size_t strlen(const char *s) { const char *p = s; while (*p) p++; return p - s; }
size_t strnlen(const char *s, size_t most) { size_t n = 0; while (n < most && s[n]) n++; return n; }
char *stpcpy(char *to, const char *from) { while ((*to = *from++)) to++; return to; }
char *strcpy(char *to, const char *from) { stpcpy(to, from); return to; }
char *strncpy(char *to, const char *from, size_t n) {
  char *p = to;
  while (n && (*p = *from)) { p++; from++; n--; }
  while (n) { *p++ = 0; n--; }
  return to;
}
char *strcat(char *to, const char *from) { stpcpy(to + strlen(to), from); return to; }
char *strncat(char *to, const char *from, size_t n) {
  char *p = to + strlen(to);
  while (n-- && *from) *p++ = *from++;
  *p = 0;
  return to;
}
int strcmp(const char *a, const char *b) {
  while (*a && *a == *b) { a++; b++; }
  return *(const unsigned char *)a - *(const unsigned char *)b;
}
int strcoll(const char *a, const char *b) { return strcmp(a, b); }
size_t strxfrm(char *to, const char *s, size_t n) { size_t k = strlen(s); if (n) { strncpy(to, s, n - 1); to[n - 1] = 0; } return k; }
int strncmp(const char *a, const char *b, size_t n) {
  while (n && *a && *a == *b) { a++; b++; n--; }
  return n ? *(const unsigned char *)a - *(const unsigned char *)b : 0;
}
int strncasecmp(const char *a, const char *b, size_t n) {
  while (n && *a && tolower(*a) == tolower(*b)) { a++; b++; n--; }
  return n ? tolower(*a) - tolower(*b) : 0;
}
int strcasecmp(const char *a, const char *b) { return strncasecmp(a, b, -1UL); }
char *strchr(const char *s, int c) {
  for (;; s++) { if (*s == (char)c) return (char *)s; if (!*s) return 0; }
}
char *strrchr(const char *s, int c) {
  const char *found = 0;
  for (;; s++) { if (*s == (char)c) found = s; if (!*s) return (char *)found; }
}
char *index(const char *s, int c) { return strchr(s, c); }
char *rindex(const char *s, int c) { return strrchr(s, c); }
char *strstr(const char *s, const char *what) {
  size_t n = strlen(what);
  for (;; s++) { if (!strncmp(s, what, n)) return (char *)s; if (!*s) return 0; }
}
size_t strspn(const char *s, const char *of) { size_t n = 0; while (s[n] && strchr(of, s[n])) n++; return n; }
size_t strcspn(const char *s, const char *of) { size_t n = 0; while (s[n] && !strchr(of, s[n])) n++; return n; }
char *strpbrk(const char *s, const char *of) { s += strcspn(s, of); return *s ? (char *)s : 0; }
char *strtok(char *s, const char *of) {
  static char *rest;
  if (!s) s = rest;
  s += strspn(s, of);
  if (!*s) { rest = s; return 0; }
  rest = s + strcspn(s, of);
  if (*rest) *rest++ = 0;
  return s;
}
char *strdup(const char *s) { size_t n = strlen(s) + 1; return memcpy(malloc(n), s, n); }
char *strndup(const char *s, size_t most) { size_t n = strnlen(s, most); char *p = malloc(n + 1); p[n] = 0; return memcpy(p, s, n); }
char *strerror(int e) {
  static char s[32];
  if (e == ENOENT) return "No such file or directory";
  sprintf(s, "error %d", e);
  return s;
}
char *strsignal(int n) { static char s[32]; sprintf(s, "signal %d", n); return s; }

int isdigit(int c) { return c >= '0' && c <= '9'; }
int isupper(int c) { return c >= 'A' && c <= 'Z'; }
int islower(int c) { return c >= 'a' && c <= 'z'; }
int isalpha(int c) { return isupper(c) || islower(c); }
int isalnum(int c) { return isalpha(c) || isdigit(c); }
int isspace(int c) { return c == ' ' || c >= 9 && c <= 13; }
int isxdigit(int c) { return isdigit(c) || (c | 32) >= 'a' && (c | 32) <= 'f'; }
int isprint(int c) { return c >= 32 && c < 127; }
int isgraph(int c) { return c > 32 && c < 127; }
int ispunct(int c) { return isgraph(c) && !isalnum(c); }
int iscntrl(int c) { return c >= 0 && c < 32 || c == 127; }
int toupper(int c) { return islower(c) ? c - 32 : c; }
int tolower(int c) { return isupper(c) ? c + 32 : c; }

/* ---- the heap: sizes in steps of a quarter power of two, a list of free ones for each */

static char *heap_at, *heap_end;
static void *heap_free[256];

static int heap_class(size_t *n) {
  size_t size = 16;
  int c = 0;
  while (size < *n) {
    size_t step = size / 4;
    if (step < 16) step = 16;
    if (size + step >= *n) { size += step; c++; break; }
    size += step;
    c++;
  }
  *n = size;
  return c;
}
void *malloc(size_t n) {
  long *p;
  int c = heap_class(&n);
  if (heap_free[c]) {
    p = heap_free[c];
    heap_free[c] = *(void **)p;
    return p;
  }
  if (heap_end - heap_at < n + 16) {
    size_t more = n + 16 > 1 << 24 ? (n + 16 + 4095 & ~4095UL) : 1 << 24;
    char *old = sbrk(more);
    if (old == (char *)-1) { errno = ENOMEM; return 0; }
    if (old != heap_end) heap_at = (char *)((long)old + 15 & ~15L);
    heap_end = old + more;
  }
  p = (long *)heap_at;
  heap_at += n + 16;
  p[0] = c;
  p[1] = n;
  return p + 2;
}
void free(void *p) {
  long *h = p;
  if (!p) return;
  *(void **)p = heap_free[h[-2]];
  heap_free[h[-2]] = p;
}
void *calloc(size_t n, size_t size) {
  void *p = malloc(n * size);
  return p ? memset(p, 0, n * size) : p;
}
void *realloc(void *p, size_t n) {
  void *q;
  if (!p) return malloc(n);
  if (((long *)p)[-1] >= n) return p;
  q = malloc(n);
  if (!q) return 0;
  memcpy(q, p, ((long *)p)[-1]);
  free(p);
  return q;
}
void *sbrk(long n) {
  static long end;
  long was;
  if (!end) end = sys(12, 0, 0, 0);
  was = end;
  if (n && sys(12, end + n, 0, 0) != end + n) return (void *)-1;
  end += n;
  return (void *)was;
}

/* ---- leaving, the environment */

static void (*leaving[64])(void);
static int leaving_count;
int atexit(void (*f)(void)) {
  if (leaving_count == 64) return -1;
  leaving[leaving_count++] = f;
  return 0;
}
void _exit(int status) { for (;;) sys(231, status, 0, 0); }
void exit(int status) {
  while (leaving_count) leaving[--leaving_count]();
  fflush(0);
  _exit(status);
}
void _Exit(int status) { _exit(status); }
int kill(pid_t p, int s) { return kernel(62, p, s, 0); }
int raise(int s) { return kill(getpid(), s); }
void abort(void) { raise(SIGABRT); _exit(127); }
void assert_failed(const char *what, const char *file, int line) {
  fprintf(stderr, "%s:%d: not so: %s\n", file, line, what);
  abort();
}
#ifdef __GNUC__                 /* C++ has things to do before main; ld knows where they are listed */
extern void (*__first_begin[])(void), (*__first_end[])(void);
#endif
void begin(int argc, char **argv, char **env) {
  environ = env;
#ifdef __GNUC__
  { void (**f)(void) = __first_end; while (f-- > __first_begin) (*f)(); }
#endif
  exit(main(argc, argv, env));
}

char *getenv(const char *name) {
  size_t n = strlen(name);
  char **e;
  for (e = environ; e && *e; e++) if (!strncmp(*e, name, n) && (*e)[n] == '=') return *e + n + 1;
  return 0;
}
int putenv(char *s) {
  size_t n = strcspn(s, "=") + 1, count = 0;
  char **e;
  for (e = environ; *e; e++, count++) if (!strncmp(*e, s, n)) { *e = s; return 0; }
  e = malloc((count + 2) * sizeof *e);
  memcpy(e, environ, count * sizeof *e);
  e[count] = s;
  e[count + 1] = 0;
  environ = e;
  return 0;
}
int unsetenv(const char *name) {
  size_t n = strlen(name);
  char **e, **to;
  for (e = to = environ; *e; e++) if (strncmp(*e, name, n) || (*e)[n] != '=') *to++ = *e;
  *to = 0;
  return 0;
}
int setenv(const char *name, const char *value, int over) {
  char *s;
  if (!over && getenv(name)) return 0;
  s = malloc(strlen(name) + strlen(value) + 2);
  sprintf(s, "%s=%s", name, value);
  return putenv(s);
}

/* ---- numbers, sorting */

unsigned long strtoul(const char *s, char **end, int base) {
  const char *p = s;
  unsigned long v = 0;
  int minus = 0, any = 0, over = 0, d;
  while (isspace(*p)) p++;
  if (*p == '-') { minus = 1; p++; } else if (*p == '+') p++;
  if ((base == 0 || base == 16) && *p == '0' && (p[1] | 32) == 'x' && isxdigit(p[2])) { base = 16; p += 2; }
  if (base == 0) base = *p == '0' ? 8 : 10;
  for (;; p++) {
    if (isdigit(*p)) d = *p - '0'; else if (isalpha(*p)) d = (*p | 32) - 'a' + 10; else break;
    if (d >= base) break;
    if (v > (ULONG_MAX - d) / base) over = 1;
    v = v * base + d;
    any = 1;
  }
  if (end) *end = (char *)(any ? p : s);
  if (over) { errno = ERANGE; return ULONG_MAX; }
  return minus ? -v : v;
}
long strtol(const char *s, char **end, int base) {
  const char *p = s;
  int old = errno;
  unsigned long v;
  while (isspace(*p)) p++;
  errno = 0;
  v = strtoul(p, end, base);
  if (end && *end == p) *end = (char *)s;
  if (errno || (*p == '-' ? -v > 1UL << 63 : v >> 63 != 0)) { errno = ERANGE; return *p == '-' ? LONG_MIN : LONG_MAX; }
  errno = old;
  return v;
}
long long strtoll(const char *s, char **end, int base) { return strtol(s, end, base); }
unsigned long long strtoull(const char *s, char **end, int base) { return strtoul(s, end, base); }
int atoi(const char *s) { return strtol(s, 0, 10); }
long atol(const char *s) { return strtol(s, 0, 10); }
double strtod(const char *s, char **end) {      /* near enough, not exact */
  const char *p = s;
  double v = 0, by = 10;
  int minus = 0, e = 0, any = 0;
  while (isspace(*p)) p++;
  if (*p == '-') { minus = 1; p++; } else if (*p == '+') p++;
  for (; isdigit(*p); p++, any = 1) v = v * 10 + (*p - '0');
  if (*p == '.') for (p++; isdigit(*p); p++, any = 1) { v = v * 10 + (*p - '0'); e--; }
  if (any && (*p | 32) == 'e' && (isdigit(p[1]) || (p[1] == '-' || p[1] == '+') && isdigit(p[2]))) e += strtol(p + 1, (char **)&p, 10);
  if (end) *end = (char *)(any ? p : s);
  if (e < 0) { for (e = -e; e; e >>= 1, by *= by) if (e & 1) v /= by; }
  else for (; e; e >>= 1, by *= by) if (e & 1) v *= by;
  return minus ? -v : v;
}
double atof(const char *s) { return strtod(s, 0); }
int abs(int n) { return n < 0 ? -n : n; }
long labs(long n) { return n < 0 ? -n : n; }
long long llabs(long long n) { return n < 0 ? -n : n; }
long long atoll(const char *s) { return strtol(s, 0, 10); }
float strtof(const char *s, char **end) { return strtod(s, end); }
long double strtold(const char *s, char **end) { return strtod(s, end); }
div_t div(int a, int b) { div_t r; r.quot = a / b; r.rem = a % b; return r; }
ldiv_t ldiv(long a, long b) { ldiv_t r; r.quot = a / b; r.rem = a % b; return r; }
lldiv_t lldiv(long long a, long long b) { lldiv_t r; r.quot = a / b; r.rem = a % b; return r; }
static unsigned long rand_state = 1;
void srand(unsigned int n) { rand_state = n; }
int rand(void) { rand_state = rand_state * 6364136223846793005UL + 1; return rand_state >> 33; }

void qsort(void *base, size_t n, size_t size, int (*compare)(const void *, const void *)) {
  /* merged, so that equals stay in order: the same everywhere */
  char *a = base, *b, *p, *q, *r;
  size_t half = n / 2;
  if (n < 2) return;
  qsort(a, half, size, compare);
  qsort(a + half * size, n - half, size, compare);
  b = r = malloc(half * size);
  memcpy(b, a, half * size);
  p = b;
  q = a + half * size;
  r = a;
  while (p < b + half * size) {
    if (q < a + n * size && compare(p, q) > 0) { memcpy(r, q, size); q += size; }
    else { memcpy(r, p, size); p += size; }
    r += size;
  }
  free(b);
}
void *bsearch(const void *key, const void *base, size_t n, size_t size, int (*compare)(const void *, const void *)) {
  const char *a = base;
  while (n) {
    const char *middle = a + n / 2 * size;
    int c = compare(key, middle);
    if (c == 0) return (void *)middle;
    if (c > 0) { a = middle + size; n = n - n / 2 - 1; } else n /= 2;
  }
  return 0;
}

double fabs(double x) { return x < 0 ? -x : x; }
double floor(double x) {
  double y;
  if (!(fabs(x) < 4503599627370496.0)) return x;
  y = (long)x;
  return y > x ? y - 1 : y;
}
double ceil(double x) { return -floor(-x); }
double ldexp(double x, int n) { while (n > 0) { x *= 2; n--; } while (n < 0) { x /= 2; n++; } return x; }
double frexp(double x, int *n) {
  *n = 0;
  if (x == 0 || x != x || x == x * 2) return x;
  while (fabs(x) >= 1) { x /= 2; ++*n; }
  while (fabs(x) < 0.5) { x *= 2; --*n; }
  return x;
}

#define LN2 0.693147180559945309417
double log(double x) {          /* x = 2^n (1 + s) / (1 - s) */
  double s, term, sum = 0;
  int n, i;
  if (x <= 0) return x == 0 ? -HUGE_VAL : x - x;
  x = frexp(x, &n);
  if (x < 0.70710678118654752) { x *= 2; n--; }
  s = (x - 1) / (x + 1);
  term = s;
  for (i = 1; i < 40; i += 2) { sum += term / i; term *= s * s; }
  return n * LN2 + 2 * sum;
}
double exp(double x) {          /* 2^n e^r, r small */
  double term = 1, sum = 0;
  int n, i;
  if (x > 710) return HUGE_VAL;
  if (x < -746) return 0;
  n = floor(x / LN2 + 0.5);
  x -= n * LN2;
  for (i = 1; i < 24; i++) { sum += term; term *= x / i; }
  return ldexp(sum, n);
}

double pow(double x, double y) {
  double r = 1;
  long n = y;
  if (n == y && n > -1024 && n < 1024) {
    long k;
    for (k = n < 0 ? -n : n; k; k >>= 1, x *= x) if (k & 1) r *= x;
    return n < 0 ? 1 / r : r;
  }
  return exp(y * log(x));
}

/* ---- files */

enum { F_WRITES = 1, F_ENDED = 2, F_FAILED = 4, F_DIRECT = 8 };
static FILE f_in = {0, 0, -1}, f_out = {1, F_WRITES, -1}, f_err = {2, F_WRITES | F_DIRECT, -1};
FILE *stdin = &f_in, *stdout = &f_out, *stderr = &f_err;
static FILE *files;

static void ready(FILE *f) {
  if (f->buffer) return;
  f->buffer = malloc(BUFSIZ);
  f->next = files;
  files = f;
}
FILE *fdopen(int fd, const char *mode) {
  FILE *f = calloc(1, sizeof *f);
  f->fd = fd;
  f->again = -1;
  if (*mode != 'r') f->flags = F_WRITES;
  return f;
}
FILE *fopen(const char *name, const char *mode) {
  int fd = open(name, *mode == 'r' ? O_RDONLY : *mode == 'w' ? O_WRONLY | O_CREAT | O_TRUNC : O_WRONLY | O_CREAT | O_APPEND, 0666);
  return fd < 0 ? 0 : fdopen(fd, mode);
}
FILE *freopen(const char *name, const char *mode, FILE *f) {
  FILE *g = fopen(name, mode);
  if (!g) return 0;
  fflush(f);
  close(f->fd);
  f->fd = g->fd;
  f->flags = g->flags;
  f->at = f->end = 0;
  free(g);
  return f;
}
int fflush(FILE *f) {
  size_t at = 0;
  if (!f) { for (f = files; f; f = f->next) fflush(f); return 0; }
  if (!(f->flags & F_WRITES)) return 0;
  while (at < f->at) {
    ssize_t n = write(f->fd, f->buffer + at, f->at - at);
    if (n <= 0) { f->flags |= F_FAILED; f->at = 0; return EOF; }
    at += n;
  }
  f->at = 0;
  return 0;
}
int fclose(FILE *f) {
  int r = fflush(f);
  FILE **p;
  if (f->flags & F_FAILED) r = EOF;
  if (close(f->fd) < 0) r = EOF;
  for (p = &files; *p; p = &(*p)->next) if (*p == f) { *p = f->next; break; }
  free(f->buffer);
  f->buffer = 0;
  if (f != stdin && f != stdout && f != stderr) free(f);
  return r;
}
int fputc(int c, FILE *f) {
  ready(f);
  f->buffer[f->at++] = c;
  if (f->at == BUFSIZ || f->flags & F_DIRECT) if (fflush(f)) return EOF;
  return (unsigned char)c;
}
size_t fwrite(const void *p, size_t size, size_t n, FILE *f) {
  const char *s = p;
  size_t left = size * n;
  ready(f);
  while (left) {
    size_t k = BUFSIZ - f->at;
    if (k > left) k = left;
    memcpy(f->buffer + f->at, s, k);
    f->at += k;
    s += k;
    left -= k;
    if (f->at == BUFSIZ) if (fflush(f)) return 0;
  }
  if (f->flags & F_DIRECT) fflush(f);
  return n;
}
int fgetc(FILE *f) {
  int c = f->again;
  if (c >= 0) { f->again = -1; return c; }
  if (f->at == f->end) {
    ssize_t n;
    ready(f);
    n = read(f->fd, f->buffer, BUFSIZ);
    if (n <= 0) { f->flags |= n ? F_FAILED : F_ENDED; return EOF; }
    f->at = 0;
    f->end = n;
  }
  return f->buffer[f->at++];
}
size_t fread(void *p, size_t size, size_t n, FILE *f) {
  char *s = p;
  size_t want = size * n, i;
  for (i = 0; i < want; i++) { int c = fgetc(f); if (c == EOF) break; s[i] = c; }
  return size ? i / size : 0;
}
int ungetc(int c, FILE *f) { if (c == EOF) return c; f->flags &= ~F_ENDED; return f->again = (unsigned char)c; }
char *fgets(char *s, int n, FILE *f) {
  int i = 0, c = 0;
  while (i < n - 1 && c != '\n') { c = fgetc(f); if (c == EOF) break; s[i++] = c; }
  if (!i) return 0;
  s[i] = 0;
  return s;
}
int getc(FILE *f) { return fgetc(f); }
int getchar(void) { return fgetc(stdin); }
int putc(int c, FILE *f) { return fputc(c, f); }
int putchar(int c) { return fputc(c, stdout); }
int fputs(const char *s, FILE *f) { size_t n = strlen(s); return fwrite(s, 1, n, f) == n ? 0 : EOF; }
int puts(const char *s) { fputs(s, stdout); return fputc('\n', stdout); }
int fseek(FILE *f, long to, int from) {
  fflush(f);
  if (from == SEEK_CUR) { to += ftell(f); from = SEEK_SET; }
  f->at = f->end = 0;
  f->again = -1;
  f->flags &= ~F_ENDED;
  return lseek(f->fd, to, from) < 0 ? -1 : 0;
}
long ftell(FILE *f) {
  long at = lseek(f->fd, 0, SEEK_CUR);
  if (f->flags & F_WRITES) return at + f->at;
  return at - (f->end - f->at) - (f->again >= 0);
}
void rewind(FILE *f) { fseek(f, 0, SEEK_SET); }
int feof(FILE *f) { return (f->flags & F_ENDED) != 0; }
int ferror(FILE *f) { return (f->flags & F_FAILED) != 0; }
void clearerr(FILE *f) { f->flags &= ~(F_ENDED | F_FAILED); }
int fileno(FILE *f) { return f->fd; }
int setvbuf(FILE *f, char *b, int mode, size_t n) { return 0; }
void setbuf(FILE *f, char *b) { }
void perror(const char *s) { fprintf(stderr, "%s: %s\n", s, strerror(errno)); }
int remove(const char *name) { return unlink(name); }

/* ---- printf */

struct sink { FILE *file; char *to; size_t room, count; };

static void sink_text(struct sink *o, const char *s, size_t n) {
  size_t i;
  if (o->file) fwrite(s, 1, n, o->file);
  else for (i = 0; i < n; i++) if (o->count + i < o->room) o->to[o->count + i] = s[i];
  o->count += n;
}
static void sink_fill(struct sink *o, char c, long n) { while (n-- > 0) sink_text(o, &c, 1); }

static int real_text(char *s, double v, char how, int precision, int keep) {
  char digits[400], *p = s;
  int e = 0, n, i;
  double w = v;
  if (precision < 0) precision = 6;
  if (v != v) return sprintf(s, "nan");
  if (v < 0 || 1 / v < 0) { *p++ = '-'; w = v = -v; }
  if (v == v * 2 && v != 0) { strcpy(p, "inf"); return p - s + 3; }
  if (v != 0) {
    while (w >= 10) { w /= 10; e++; }
    while (w < 1) { w *= 10; e--; }
  }
  if (how == 'g') { if (!precision) precision = 1; n = precision; }
  else if (how == 'e') n = precision + 1;
  else n = precision + 1 + e;
  if (n > 390) n = 390;
  for (i = 0; i <= n; i++) { int d = w; if (d > 9) d = 9; digits[i] = d; w = (w - d) * 10; }
  if (n >= 0) {
    if (digits[n] >= 5) {
      for (i = n - 1; i >= 0 && ++digits[i] == 10; i--) digits[i] = 0;
      if (i < 0) { for (i = n; i > 0; i--) digits[i] = digits[i - 1]; digits[0] = 1; e++; if (how == 'f') n++; }
    }
  }
  if (how == 'g') {
    if (e < -4 || e >= precision) { how = 'e'; precision = n - 1; } else { how = 'f'; precision = n - 1 - e; }
    if (!keep) for (i = n - 1; precision > 0 && i >= 0 && digits[i] == 0; i--) precision--;
  }
  if (how == 'e') {
    *p++ = '0' + digits[0];
    if (precision || keep) *p++ = '.';
    for (i = 1; i <= precision; i++) *p++ = '0' + digits[i];
    return p - s + sprintf(p, "e%c%02d", e < 0 ? '-' : '+', e < 0 ? -e : e);
  }
  if (e < 0) *p++ = '0';
  for (i = 0; i <= e; i++) *p++ = i < n ? '0' + digits[i] : '0';
  if (precision || keep) *p++ = '.';
  for (i = e + 1; i <= e + precision; i++) *p++ = i >= 0 && i < n ? '0' + digits[i] : '0';
  *p = 0;
  return p - s;
}

static void format(struct sink *o, const char *f, va_list a) {
  char text[800];
  for (; *f; f++) {
    int left = 0, zero = 0, plus = 0, space = 0, alt = 0, longs = 0, width = 0, precision = -1, base = 10, n;
    const char *s, *digits = "0123456789abcdef", *sign = "";
    char *p;
    unsigned long v;
    if (*f != '%') {
      for (s = f; *f && *f != '%'; f++) ;
      sink_text(o, s, f-- - s);
      continue;
    }
    for (f++;; f++) {
      if (*f == '-') left = 1; else if (*f == '0') zero = 1; else if (*f == '+') plus = 1;
      else if (*f == ' ') space = 1; else if (*f == '#') alt = 1; else break;
    }
    if (*f == '*') { width = va_arg(a, int); if (width < 0) { left = 1; width = -width; } f++; }
    else while (isdigit(*f)) width = width * 10 + *f++ - '0';
    if (*f == '.') {
      precision = 0;
      f++;
      if (*f == '*') { precision = va_arg(a, int); f++; } else while (isdigit(*f)) precision = precision * 10 + *f++ - '0';
    }
    for (;; f++) {
      if (*f == 'l' || *f == 'z' || *f == 'j' || *f == 't' || *f == 'q') longs = 1; else if (*f == 'h') longs--; else if (*f != 'L') break;
    }
    switch (*f) {
    case '%': sink_text(o, "%", 1); continue;
    case 'n': *va_arg(a, int *) = o->count; continue;
    case 'c': text[0] = va_arg(a, int); s = text; n = 1; zero = 0; goto out;
    case 's':
      s = va_arg(a, char *);
      if (!s) s = "(null)";
      for (n = 0; (precision < 0 || n < precision) && s[n]; n++) ;
      zero = 0;
      goto out;
    case 'e': case 'f': case 'g': case 'E': case 'G': case 'F':
      n = real_text(text, va_arg(a, double), *f | 32, precision, alt);
      s = text;
      if (*s == '-') { sign = "-"; s++; n--; } else if (plus) sign = "+"; else if (space) sign = " ";
      goto out;
    case 'd': case 'i':
      v = longs > 0 ? va_arg(a, long) : va_arg(a, int);
      if (longs == -1) v = (short)v; else if (longs < -1) v = (signed char)v;
      if ((long)v < 0) { v = -v; sign = "-"; } else if (plus) sign = "+"; else if (space) sign = " ";
      break;
    case 'p': alt = longs = 1; base = 16; goto whole;
    case 'X': digits = "0123456789ABCDEF"; base = 16; goto whole;
    case 'x': base = 16; goto whole;
    case 'o': base = 8; goto whole;
    case 'u':
    whole:
      v = longs > 0 ? va_arg(a, unsigned long) : va_arg(a, unsigned int);
      if (longs == -1) v = (unsigned short)v; else if (longs < -1) v = (unsigned char)v;
      if (alt && base == 16 && v) sign = *f == 'X' ? "0X" : "0x";
      break;
    default: sink_text(o, "%?", 2); return;
    }
    p = text + sizeof text;
    while (v) { *--p = digits[v % base]; v /= base; }
    if (alt && base == 8 && (p == text + sizeof text || *p != '0')) *--p = '0';
    if (precision >= 0) zero = 0; else precision = 1;
    while (text + sizeof text - p < precision && p > text) *--p = '0';
    s = p;
    n = text + sizeof text - p;
  out:
    width -= n + strlen(sign);
    if (!left && !zero) sink_fill(o, ' ', width);
    sink_text(o, sign, strlen(sign));
    if (!left && zero) sink_fill(o, '0', width);
    sink_text(o, s, n);
    if (left) sink_fill(o, ' ', width);
  }
}
int vfprintf(FILE *f, const char *how, va_list a) { struct sink o = {0}; o.file = f; format(&o, how, a); return o.count; }
int vsnprintf(char *s, size_t n, const char *how, va_list a) {
  struct sink o = {0};
  o.to = s;
  o.room = n;
  format(&o, how, a);
  if (n) s[o.count < n ? o.count : n - 1] = 0;
  return o.count;
}
int vsprintf(char *s, const char *how, va_list a) { return vsnprintf(s, LONG_MAX, how, a); }
int vprintf(const char *how, va_list a) { return vfprintf(stdout, how, a); }
int printf(const char *how, ...) { va_list a; int n; va_start(a, how); n = vfprintf(stdout, how, a); va_end(a); return n; }
int fprintf(FILE *f, const char *how, ...) { va_list a; int n; va_start(a, how); n = vfprintf(f, how, a); va_end(a); return n; }
int sprintf(char *s, const char *how, ...) { va_list a; int n; va_start(a, how); n = vsprintf(s, how, a); va_end(a); return n; }
int snprintf(char *s, size_t room, const char *how, ...) { va_list a; int n; va_start(a, how); n = vsnprintf(s, room, how, a); va_end(a); return n; }

int sscanf(const char *s, const char *f, ...) { /* whole numbers, words, letters */
  va_list a;
  int count = 0;
  va_start(a, f);
  for (; *f; f++) {
    int longs = 0, width = 0, skip = 0, base = 10;
    char *end;
    long v;
    if (isspace(*f)) { while (isspace(*s)) s++; continue; }
    if (*f != '%') { if (*s++ != *f) break; continue; }
    f++;
    if (*f == '*') { skip = 1; f++; }
    while (isdigit(*f)) width = width * 10 + *f++ - '0';
    while (*f == 'l') { longs++; f++; }
    if (*f == 'n') { *va_arg(a, int *) = 0; continue; }
    if (*f == 'c') { if (!*s) break; if (!skip) { *va_arg(a, char *) = *s; count++; } s++; continue; }
    while (isspace(*s)) s++;
    if (!*s) { if (!count) count = -1; break; }
    if (*f == 's') {
      char *to = skip ? 0 : va_arg(a, char *);
      while (*s && !isspace(*s) && (!width || width--)) { if (to) *to++ = *s; s++; }
      if (to) { *to = 0; count++; }
      continue;
    }
    if (*f == 'x' || *f == 'X') base = 16; else if (*f == 'o') base = 8; else if (*f == 'i') base = 0;
    v = strtoul(s, &end, base);
    if (end == s) break;
    s = end;
    if (skip) continue;
    if (longs) *va_arg(a, long *) = v; else *va_arg(a, int *) = v;
    count++;
  }
  va_end(a);
  return count;
}

int fscanf(FILE *f, const char *how, ...) { fputs("fscanf: nobody needed it so far\n", stderr); abort(); }

/* ---- the kernel */

int open(const char *name, int flags, ...) {
  va_list a;
  mode_t mode = 0;
  va_start(a, flags);
  if (flags & O_CREAT) mode = va_arg(a, int);
  va_end(a);
  return kernel(2, (long)name, flags, mode);
}
int creat(const char *name, mode_t mode) { return open(name, O_WRONLY | O_CREAT | O_TRUNC, mode); }
int close(int fd) { return kernel(3, fd, 0, 0); }
ssize_t read(int fd, void *p, size_t n) { return kernel(0, fd, (long)p, n); }
ssize_t write(int fd, const void *p, size_t n) { return kernel(1, fd, (long)p, n); }
off_t lseek(int fd, off_t to, int from) { return kernel(8, fd, to, from); }
int unlink(const char *name) { return kernel(87, (long)name, 0, 0); }
int rmdir(const char *name) { return kernel(84, (long)name, 0, 0); }
int mkdir(const char *name, mode_t mode) { return kernel(83, (long)name, mode, 0); }
int chdir(const char *name) { return kernel(80, (long)name, 0, 0); }
int rename(const char *from, const char *to) { return kernel(82, (long)from, (long)to, 0); }
int access(const char *name, int how) { return kernel(21, (long)name, how, 0); }
int chmod(const char *name, mode_t mode) { return kernel(90, (long)name, mode, 0); }
mode_t umask(mode_t mode) { return kernel(95, mode, 0, 0); }
int stat(const char *name, struct stat *s) { return kernel(4, (long)name, (long)s, 0); }
int fstat(int fd, struct stat *s) { return kernel(5, fd, (long)s, 0); }
int lstat(const char *name, struct stat *s) { return kernel(6, (long)name, (long)s, 0); }
int symlink(const char *to, const char *name) { return kernel(88, (long)to, (long)name, 0); }
ssize_t readlink(const char *name, char *to, size_t n) { return kernel(89, (long)name, (long)to, n); }
int isatty(int fd) { long s[8]; return kernel(16, fd, 0x5401, (long)s) == 0; }
int fcntl(int fd, int what, ...) { va_list a; long n; va_start(a, what); n = va_arg(a, long); va_end(a); return kernel(72, fd, what, n); }
int ioctl(int fd, unsigned long what, ...) { va_list a; long n; va_start(a, what); n = va_arg(a, long); va_end(a); return kernel(16, fd, what, n); }
int socket(int family, int type, int protocol) { return kernel(41, family, type, protocol); }
int connect(int fd, const struct sockaddr *to, socklen_t n) { return kernel(42, fd, (long)to, n); }
int ftruncate(int fd, off_t n) { return kernel(77, fd, n, 0); }
int dup(int fd) { return kernel(32, fd, 0, 0); }
int dup2(int fd, int to) { return kernel(33, fd, to, 0); }
int pipe(int *fds) { return kernel(22, (long)fds, 0, 0); }
pid_t getpid(void) { return kernel(39, 0, 0, 0); }
pid_t fork(void) { return kernel(57, 0, 0, 0); }
pid_t vfork(void) { return fork(); }
int execve(const char *name, char *const *argv, char *const *env) { return kernel(59, (long)name, (long)argv, (long)env); }
int execv(const char *name, char *const *argv) { return execve(name, argv, environ); }
int execvp(const char *name, char *const *argv) {
  char path[PATH_MAX];
  const char *p = getenv("PATH");
  if (strchr(name, '/') || !p) return execv(name, argv);
  while (*p) {
    size_t n = strcspn(p, ":");
    snprintf(path, sizeof path, "%.*s/%s", (int)n, p, name);
    execv(path, argv);
    p += n;
    if (*p) p++;
  }
  errno = ENOENT;
  return -1;
}
pid_t waitpid(pid_t p, int *status, int how) { return kernel(61, p, (long)status, how); }
pid_t wait(int *status) { return waitpid(-1, status, 0); }
char *getcwd(char *s, size_t n) {
  if (!s) s = malloc(n = PATH_MAX);
  return kernel(79, (long)s, n, 0) < 0 ? 0 : s;
}
DIR *opendir(const char *name) {
  int fd = open(name, O_RDONLY | 0200000);
  DIR *d;
  if (fd < 0) return 0;
  d = calloc(1, sizeof *d);
  d->fd = fd;
  return d;
}
struct dirent *readdir(DIR *d) {
  struct dirent *e;
  if (d->at == d->end) {
    d->at = 0;
    d->end = kernel(217, d->fd, (long)d->buffer, sizeof d->buffer);
    if (d->end <= 0) { d->end = 0; return 0; }
  }
  e = (struct dirent *)(d->buffer + d->at);
  d->at += e->d_reclen;
  return e;
}
int closedir(DIR *d) { int r = close(d->fd); free(d); return r; }
int getpagesize(void) { return 4096; }
long pathconf(const char *name, int what) { return PATH_MAX; }
unsigned int sleep(unsigned int n) { struct timespec t; t.tv_sec = n; t.tv_nsec = 0; kernel(35, (long)&t, 0, 0); return 0; }
char *realpath(const char *name, char *to) {      /* the kernel knows where a file is once it is open */
  char s[PATH_MAX], link[40];
  int fd = open(name, 010000000 | O_CLOEXEC);
  ssize_t n;
  if (fd < 0) return 0;
  sprintf(link, "/proc/self/fd/%d", fd);
  n = readlink(link, s, sizeof s - 1);
  close(fd);
  if (n < 0) return 0;
  s[n] = 0;
  return to ? strcpy(to, s) : strdup(s);
}
int mkstemps(char *name, int suffix) {
  static int n;
  char *p = name + strlen(name) - suffix - 6;
  int i, fd, v;
  do {
    v = getpid() * 1000 + n++;
    for (i = 5; i >= 0; i--, v /= 10) p[i] = '0' + v % 10;
    fd = open(name, O_RDWR | O_CREAT | O_EXCL, 0600);
  } while (fd < 0 && errno == EEXIST);
  return fd;
}
int mkstemp(char *name) { return mkstemps(name, 0); }

int gettimeofday(struct timeval *t, void *zone) { return kernel(96, (long)t, 0, 0); }
time_t time(time_t *t) { struct timeval v; gettimeofday(&v, 0); if (t) *t = v.tv_sec; return v.tv_sec; }
clock_t clock(void) { long t[2]; kernel(228, 2, (long)t, 0); return t[0] * 1000000 + t[1] / 1000; }
struct tm *gmtime(const time_t *t) {
  static struct tm r;
  long days = *t / 86400, s = *t % 86400, era, doe, yoe, doy, m;
  if (s < 0) { s += 86400; days--; }
  r.tm_sec = s % 60; r.tm_min = s / 60 % 60; r.tm_hour = s / 3600;
  r.tm_wday = (days % 7 + 11) % 7;
  days += 719468;               /* from the first of March, year 0 */
  era = days / 146097;
  doe = days - era * 146097;
  yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
  doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
  m = (5 * doy + 2) / 153;
  r.tm_mday = doy - (153 * m + 2) / 5 + 1;
  r.tm_mon = m < 10 ? m + 2 : m - 10;
  r.tm_year = yoe + era * 400 + (m >= 10) - 1900;
  return &r;
}
struct tm *localtime(const time_t *t) { return gmtime(t); }
char *asctime(const struct tm *t) {
  static char s[40];
  sprintf(s, "%.3s %.3s%3d %.2d:%.2d:%.2d %d\n", &"SunMonTueWedThuFriSat"[t->tm_wday * 3],
    &"JanFebMarAprMayJunJulAugSepOctNovDec"[t->tm_mon * 3], t->tm_mday, t->tm_hour, t->tm_min, t->tm_sec, 1900 + t->tm_year);
  return s;
}
char *ctime(const time_t *t) { return asctime(gmtime(t)); }

/* A handler would be called with its argument in a register, so none ever is. */
sighandler_t signal(int n, sighandler_t f) { return SIG_DFL; }
struct lconv *localeconv(void) { static struct lconv c = {".", "", ""}; return &c; }
char *setlocale(int which, const char *name) { return "C"; }
