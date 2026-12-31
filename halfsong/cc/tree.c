// Expressions. Each has a type; those that name a place in memory are AT or BITS.
// The operators of two values are their own signs: '+', SHL, AND.

enum {
  VALUE = 2000,   // a whole number, or an address that is one
  REAL,           // the bits of a double, also for a float
  GLOBAL,         // the address of a symbol, and some way on
  FRAME,          // the address of a local
  AT,             // what is at an address
  BITS,           // some bits of what is there
  CAST, NEGATE, FLIP, NOT,
  ASSIGN,
  CHOOSE,         // ? :
  CALL, ARGUMENT  // arguments are linked through RIGHT, the last one first
};
enum { E_OP, E_TYPE, E_LEFT, E_RIGHT, E_VALUE, E_MORE, E_WORDS };

enum { TREES = 20000000 };
long trees[TREES];
long trees_top;
long trees_start;

long node(long op, long type, long left, long right, long value) {
  long i = trees_top;
  trees_top = i + E_WORDS;
  if (trees_top > TREES) wrong("too large an expression");
  trees[i] = op;
  trees[i + 1] = type;
  trees[i + 2] = left;
  trees[i + 3] = right;
  trees[i + 4] = value;
  trees[i + 5] = 0;
  return trees_start + i * 8;
}

long frame;                     // bytes of locals so far
long frame_most;

long new_local(long size, long align) {
  frame = frame + size + align - 1 & -align;
  return -frame;
}

long number(long v, long t) { return node(VALUE, t, 0, 0, wrap(v, t)); }

long retyped(long *n, long t) {
  long *m = node(n[E_OP], t, n[E_LEFT], n[E_RIGHT], n[E_VALUE]);
  m[E_MORE] = n[E_MORE];
  return m;
}

long is_op(long *n, long op) { return n[E_OP] == op; }
long is_value(long *n) { return n[E_OP] == VALUE; }

long at(long address, long t) { return node(AT, t, address, 0, 0); }

// A struct is always handled by its address
long address_of(long *n) {
  long *t = n[E_TYPE];
  if (n[E_OP] == AT) return retyped(n[E_LEFT], pointer_to(t));
  if (t[T_KIND] == STRUCT) return node(CAST, pointer_to(t), n, 0, 0);
  wrong("this has no address");
  return 0;
}

// Arrays and functions stand for their address
long decay(long *n) {
  long *t = n[E_TYPE];
  if (t[T_KIND] == ARRAY) return retyped(address_of(n), pointer_to(t[T_BASE]));
  if (t[T_KIND] == FUNCTION) return address_of(n);
  return n;
}

long binary(long op, long *a, long *b);

long convert(long *n, long *t) {
  long *from;
  long v;
  n = decay(n);
  from = n[E_TYPE];
  if (from == t) return n;
  if (t[T_KIND] == VOID) return node(CAST, t, n, 0, 0);
  if (t[T_KIND] == STRUCT || from[T_KIND] == STRUCT) {
    if (t[T_KIND] == from[T_KIND] && t[T_SIZE] == from[T_SIZE]) return n;
    wrong("a struct does not fit here");
  }
  if (from[T_KIND] == VOID) wrong("there is no value here");
  if (t[T_KIND] == BOOL && !is_value(n)) return retyped(binary(NE, n, number(0, t_int)), t);
  if (is_value(n)) {
    v = n[E_VALUE];
    if (!is_real(t)) return number(v, t);
    v = real_from_whole(v, from[T_UNSIGNED]);
    if (t[T_KIND] == FLOAT) v = real_from_single(single_from_real(v));
    return node(REAL, t, 0, 0, v);
  }
  if (is_op(n, REAL)) {
    v = n[E_VALUE];
    if (is_whole(t)) return number(whole_from_real(v), t);
    if (t[T_KIND] == FLOAT) v = real_from_single(single_from_real(v));
    return node(REAL, t, 0, 0, v);
  }
  if (t[T_SIZE] == 8 && (is_op(n, GLOBAL) || is_op(n, FRAME)) && !is_real(t)) return retyped(n, t);
  return node(CAST, t, n, 0, 0);
}

long promote(long *n) {         // anything smaller than an int is one
  long *t = n[E_TYPE];
  long *f;
  if (is_op(n, BITS)) {
    f = n[E_VALUE];
    if (f[F_WIDTH] < 32 || f[F_WIDTH] == 32 && !t[T_UNSIGNED]) return convert(n, t_int);
  }
  if (is_whole(t)) if (t[T_KIND] < INT) return convert(n, t_int);
  return n;
}

long common(long *a, long *b) { // the type two numbers meet in
  if (a[T_KIND] == DOUBLE || b[T_KIND] == DOUBLE) return t_double;
  if (a[T_KIND] == FLOAT || b[T_KIND] == FLOAT) return t_float;
  if (a[T_KIND] < b[T_KIND]) return b;
  if (a[T_KIND] > b[T_KIND]) return a;
  if (a[T_UNSIGNED]) return a;
  return b;
}

long is_compare(long op) {
  return op == '<' || op == '>' || op == LE || op == GE || op == EQ || op == NE;
}

long compute(long op, long a, long b, long *t) {        // two whole numbers of a type
  long less;
  if (op == '+') return a + b;
  if (op == '-') return a - b;
  if (op == '*') return a * b;
  if (op == '&') return a & b;
  if (op == '|') return a | b;
  if (op == '^') return a ^ b;
  if (op == SHL) return a << b;
  if (op == SHR) { if (t[T_UNSIGNED]) return shift_down(a, b & 63); return a >> b; }
  if (op == '/' || op == '%') {
    if (b == 0) wrong("division by zero");
    if (t[T_UNSIGNED]) {
      a = divide(a, b);
      if (op == '/') return a;
      return remainder;
    }
    if (b == -1) { if (op == '/') return -a; return 0; }
    if (op == '/') return a / b;
    return a % b;
  }
  if (op == EQ) return a == b;
  if (op == NE) return a != b;
  less = a < b;
  if (t[T_UNSIGNED]) less = below(a, b);
  if (op == '<') return less;
  if (op == GE) return !less;
  if (op == LE) return less || a == b;
  return !less && a != b;
}

long truth(long *n) {           // 0 or 1 if it is known, else 2
  n = decay(n);
  if (is_op(n, VALUE)) return n[E_VALUE] != 0;
  if (is_op(n, REAL)) return n[E_VALUE] << 1 != 0;
  if (is_op(n, GLOBAL) || is_op(n, FRAME)) return 1;
  return 2;
}

// An address, some bytes on
long further(long *n, long by) {
  long *r;
  if (by == 0) return n;
  if (is_op(n, VALUE) || is_op(n, GLOBAL) || is_op(n, FRAME)) {
    n = retyped(n, n[E_TYPE]);
    n[E_VALUE] = n[E_VALUE] + by;
    return n;
  }
  r = n[E_RIGHT];
  if (is_op(n, '+')) if (is_op(r, VALUE)) return node('+', n[E_TYPE], n[E_LEFT], number(r[E_VALUE] + by, t_long), 0);
  return node('+', n[E_TYPE], n, number(by, t_long), 0);
}

long add_pointer(long op, long *p, long *i) {   // i in units of what p points to
  long *t = p[E_TYPE];
  long *base = t[T_BASE];
  long size = base[T_SIZE];
  i = convert(promote(i), t_long);
  if (is_value(i)) {
    if (op == '-') return further(p, -(i[E_VALUE] * size));
    return further(p, i[E_VALUE] * size);
  }
  if (size != 1) i = binary('*', i, number(size, t_long));
  return node(op, t, p, i, 0);
}

long binary(long op, long *a, long *b) {
  long *t;
  long *u;
  long k;
  if (op == ',') return node(',', b[E_TYPE], a, b, 0);
  a = decay(a);
  b = decay(b);
  if (op == AND || op == OR) {
    k = truth(a);
    if (k < 2) {
      if (k == (op == OR)) return number(k, t_int);
      k = truth(b);
      if (k < 2) return number(k, t_int);
      return binary(NE, b, number(0, t_int));
    }
    return node(op, t_int, a, b, 0);
  }
  a = promote(a);
  b = promote(b);
  t = a[E_TYPE];
  u = b[E_TYPE];
  if (t[T_KIND] == STRUCT || u[T_KIND] == STRUCT) wrong("a struct is not a number");
  if (is_pointer(t) || is_pointer(u)) {
    if (op == '+') {
      if (is_pointer(t)) return add_pointer(op, a, b);
      return add_pointer(op, b, a);
    }
    if (op == '-') {
      if (!is_pointer(u)) return add_pointer(op, a, b);
      u = t[T_BASE];
      a = binary('-', convert(a, t_long), convert(b, t_long));
      return binary('/', a, number(u[T_SIZE], t_long));
    }
    if (!is_compare(op)) wrong("not with a pointer");
    if (is_pointer(t)) b = convert(b, t); else { a = convert(a, u); t = u; }
  }
  else if (op == SHL || op == SHR) b = convert(b, t_int);
  else {
    t = common(t, u);
    a = convert(a, t);
    b = convert(b, t);
  }
  u = t;
  if (is_compare(op)) u = t_int;
  if (is_value(a) && is_value(b)) return number(compute(op, a[E_VALUE], b[E_VALUE], t), u);
  if (op == '-' && is_op(a, GLOBAL) && is_op(b, GLOBAL) && a[E_MORE] == b[E_MORE]) return number(a[E_VALUE] - b[E_VALUE], u);
  if ((op == '+' || op == '-') && is_value(b)) if (is_op(a, GLOBAL)) {
    if (op == '-') return further(a, -b[E_VALUE]);
    return further(a, b[E_VALUE]);
  }
  if (is_real(t)) if (op == '%' || op == '&' || op == '|' || op == '^' || op == SHL || op == SHR) wrong("not with a real number");
  return node(op, u, a, b, 0);
}

long unary(long op, long *n) {
  long *t;
  long k;
  if (op == NOT) {
    n = decay(n);
    k = truth(n);
    if (k < 2) return number(!k, t_int);
    return node(NOT, t_int, n, 0, 0);
  }
  n = promote(n);
  t = n[E_TYPE];
  if (!is_number(t)) wrong("this is not a number");
  if (op == NEGATE) {
    if (is_value(n)) return number(-n[E_VALUE], t);
    if (is_op(n, REAL)) return node(REAL, t, 0, 0, n[E_VALUE] ^ 1L << 63);
  } else {
    if (is_real(t)) wrong("not with a real number");
    if (is_value(n)) return number(~n[E_VALUE], t);
  }
  return node(op, t, n, 0, 0);
}

long assign(long *to, long *from) {
  if (!is_op(to, AT) && !is_op(to, BITS)) wrong("cannot assign to this");
  return node(ASSIGN, to[E_TYPE], to, convert(from, to[E_TYPE]), 0);
}

long is_steady(long *address) {         // reading it twice is reading it once
  return is_op(address, FRAME) || is_op(address, GLOBAL) || is_op(address, VALUE);
}

// a op= b, with whatever finds a done only once
long update(long op, long *to, long b) {
  long *place = to[E_LEFT];
  long *t = place[E_TYPE];
  long *kept;
  if (!is_op(to, AT) && !is_op(to, BITS)) wrong("cannot assign to this");
  if (is_steady(place)) return assign(to, binary(op, to, b));
  kept = at(node(FRAME, pointer_to(t), 0, 0, new_local(8, 8)), t);
  to = node(to[E_OP], to[E_TYPE], kept, 0, to[E_VALUE]);
  return binary(',', assign(kept, place), assign(to, binary(op, to, b)));
}

long choose(long *c, long *a, long *b) {
  long *t;
  long *u;
  long *n;
  long k = truth(c);
  a = decay(a);
  b = decay(b);
  t = a[E_TYPE];
  u = b[E_TYPE];
  if (is_number(t) && is_number(u)) {
    a = promote(a);
    b = promote(b);
    t = common(a[E_TYPE], b[E_TYPE]);
  }
  else if (t[T_KIND] == VOID || u[T_KIND] == VOID) t = t_void;
  else if (is_pointer(t) && is_pointer(u)) {
    if (is_value(a)) t = u;
    else if (!is_value(b)) { n = u[T_BASE]; if (n[T_KIND] == VOID) t = u; }
  }
  else if (is_pointer(u)) t = u;
  a = convert(a, t);
  b = convert(b, t);
  if (k == 1) return a;
  if (k == 0) return b;
  n = node(CHOOSE, t, decay(c), a, 0);
  n[E_MORE] = b;
  return n;
}
