/* What GCC 5 uses of GMP, MPFR and MPC. Whole numbers are done in full, and so is
   reading and writing real ones; asked for a sine, it answers that it is not a number,
   and GCC leaves that to the program it compiles. */
#ifndef MATHS_H
#define MATHS_H
#include <libc.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct { int minus, size, room; unsigned int *part; } __mpz_struct;
typedef __mpz_struct mpz_t[1];
typedef __mpz_struct *mpz_ptr;
typedef const __mpz_struct *mpz_srcptr;
void mpz_init(mpz_ptr);
void mpz_clear(mpz_ptr);
void mpz_set(mpz_ptr, mpz_srcptr);
void mpz_set_si(mpz_ptr, long);
void mpz_set_ui(mpz_ptr, unsigned long);
void mpz_init_set(mpz_ptr, mpz_srcptr);
void mpz_swap(mpz_ptr, mpz_ptr);
void mpz_neg(mpz_ptr, mpz_srcptr);
void mpz_com(mpz_ptr, mpz_srcptr);
void mpz_add(mpz_ptr, mpz_srcptr, mpz_srcptr);
void mpz_sub(mpz_ptr, mpz_srcptr, mpz_srcptr);
void mpz_add_ui(mpz_ptr, mpz_srcptr, unsigned long);
void mpz_sub_ui(mpz_ptr, mpz_srcptr, unsigned long);
void mpz_mul(mpz_ptr, mpz_srcptr, mpz_srcptr);
void mpz_fdiv_q(mpz_ptr, mpz_srcptr, mpz_srcptr);
int mpz_cmp(mpz_srcptr, mpz_srcptr);
int mpz_cmp_si(mpz_srcptr, long);
int mpz_sgn(mpz_srcptr);
size_t mpz_sizeinbase(mpz_srcptr, int);
void mpz_import(mpz_ptr, size_t, int, size_t, int, size_t, const void *);
void *mpz_export(void *, size_t *, int, size_t, int, size_t, mpz_srcptr);
size_t mpz_out_str(FILE *, int, mpz_srcptr);

extern const char *const gmp_version;

typedef enum { GMP_RNDN, GMP_RNDZ, GMP_RNDU, GMP_RNDD } mp_rnd_t;
typedef mp_rnd_t mpfr_rnd_t;
typedef long mp_exp_t;
typedef long mpfr_exp_t;
typedef long mpfr_prec_t;
/* kind, then 0.m times 2 to the exponent, m being bits long */
typedef struct { int kind, minus, bits; long exponent; unsigned int part[8]; } __mpfr_struct;
typedef __mpfr_struct mpfr_t[1];
typedef __mpfr_struct *mpfr_ptr;
typedef const __mpfr_struct *mpfr_srcptr;
void mpfr_init2(mpfr_ptr, mpfr_prec_t);
void mpfr_inits2(mpfr_prec_t, mpfr_ptr, ...);
int mpfr_set_nan(mpfr_ptr);
int mpfr_set_inf(mpfr_ptr, int);
int mpfr_set_str(mpfr_ptr, const char *, int, mp_rnd_t);
int mpfr_strtofr(mpfr_ptr, const char *, char **, int, mp_rnd_t);
char *mpfr_get_str(char *, mp_exp_t *, int, size_t, mpfr_srcptr, mp_rnd_t);
int mpfr_sqrt_ui(mpfr_ptr, unsigned long, mp_rnd_t);
int mpfr_set_ui(mpfr_ptr, unsigned long, mp_rnd_t);
int mpfr_exp(mpfr_ptr, mpfr_srcptr, mp_rnd_t);
int mpfr_unknown(mpfr_ptr, ...);
int mpfr_snprintf(char *, size_t, const char *, ...);
#define mpfr_clear(m) ((void)0)
#define mpfr_clears(m, ...) ((void)0)
#define mpfr_free_str(s) free(s)
#define mpfr_clear_flags() ((void)0)
#define mpfr_overflow_p() 0
#define mpfr_underflow_p() 0
#define mpfr_nan_p(m) ((m)->kind == 3)
#define mpfr_inf_p(m) ((m)->kind == 2)
#define mpfr_zero_p(m) ((m)->kind == 0)
#define mpfr_number_p(m) ((m)->kind < 2)
#define mpfr_sgn(m) ((m)->kind == 0 ? 0 : (m)->minus ? -1 : 1)
#define mpfr_get_exp(m) ((m)->exponent)
#define mpfr_get_version() "4.2.2"
#define MPFR_VERSION_STRING "4.2.2"
#define MPFR_VERSION 0x40202
#define MPFR_VERSION_NUM(a, b, c) ((a) << 16 | (b) << 8 | (c))
#define __GNU_MP_VERSION 6
#define __GNU_MP_VERSION_MINOR 3
#define __GNU_MP_VERSION_PATCHLEVEL 0

/* functions of one, two and three numbers, and those with a whole one among them */
typedef int maths_1(mpfr_ptr, mpfr_srcptr, mp_rnd_t);
typedef int maths_2(mpfr_ptr, mpfr_srcptr, mpfr_srcptr, mp_rnd_t);
extern maths_1 mpfr_acos, mpfr_acosh, mpfr_asin, mpfr_asinh, mpfr_atan, mpfr_atanh, mpfr_cbrt, mpfr_cos, mpfr_cosh,
  mpfr_erf, mpfr_erfc, mpfr_exp10, mpfr_exp2, mpfr_expm1, mpfr_gamma, mpfr_j0, mpfr_j1, mpfr_log, mpfr_log10, mpfr_log1p,
  mpfr_log2, mpfr_sin, mpfr_sinh, mpfr_sqrt, mpfr_tan, mpfr_tanh, mpfr_y0, mpfr_y1, mpfr_neg, mpfr_abs;
extern maths_2 mpfr_atan2, mpfr_dim, mpfr_hypot, mpfr_max, mpfr_min, mpfr_pow, mpfr_remainder, mpfr_add, mpfr_sub, mpfr_mul, mpfr_div;
int mpfr_fma(mpfr_ptr, mpfr_srcptr, mpfr_srcptr, mpfr_srcptr, mp_rnd_t);
int mpfr_jn(mpfr_ptr, long, mpfr_srcptr, mp_rnd_t);
int mpfr_yn(mpfr_ptr, long, mpfr_srcptr, mp_rnd_t);
int mpfr_sin_cos(mpfr_ptr, mpfr_ptr, mpfr_srcptr, mp_rnd_t);
int mpfr_lgamma(mpfr_ptr, int *, mpfr_srcptr, mp_rnd_t);
int mpfr_remquo(mpfr_ptr, long *, mpfr_srcptr, mpfr_srcptr, mp_rnd_t);
int mpfr_set_ui_2exp(mpfr_ptr, unsigned long, mp_exp_t, mp_rnd_t);
int mpfr_set_si_2exp(mpfr_ptr, long, mp_exp_t, mp_rnd_t);
int mpfr_sub_ui(mpfr_ptr, mpfr_srcptr, unsigned long, mp_rnd_t);

typedef struct { mpfr_t re, im; } __mpc_struct;
typedef __mpc_struct mpc_t[1];
typedef __mpc_struct *mpc_ptr;
typedef const __mpc_struct *mpc_srcptr;
typedef int mpc_rnd_t;
#define MPC_RNDNN 0
#define MPC_RNDZZ 1
#define MPC_VERSION_STRING "1.3.1"
#define MPC_VERSION 0x10301
#define MPC_VERSION_NUM(a, b, c) ((a) << 16 | (b) << 8 | (c))
#define mpc_get_version() "1.3.1"
#define mpc_realref(c) ((c)->re)
#define mpc_imagref(c) ((c)->im)
#define mpc_clear(c) ((void)0)
void mpc_init2(mpc_ptr, mpfr_prec_t);
typedef int maths_c1(mpc_ptr, mpc_srcptr, mpc_rnd_t);
typedef int maths_c2(mpc_ptr, mpc_srcptr, mpc_srcptr, mpc_rnd_t);
extern maths_c1 mpc_acos, mpc_acosh, mpc_asin, mpc_asinh, mpc_atan, mpc_atanh, mpc_cos, mpc_cosh, mpc_exp, mpc_log,
  mpc_sin, mpc_sinh, mpc_sqrt, mpc_tan, mpc_tanh;
extern maths_c2 mpc_div, mpc_mul, mpc_pow;
#ifdef __cplusplus
}
#endif
#endif
