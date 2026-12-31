/* What GCC 5's C++ library does instead of throwing, as nothing here may throw: it says
   so and stops. The names are std::__throw_logic_error(char const*) and the like. */
#include <libc.h>
static void stop(const char *what) { fprintf(stderr, "C++: %s\n", what); abort(); }
void _ZSt19__throw_logic_errorPKc(const char *s) { stop(s); }
void _ZSt20__throw_length_errorPKc(const char *s) { stop(s); }
void _ZSt20__throw_out_of_rangePKc(const char *s) { stop(s); }
void _ZSt24__throw_out_of_range_fmtPKcz(const char *s, ...) { stop(s); }
void _ZSt24__throw_invalid_argumentPKc(const char *s) { stop(s); }
void _ZSt25__throw_bad_function_callv(void) { stop("an empty function was called"); }
void _ZSt17__throw_bad_allocv(void) { stop("out of memory"); }
