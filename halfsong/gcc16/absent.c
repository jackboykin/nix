/* GCC traces its own calls when it crashes. Ours does not. */
#include <libc.h>
#include <backtrace.h>
struct backtrace_state *backtrace_create_state(const char *file, int threaded, backtrace_error_callback error, void *data) { return 0; }
int backtrace_full(struct backtrace_state *s, int skip, backtrace_full_callback f, backtrace_error_callback error, void *data) { return 0; }
int backtrace_pcinfo(struct backtrace_state *s, uintptr_t pc, backtrace_full_callback f, backtrace_error_callback error, void *data) { return 0; }
int backtrace_syminfo(struct backtrace_state *s, uintptr_t pc, backtrace_syminfo_callback f, backtrace_error_callback error, void *data) { return 0; }
