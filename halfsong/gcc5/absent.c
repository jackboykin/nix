// What GCC 5 links to but we leave out: profiles measured by the kernel, whose reader
// wants all of C++'s library, and a trace of its own calls when it crashes.
#include "config.h"
#include "system.h"
#include "coretypes.h"
#include "hash-set.h"
#include "machmode.h"
#include "vec.h"
#include "double-int.h"
#include "input.h"
#include "alias.h"
#include "symtab.h"
#include "options.h"
#include "wide-int.h"
#include "inchash.h"
#include "tree.h"
#include "fold-const.h"
#include "tree-pass.h"
#include "flags.h"
#include "predict.h"
#include "vec.h"
#include "hashtab.h"
#include "hash-set.h"
#include "machmode.h"
#include "tm.h"
#include "hard-reg-set.h"
#include "input.h"
#include "function.h"
#include "dominance.h"
#include "cfg.h"
#include "basic-block.h"
#include "diagnostic-core.h"
#include "gcov-io.h"
#include "profile.h"
#include "langhooks.h"
#include "opts.h"
#include "tree-pass.h"
#include "cfgloop.h"
#include "tree-ssa-alias.h"
#include "tree-cfg.h"
#include "tree-cfgcleanup.h"
#include "tree-ssa-operands.h"
#include "tree-into-ssa.h"
#include "internal-fn.h"
#include "is-a.h"
#include "gimple-expr.h"
#include "gimple.h"
#include "gimple-iterator.h"
#include "gimple-ssa.h"
#include "hash-map.h"
#include "plugin-api.h"
#include "ipa-ref.h"
#include "cgraph.h"
#include "value-prof.h"
#include "coverage.h"
#include "params.h"
#include "alloc-pool.h"
#include "symbol-summary.h"
#include "ipa-prop.h"
#include "ipa-inline.h"
#include "tree-inline.h"
#include "stringpool.h"
#include "auto-profile.h"
#include "backtrace.h"

void read_autofdo_file(void) {}
void end_auto_profile(void) {}
bool afdo_callsite_hot_enough_for_early_inline(struct cgraph_edge *) { return false; }

namespace {
const pass_data absent_profile = {SIMPLE_IPA_PASS, "afdo", OPTGROUP_NONE, TV_NONE, 0, 0, 0, 0, 0};
class pass_absent_profile : public simple_ipa_opt_pass {
public:
  pass_absent_profile(gcc::context *c) : simple_ipa_opt_pass(absent_profile, c) {}
  virtual bool gate(function *) { return false; }
};
}
simple_ipa_opt_pass *make_pass_ipa_auto_profile(gcc::context *c) { return new pass_absent_profile(c); }

extern "C" {
struct backtrace_state *backtrace_create_state(const char *, int, backtrace_error_callback, void *) { return 0; }
int backtrace_full(struct backtrace_state *, int, backtrace_full_callback, backtrace_error_callback, void *) { return 0; }
}
