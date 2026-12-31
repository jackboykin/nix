// Names: the same text is always at the same address.

enum { N_TEXT, N_LENGTH, N_NEXT, N_MORE, N_SIZE = 64 };         // what is more is up to who asks
enum { NAMES = 65536 };
long names[NAMES];

// Text as one value: where it is, and its length above that
long text(char *s, long n) { return s + (n << 32); }

long intern(char *s, long n) {
  long h = 5381;
  long i = 0;
  long *id;
  while (i < n) {
    h = h * 33 + s[i] & 0xFFFFFFF;
    i = i + 1;
  }
  h = (h ^ h >> 12) & NAMES - 1;
  id = names[h];
  while (id) {
    if (id[N_LENGTH] == n) if (same(id[N_TEXT], s, n)) return id;
    id = id[N_NEXT];
  }
  id = alloc(N_SIZE);
  id[N_TEXT] = alloc(n + 1);
  copy(id[N_TEXT], s, n);
  id[N_LENGTH] = n;
  id[N_NEXT] = names[h];
  names[h] = id;
  return id;
}

long named(char *s) { return intern(s, length(s)); }

