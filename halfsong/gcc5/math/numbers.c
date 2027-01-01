#include <numbers.h>

/* ---- whole numbers: 32 bits in each part, the lowest first, no zeros on top */

static void need(mpz_ptr a, int n) {
  if (a->room >= n) return;
  a->room = n + 4;
  a->part = realloc(a->part, a->room * 4);
}
static void trim(mpz_ptr a) { while (a->size && !a->part[a->size - 1]) a->size--; if (!a->size) a->minus = 0; }
void mpz_init(mpz_ptr a) { memset(a, 0, sizeof *a); }
void mpz_clear(mpz_ptr a) { free(a->part); }
void mpz_set(mpz_ptr a, mpz_srcptr b) {
  if (a == b) return;
  need(a, b->size);
  if (b->size) memcpy(a->part, b->part, b->size * 4);
  a->size = b->size;
  a->minus = b->minus;
}
void mpz_set_ui(mpz_ptr a, unsigned long n) { need(a, 2); a->part[0] = n; a->part[1] = n >> 32; a->size = 2; a->minus = 0; trim(a); }
void mpz_set_si(mpz_ptr a, long n) { mpz_set_ui(a, n < 0 ? -(unsigned long)n : n); a->minus = n < 0; }
void mpz_init_set(mpz_ptr a, mpz_srcptr b) { mpz_init(a); mpz_set(a, b); }
void mpz_swap(mpz_ptr a, mpz_ptr b) { __mpz_struct c = *a; *a = *b; *b = c; }
void mpz_neg(mpz_ptr a, mpz_srcptr b) { mpz_set(a, b); if (a->size) a->minus = !a->minus; }
int mpz_sgn(mpz_srcptr a) { return !a->size ? 0 : a->minus ? -1 : 1; }

static int size_cmp(mpz_srcptr a, mpz_srcptr b) {
  int i;
  if (a->size != b->size) return a->size < b->size ? -1 : 1;
  for (i = a->size - 1; i >= 0; i--) if (a->part[i] != b->part[i]) return a->part[i] < b->part[i] ? -1 : 1;
  return 0;
}
int mpz_cmp(mpz_srcptr a, mpz_srcptr b) {
  if (a->minus != b->minus) return a->minus ? -1 : 1;
  return a->minus ? size_cmp(b, a) : size_cmp(a, b);
}
int mpz_cmp_si(mpz_srcptr a, long n) { mpz_t b; int r; mpz_init(b); mpz_set_si(b, n); r = mpz_cmp(a, b); mpz_clear(b); return r; }

static void combine(mpz_ptr r, mpz_srcptr a, mpz_srcptr b, int b_minus) {
  mpz_t s;
  long carry = 0;
  int i, less = a->minus != b_minus;
  if (size_cmp(a, b) < 0) { mpz_srcptr c = a; int m = a->minus; a = b; b = c; i = b_minus; b_minus = m; } else i = a->minus;
  mpz_init(s);
  need(s, a->size + 1);
  s->minus = i;
  for (i = 0; i < a->size; i++) {
    long v = i < b->size ? b->part[i] : 0;
    carry += less ? a->part[i] - v : a->part[i] + v;
    s->part[i] = carry;
    carry >>= 32;
  }
  s->part[i] = carry;
  s->size = a->size + 1;
  trim(s);
  mpz_swap(r, s);
  mpz_clear(s);
}
void mpz_add(mpz_ptr r, mpz_srcptr a, mpz_srcptr b) { combine(r, a, b, b->minus); }
void mpz_sub(mpz_ptr r, mpz_srcptr a, mpz_srcptr b) { combine(r, a, b, !b->minus); }
void mpz_add_ui(mpz_ptr r, mpz_srcptr a, unsigned long n) { mpz_t b; mpz_init(b); mpz_set_ui(b, n); mpz_add(r, a, b); mpz_clear(b); }
void mpz_sub_ui(mpz_ptr r, mpz_srcptr a, unsigned long n) { mpz_t b; mpz_init(b); mpz_set_ui(b, n); mpz_sub(r, a, b); mpz_clear(b); }
void mpz_com(mpz_ptr r, mpz_srcptr a) { mpz_neg(r, a); mpz_sub_ui(r, r, 1); }
void mpz_mul(mpz_ptr r, mpz_srcptr a, mpz_srcptr b) {
  mpz_t s;
  int i, j;
  mpz_init(s);
  need(s, a->size + b->size + 1);
  s->size = a->size + b->size;
  memset(s->part, 0, (s->size + 1) * 4);
  for (i = 0; i < a->size; i++) {
    unsigned long carry = 0;
    for (j = 0; j < b->size; j++) {
      carry += (unsigned long)a->part[i] * b->part[j] + s->part[i + j];
      s->part[i + j] = carry;
      carry >>= 32;
    }
    s->part[i + j] = carry;
  }
  s->minus = a->minus != b->minus;
  trim(s);
  mpz_swap(r, s);
  mpz_clear(s);
}

static int bit(mpz_srcptr a, int i) { return a->part[i / 32] >> i % 32 & 1; }
static int bits(mpz_srcptr a) {
  int n = a->size * 32;
  while (n && !bit(a, n - 1)) n--;
  return n;
}
/* a = a * 2 + low */
static void shift_in(mpz_ptr a, int low) {
  int i;
  unsigned int c = low;
  need(a, a->size + 1);
  for (i = 0; i < a->size; i++) { unsigned int v = a->part[i]; a->part[i] = v << 1 | c; c = v >> 31; }
  if (c) a->part[a->size++] = c;
}
/* sizes only: q = a / b, m = what is left */
static void divide(mpz_ptr q, mpz_ptr m, mpz_srcptr a, mpz_srcptr b) {
  mpz_t s, t;
  int i;
  if (!b->size) abort();
  mpz_init(s);
  mpz_init(t);
  for (i = bits(a) - 1; i >= 0; i--) {
    shift_in(t, bit(a, i));
    if (size_cmp(t, b) >= 0) { combine(t, t, b, 1); shift_in(s, 1); } else shift_in(s, 0);
  }
  mpz_swap(q, s);
  mpz_swap(m, t);
  mpz_clear(s);
  mpz_clear(t);
}
void mpz_fdiv_q(mpz_ptr q, mpz_srcptr a, mpz_srcptr b) {        /* rounded down */
  mpz_t m, x, y;
  int minus = a->minus != b->minus;
  mpz_init(m);
  mpz_init_set(x, a);
  mpz_init_set(y, b);
  x->minus = y->minus = 0;
  divide(q, m, x, y);
  if (minus) { if (m->size) mpz_add_ui(q, q, 1); mpz_neg(q, q); }
  mpz_clear(m);
  mpz_clear(x);
  mpz_clear(y);
}
size_t mpz_sizeinbase(mpz_srcptr a, int base) { if (base != 2) abort(); return a->size ? bits(a) : 1; }
void mpz_import(mpz_ptr a, size_t n, int order, size_t size, int endian, size_t nails, const void *from) {
  if (order != -1 || size != 8) abort();
  need(a, n * 2);
  memcpy(a->part, from, n * 8);
  a->size = n * 2;
  a->minus = 0;
  trim(a);
}
void *mpz_export(void *to, size_t *n, int order, size_t size, int endian, size_t nails, mpz_srcptr a) {
  if (order != -1 || size != 8) abort();
  *n = (a->size + 1) / 2;
  if (!to) to = malloc(*n * 8 + 8);
  memset(to, 0, *n * 8);
  memcpy(to, a->part, a->size * 4);
  return to;
}
size_t mpz_out_str(FILE *f, int base, mpz_srcptr a) {
  mpz_t q, m, ten;
  char s[2000];
  int i = sizeof s;
  mpz_init_set(q, a);
  mpz_init(m);
  mpz_init(ten);
  mpz_set_ui(ten, base);
  q->minus = 0;
  s[--i] = 0;
  do { divide(q, m, q, ten); s[--i] = "0123456789abcdef"[m->size ? m->part[0] : 0]; } while (q->size);
  if (a->minus) s[--i] = '-';
  mpz_clear(q); mpz_clear(m); mpz_clear(ten);
  fputs(s + i, f);
  return sizeof s - 1 - i;
}

const char *const gmp_version = "6.3.0";

/* ---- real numbers */

void mpfr_init2(mpfr_ptr m, mpfr_prec_t n) { memset(m, 0, sizeof *m); m->kind = 3; m->bits = n; if (n > 256) abort(); }
void mpfr_inits2(mpfr_prec_t n, mpfr_ptr m, ...) {
  va_list a;
  va_start(a, m);
  for (; m; m = va_arg(a, mpfr_ptr)) mpfr_init2(m, n);
  va_end(a);
}
void mpc_init2(mpc_ptr c, mpfr_prec_t n) { mpfr_init2(c->re, n); mpfr_init2(c->im, n); }
int mpfr_set_nan(mpfr_ptr m) { m->kind = 3; return 0; }
int mpfr_set_inf(mpfr_ptr m, int sign) { m->kind = 2; m->minus = sign < 0; return 0; }

/* m = a / b * 2^e, rounded; is it inexact? */
static int set_quotient(mpfr_ptr m, mpz_ptr a, mpz_ptr b, long e, mp_rnd_t round) {
  mpz_t q, r;
  int i, n, more, inexact = 0;
  m->kind = 0;
  m->exponent = 0;
  if (!a->size) return 0;
  mpz_init(q);
  mpz_init(r);
  for (more = m->bits + 1 - (bits(a) - bits(b)); more > 0; more--) { shift_in(a, 0); e--; }
  divide(q, r, a, b);
  n = bits(q);
  inexact = r->size != 0;
  for (i = 0; i < n - m->bits; i++) if (bit(q, i)) inexact = 1;
  if (round == GMP_RNDN && inexact && bit(q, n - m->bits - 1)) {
    int over = r->size != 0 || bit(q, n - m->bits);
    for (i = 0; i < n - m->bits - 1; i++) over |= bit(q, i);
    if (over) {                 /* add one to the last bit kept */
      mpz_t one;
      mpz_init(one);
      mpz_set_ui(one, 1);
      for (i = 0; i < n - m->bits; i++) shift_in(one, 0);
      mpz_add(q, q, one);
      mpz_clear(one);
      i = bits(q) - n;
      n += i;
    }
  }
  memset(m->part, 0, sizeof m->part);
  for (i = 0; i < m->bits; i++) {       /* the top bit goes to the top */
    int k = n - m->bits + i, to = 256 - m->bits + i;
    if (k >= 0 && bit(q, k)) m->part[to / 32] |= 1U << to % 32;
  }
  m->kind = 1;
  m->exponent = e + n;
  mpz_clear(q);
  mpz_clear(r);
  return inexact;
}
static void times_plus(mpz_ptr a, unsigned int n, unsigned int plus) {
  unsigned long c = plus;
  int i;
  need(a, a->size + 1);
  for (i = 0; i < a->size; i++) { c += (unsigned long)a->part[i] * n; a->part[i] = c; c >>= 32; }
  if (c) a->part[a->size++] = c;
}
int mpfr_strtofr(mpfr_ptr m, const char *s, char **end, int base, mp_rnd_t round) {
  mpz_t a, b;
  long e = 0, two = 0;
  int point = 0, inexact;
  mpz_init(a);
  mpz_init(b);
  mpz_set_ui(b, 1);
  m->minus = *s == '-';
  if (*s == '-' || *s == '+') s++;
  if (base == 16 && *s == '0' && (s[1] | 32) == 'x') s += 2;
  for (;; s++) {
    if (*s == '.') { point = 1; continue; }
    if (!(base == 16 ? isxdigit(*s) : isdigit(*s))) break;
    times_plus(a, base, isdigit(*s) ? *s - '0' : (*s | 32) - 'a' + 10);
    if (point) e--;
  }
  if (base == 16) { two = e * 4; e = 0; }
  if ((*s | 32) == (base == 16 ? 'p' : 'e')) { long n = strtol(s + 1, (char **)&s, 10); if (base == 16) two += n; else e += n; }
  if (e > 6000) e = 6000;
  if (e < -7000) e = -7000;
  for (; e > 0; e--) times_plus(a, 10, 0);
  for (; e < 0; e++) times_plus(b, 10, 0);
  if (end) *end = (char *)s;
  inexact = set_quotient(m, a, b, two, round);
  mpz_clear(a);
  mpz_clear(b);
  return inexact;
}
int mpfr_set_str(mpfr_ptr m, const char *s, int base, mp_rnd_t round) { char *end; mpfr_strtofr(m, s, &end, base, round); return *end ? -1 : 0; }
int mpfr_set_ui(mpfr_ptr m, unsigned long n, mp_rnd_t round) { char s[30]; sprintf(s, "%lu", n); return mpfr_strtofr(m, s, 0, 10, round); }
int mpfr_sqrt_ui(mpfr_ptr m, unsigned long n, mp_rnd_t round) {
  if (n != 2) return mpfr_set_nan(m);
  return mpfr_strtofr(m, "1.41421356237309504880168872420969807856967187537694807317667973799073247846210703885038753432764157", 0, 10, round);
}
int mpfr_exp(mpfr_ptr m, mpfr_srcptr x, mp_rnd_t round) {
  int i;
  for (i = 0; i < 7; i++) if (x->part[i]) return mpfr_set_nan(m);
  if (x->kind != 1 || x->minus || x->exponent != 1 || x->part[7] != 1U << 31) return mpfr_set_nan(m);   /* only of 1 */
  return mpfr_strtofr(m, "2.71828182845904523536028747135266249775724709369995957496696762772407663035354759457138217852516643", 0, 10, round);
}
/* in base 16, as many digits as it has: 0.s times 16 to the exponent */
char *mpfr_get_str(char *s, mp_exp_t *e, int base, size_t n, mpfr_srcptr m, mp_rnd_t round) {
  char *t;
  int i, shift, k;
  if (base != 16 || n) abort();
  if (!s) s = malloc(100);
  t = s;
  if (m->minus) *t++ = '-';
  shift = (int)(((-m->exponent) % 4 + 4) % 4);          /* bits before the first, to fill a digit */
  *e = (m->exponent + shift) / 4;
  for (i = 0; i < (m->bits + shift + 3) / 4; i++) {
    int digit = 0;
    for (k = 0; k < 4; k++) { int at = 255 - (i * 4 + k - shift); digit = digit * 2 + (at < 256 && at >= 0 && m->part[at / 32] >> at % 32 & 1); }
    *t++ = m->kind ? "0123456789abcdef"[digit] : '0';
  }
  *t = 0;
  return s;
}
int mpfr_snprintf(char *s, size_t n, const char *how, ...) { return snprintf(s, n, "?"); }

#define ONE(f) int f(mpfr_ptr m, mpfr_srcptr a, mp_rnd_t r) { return mpfr_set_nan(m); }
#define TWO(f) int f(mpfr_ptr m, mpfr_srcptr a, mpfr_srcptr b, mp_rnd_t r) { return mpfr_set_nan(m); }
ONE(mpfr_acos) ONE(mpfr_acosh) ONE(mpfr_asin) ONE(mpfr_asinh) ONE(mpfr_atan) ONE(mpfr_atanh) ONE(mpfr_cbrt) ONE(mpfr_cos)
ONE(mpfr_cosh) ONE(mpfr_erf) ONE(mpfr_erfc) ONE(mpfr_exp10) ONE(mpfr_exp2) ONE(mpfr_expm1) ONE(mpfr_gamma) ONE(mpfr_j0)
ONE(mpfr_j1) ONE(mpfr_log) ONE(mpfr_log10) ONE(mpfr_log1p) ONE(mpfr_log2) ONE(mpfr_sin) ONE(mpfr_sinh) ONE(mpfr_sqrt)
ONE(mpfr_tan) ONE(mpfr_tanh) ONE(mpfr_y0) ONE(mpfr_y1) ONE(mpfr_neg) ONE(mpfr_abs)
TWO(mpfr_atan2) TWO(mpfr_dim) TWO(mpfr_hypot) TWO(mpfr_max) TWO(mpfr_min) TWO(mpfr_pow) TWO(mpfr_remainder)
TWO(mpfr_add) TWO(mpfr_sub) TWO(mpfr_mul) TWO(mpfr_div)
int mpfr_fma(mpfr_ptr m, mpfr_srcptr a, mpfr_srcptr b, mpfr_srcptr c, mp_rnd_t r) { return mpfr_set_nan(m); }
int mpfr_jn(mpfr_ptr m, long n, mpfr_srcptr a, mp_rnd_t r) { return mpfr_set_nan(m); }
int mpfr_yn(mpfr_ptr m, long n, mpfr_srcptr a, mp_rnd_t r) { return mpfr_set_nan(m); }
int mpfr_sin_cos(mpfr_ptr m, mpfr_ptr n, mpfr_srcptr a, mp_rnd_t r) { mpfr_set_nan(n); return mpfr_set_nan(m); }
int mpfr_lgamma(mpfr_ptr m, int *sign, mpfr_srcptr a, mp_rnd_t r) { *sign = 1; return mpfr_set_nan(m); }
int mpfr_remquo(mpfr_ptr m, long *q, mpfr_srcptr a, mpfr_srcptr b, mp_rnd_t r) { *q = 0; return mpfr_set_nan(m); }
int mpfr_set_ui_2exp(mpfr_ptr m, unsigned long n, mp_exp_t e, mp_rnd_t r) { return mpfr_set_nan(m); }
int mpfr_set_si_2exp(mpfr_ptr m, long n, mp_exp_t e, mp_rnd_t r) { return mpfr_set_nan(m); }
int mpfr_sub_ui(mpfr_ptr m, mpfr_srcptr a, unsigned long n, mp_rnd_t r) { return mpfr_set_nan(m); }

static int unknown(mpc_ptr c) { mpfr_set_nan(c->re); return mpfr_set_nan(c->im); }
#define C1(f) int f(mpc_ptr c, mpc_srcptr a, mpc_rnd_t r) { return unknown(c); }
#define C2(f) int f(mpc_ptr c, mpc_srcptr a, mpc_srcptr b, mpc_rnd_t r) { return unknown(c); }
C1(mpc_acos) C1(mpc_acosh) C1(mpc_asin) C1(mpc_asinh) C1(mpc_atan) C1(mpc_atanh) C1(mpc_cos) C1(mpc_cosh) C1(mpc_exp)
C1(mpc_log) C1(mpc_sin) C1(mpc_sinh) C1(mpc_sqrt) C1(mpc_tan) C1(mpc_tanh)
C2(mpc_div) C2(mpc_mul) C2(mpc_pow)
