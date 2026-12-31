/* What GCC takes for granted beside a C library: C++'s memory, and sums too wide for
   the machine. C++ knows these by the names here. */
#include <libc.h>

void *_Znwm(size_t n) { void *p = malloc(n ? n : 1); if (!p) abort(); return p; }
void *_Znam(size_t n) { return _Znwm(n); }
void _ZdlPv(void *p) { free(p); }
void _ZdaPv(void *p) { free(p); }
void _ZdlPvm(void *p, size_t n) { free(p); }
void _ZdaPvm(void *p, size_t n) { free(p); }
void __cxa_pure_virtual(void) { abort(); }
void *__dso_handle;
int __cxa_atexit(void (*f)(void *), void *p, void *d) { return 0; }     /* nothing is taken down at the end */

typedef unsigned int wide __attribute__((mode(TI)));
typedef int swide __attribute__((mode(TI)));

static wide divide(wide a, wide b, wide *rest) {
  wide q = 0, r = 0;
  int i;
  if (!(a >> 64) && !(b >> 64)) { *rest = (unsigned long)a % (unsigned long)b; return (unsigned long)a / (unsigned long)b; }
  for (i = 127; i >= 0; i--) {
    int over = r >> 127;
    r = r << 1 | (a >> i & 1);
    if (over || r >= b) { r -= b; q |= (wide)1 << i; }
  }
  *rest = r;
  return q;
}
wide __udivti3(wide a, wide b) { wide r; return divide(a, b, &r); }
wide __umodti3(wide a, wide b) { wide r; divide(a, b, &r); return r; }
swide __divti3(swide a, swide b) {
  wide r, q = divide(a < 0 ? -(wide)a : a, b < 0 ? -(wide)b : b, &r);
  return (a < 0) != (b < 0) ? -q : q;
}
swide __modti3(swide a, swide b) { wide r; divide(a < 0 ? -(wide)a : a, b < 0 ? -(wide)b : b, &r); return a < 0 ? -r : r; }
int __popcountdi2(unsigned long n) { int c = 0; for (; n; n &= n - 1) c++; return c; }
/* a static in a function is made once; there is only one thread to ask */
int __cxa_guard_acquire(char *g) { return !*g; }
void __cxa_guard_release(char *g) { *g = 1; }
