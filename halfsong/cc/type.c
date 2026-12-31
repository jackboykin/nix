// Types, names, and the numbers of C

enum { VOID = 1, BOOL, CHAR, SHORT, INT, LONG, FLOAT, DOUBLE, POINTER, ARRAY, STRUCT, FUNCTION };
enum { T_KIND, T_SIZE, T_ALIGN, T_UNSIGNED, T_BASE, T_COUNT, T_FIELDS, T_REFERENCE, T_OLD, T_REST, T_UNION, T_BYTES = 88 };

// A member, or a parameter
enum { F_NEXT, F_TYPE, F_NAME, F_OFFSET, F_BIT, F_WIDTH, F_BYTES = 48 };

// What a name stands for
enum { OBJECT = 1, LOCAL, TYPENAME, CONSTANT, TAG,
  KEPT          // a static in a block: S_VALUE is the object
};
enum { S_KIND, S_TYPE, S_NAME, S_VALUE, S_BEFORE, S_NEXT, S_STATIC, S_DEFINED, S_NUMBER, S_BUFFER, S_START, S_END, S_USES, S_SEEN, S_LEVEL, S_WANTED, S_BYTES = 128 };

long t_void; long t_bool; long t_char; long t_uchar; long t_short; long t_ushort;
long t_int; long t_uint; long t_long; long t_ulong; long t_float; long t_double; long t_string;

long level;                     // how many blocks we are in; 0 is the whole file
long scope;                     // the names declared since the block began, newest first
long all_objects;
long numbers_used;

long new_type(long kind, long size, long align) {
  long *t = alloc(T_BYTES);
  t[T_KIND] = kind;
  t[T_SIZE] = size;
  t[T_ALIGN] = align;
  return t;
}

long whole(long kind, long size, long is_unsigned) {
  long *t = new_type(kind, size, size);
  t[T_UNSIGNED] = is_unsigned;
  return t;
}

long pointer_to(long *base) {
  long *t = base[T_REFERENCE];
  if (t) return t;
  t = whole(POINTER, 8, 1);
  t[T_BASE] = base;
  base[T_REFERENCE] = t;
  return t;
}

long array_of(long *base, long count) {        // -1: not known yet
  long *t = new_type(ARRAY, 0, base[T_ALIGN]);
  t[T_BASE] = base;
  t[T_COUNT] = count;
  if (count > 0) t[T_SIZE] = count * base[T_SIZE];
  return t;
}

long function_of(long *result) {
  long *t = new_type(FUNCTION, 1, 1);
  t[T_BASE] = result;
  return t;
}

long is_whole(long *t) { return t[T_KIND] >= BOOL && t[T_KIND] <= LONG; }
long is_real(long *t) { return t[T_KIND] == FLOAT || t[T_KIND] == DOUBLE; }
long is_number(long *t) { return t[T_KIND] >= BOOL && t[T_KIND] <= DOUBLE; }
long is_pointer(long *t) { return t[T_KIND] == POINTER; }

long types_start() {
  t_void = new_type(VOID, 1, 1);
  t_bool = whole(BOOL, 1, 1);
  t_char = whole(CHAR, 1, 0);
  t_uchar = whole(CHAR, 1, 1);
  t_short = whole(SHORT, 2, 0);
  t_ushort = whole(SHORT, 2, 1);
  t_int = whole(INT, 4, 0);
  t_uint = whole(INT, 4, 1);
  t_long = whole(LONG, 8, 0);
  t_ulong = whole(LONG, 8, 1);
  t_float = new_type(FLOAT, 4, 4);
  t_double = new_type(DOUBLE, 8, 8);
  t_string = pointer_to(t_char);
  return 0;
}

// ---- names

long declare(long *id, long kind, long type) {
  long *s = alloc(S_BYTES);
  s[S_KIND] = kind;
  s[S_TYPE] = type;
  s[S_NAME] = id;
  s[S_LEVEL] = level;
  s[S_NEXT] = scope;
  scope = s;
  if (kind == TAG) { s[S_BEFORE] = id[N_TAG]; id[N_TAG] = s; }
  else { s[S_BEFORE] = id[N_SYMBOL]; id[N_SYMBOL] = s; }
  return s;
}

long end_scope(long before) {
  long *s;
  long *id;
  while (scope != before) {
    s = scope;
    id = s[S_NAME];
    if (s[S_KIND] == TAG) id[N_TAG] = s[S_BEFORE];
    else id[N_SYMBOL] = s[S_BEFORE];
    scope = s[S_NEXT];
  }
  return 0;
}

long new_number() { numbers_used = numbers_used + 1; return numbers_used; }

// A place in memory with no name of its own, or one only its block knows
long new_object(long *id, long type) {
  long *s = alloc(S_BYTES);
  s[S_KIND] = OBJECT;
  s[S_TYPE] = type;
  s[S_NAME] = id;
  s[S_STATIC] = 1;
  s[S_NUMBER] = new_number();
  s[S_NEXT] = all_objects;
  all_objects = s;
  return s;
}

// ---- whole numbers

long below(long a, long b) {    // as unsigned ones
  if ((a ^ b) < 0) return b < 0;
  return a < b;
}

long shift_down(long a, long n) {
  if (n == 0) return a;
  return a >> n & ~(-1L << 64 - n);
}

long remainder;
long divide(long a, long b) {   // unsigned
  long q = 0;
  long r = 0;
  long i = 63;
  long high;
  while (i >= 0) {
    high = r < 0;
    r = r << 1 | a >> i & 1;
    if (high || !below(r, b)) { r = r - b; q = q | 1L << i; }
    i = i - 1;
  }
  remainder = r;
  return q;
}

long wrap(long v, long *t) {    // to what fits the type
  long n = t[T_SIZE];
  if (n >= 8) return v;
  if (t[T_KIND] == BOOL) return v != 0;
  n = 64 - n * 8;
  if (t[T_UNSIGNED]) return shift_down(v << n, n);
  return v << n >> n;
}

// ---- real numbers, as the bits of a double

enum { BIG = 80 };              // 32 bits in each
long big_a[BIG];
long big_b[BIG];

long big_scale(long *a, long by, long plus) {
  long i = 0;
  while (i < BIG) {
    plus = plus + a[i] * by;
    a[i] = plus & 0xFFFFFFFF;
    plus = shift_down(plus, 32);
    i = i + 1;
  }
  return 0;
}

long big_less(long *a, long *b) {
  long i = BIG - 1;
  while (i > 0 && a[i] == b[i]) i = i - 1;
  return a[i] < b[i];
}

long big_subtract(long *a, long *b) {
  long i = 0;
  long c = 0;
  while (i < BIG) {
    c = c + a[i] - b[i];
    a[i] = c & 0xFFFFFFFF;
    c = c >> 32;
    i = i + 1;
  }
  return 0;
}

long big_zero(long *a) {
  long i = 0;
  while (i < BIG) {
    if (a[i]) return 0;
    i = i + 1;
  }
  return 1;
}

// The double nearest to big_a / big_b. Halves or doubles until 1 <= a/b < 2, then
// takes one bit after another.
long real_quotient() {
  long e = 0;
  long bits = 0;
  long want = 54;
  if (big_zero(big_a)) return 0;
  while (big_less(big_a, big_b)) { big_scale(big_a, 2, 0); e = e - 1; }
  while (1) {
    big_scale(big_b, 2, 0);
    if (big_less(big_a, big_b)) break;
    e = e + 1;
  }
  big_scale(big_a, 2, 0);
  if (e < -1022) want = 54 + e + 1022;
  if (want < 0) return 0;
  while (want) {
    bits = bits << 1;
    if (!big_less(big_a, big_b)) { big_subtract(big_a, big_b); bits = bits | 1; }
    big_scale(big_a, 2, 0);
    want = want - 1;
  }
  if (bits & 1) if (!big_zero(big_a) || bits & 2) bits = bits + 1;
  bits = bits >> 1;
  if (e < -1022) return bits;
  if (bits >> 53) { bits = bits >> 1; e = e + 1; }
  if (e > 1023) return 0x7FFL << 52;
  return bits - (1L << 52) + (e + 1023 << 52);
}

long big_set(long *a, long v) {
  long i = 2;
  a[0] = v & 0xFFFFFFFF;
  a[1] = shift_down(v, 32);
  while (i < BIG) { a[i] = 0; i = i + 1; }
  return 0;
}

long real_from_text(char *s) {
  long point = 0;
  long e = 0;
  long n = 0;
  long negative = 0;
  long digits = 0;
  big_set(big_a, 0);
  big_set(big_b, 1);
  while (1) {
    if (s[0] == '.') point = 1;
    else {
      if (s[0] < '0' || s[0] > '9') break;
      if (digits < 40) {
        big_scale(big_a, 10, s[0] - '0');
        if (point) e = e - 1;
        if (digits || s[0] != '0') digits = digits + 1;
      } else if (!point) e = e + 1;
    }
    s = s + 1;
  }
  if ((s[0] | 32) == 'e') {
    s = s + 1;
    if (s[0] == '-') { negative = 1; s = s + 1; } else if (s[0] == '+') s = s + 1;
    while (s[0] >= '0' && s[0] <= '9') { n = n * 10 + s[0] - '0'; s = s + 1; }
    if (negative) n = -n;
    e = e + n;
  }
  if (e < -400) return 0;
  if (e > 310) return 0x7FFL << 52;
  while (e > 0) { big_scale(big_a, 10, 0); e = e - 1; }
  while (e < 0) { big_scale(big_b, 10, 0); e = e + 1; }
  return real_quotient();
}

long real_from_whole(long v, long is_unsigned) {
  long s = 0;
  if (v < 0 && !is_unsigned) { s = 1L << 63; v = -v; }
  big_set(big_a, v);
  big_set(big_b, 1);
  return s | real_quotient();
}

long whole_from_real(long r) {
  long e = (r >> 52 & 0x7FF) - 1075;
  long v = r & (1L << 52) - 1 | 1L << 52;
  if (e < -52) return 0;
  if (e > 11) return 1L << 63;
  if (e < 0) v = v >> -e; else v = v << e;
  if (r < 0) return -v;
  return v;
}

long single_from_real(long r) { // the bits of the nearest float
  long s = r >> 32 & 0x80000000;
  long e = (r >> 52 & 0x7FF) - 896;
  long v = r & (1L << 52) - 1;
  long n = 29;
  if (e == 1151) return s | 0x7F800000 | v >> 29;
  if (e <= 0) {
    if (e < -24) return s;
    v = v | 1L << 52;
    n = 30 - e;
    e = 0;
  }
  s = (e << 23) + (v >> n) | s;
  v = v & (1L << n) - 1;
  if (v > 1L << n - 1 || v == 1L << n - 1 && s & 1) s = s + 1;
  return s;
}

long real_from_single(long s) {
  long e = s >> 23 & 0xFF;
  long v = s & 0x7FFFFF;
  long sign_bit = s >> 31 << 63;
  if (e == 255) return sign_bit | 0x7FFL << 52 | v << 29;
  if (e == 0) {
    if (v == 0) return sign_bit;
    e = 1;
    while (!(v >> 23)) { v = v << 1; e = e - 1; }
    v = v & 0x7FFFFF;
  }
  return sign_bit | e + 896 << 52 | v << 29;
}
