{
  # the compiler proper
  back = [
    "alias" "alloc-pool" "asan" "attribs" "auto-inc-dec" "bb-reorder" "bitmap" "bt-load"
    "builtins" "caller-save" "calls" "ccmp" "cfg" "cfganal" "cfgbuild" "cfgcleanup" "cfgexpand"
    "cfghooks" "cfgloop" "cfgloopanal" "cfgloopmanip" "cfgrtl" "cgraph" "cgraphbuild"
    "cgraphclones" "cgraphunit" "cilk-common" "combine" "combine-stack-adj"
    "common/common-targhooks" "common/config/i386/i386-common" "compare-elim" "config/glibc-c"
    "config/i386/i386" "config/i386/i386-c" "config/linux" "context" "convert" "coverage"
    "cppbuiltin" "cppdefault" "cprop" "cse" "cselib" "data-streamer" "data-streamer-in"
    "data-streamer-out" "dbgcnt" "dbxout" "dce" "ddg" "debug" "df-core" "df-problems" "df-scan"
    "dfp" "diagnostic" "diagnostic-color" "dojump" "dominance" "domwalk" "double-int" "dse"
    "dumpfile" "dwarf2asm" "dwarf2cfi" "dwarf2out" "emit-rtl" "et-forest" "except" "explow"
    "expmed" "expr" "file-find" "final" "fixed-value" "fold-const" "function" "fwprop" "gcse"
    "gcse-common" "ggc-common" "ggc-page" "gimple" "gimple-builder" "gimple-expr" "gimple-fold"
    "gimple-iterator" "gimple-low" "gimple-pretty-print" "gimple-ssa-isolate-paths"
    "gimple-ssa-strength-reduction" "gimple-streamer-in" "gimple-streamer-out" "gimple-walk"
    "gimplify" "gimplify-me" "godump" "graph" "graphds" "graphite" "graphite-blocking"
    "graphite-dependences" "graphite-interchange" "graphite-isl-ast-to-gimple"
    "graphite-optimize-isl" "graphite-poly" "graphite-scop-detection" "graphite-sese-to-poly"
    "haifa-sched" "hash-table" "hooks" "host-default" "hw-doloop" "hwint" "ifcvt" "inchash"
    "incpath" "init-regs" "input" "internal-fn" "intl" "ipa" "ipa-chkp" "ipa-comdats" "ipa-cp"
    "ipa-devirt" "ipa-icf" "ipa-icf-gimple" "ipa-inline" "ipa-inline-analysis"
    "ipa-inline-transform" "ipa-polymorphic-call" "ipa-profile" "ipa-prop" "ipa-pure-const"
    "ipa-ref" "ipa-reference" "ipa-split" "ipa-utils" "ipa-visibility" "ira" "ira-build"
    "ira-color" "ira-conflicts" "ira-costs" "ira-emit" "ira-lives" "jump" "langhooks" "lcm"
    "lists" "loop-doloop" "loop-init" "loop-invariant" "loop-iv" "loop-unroll" "lower-subreg"
    "lra" "lra-assigns" "lra-coalesce" "lra-constraints" "lra-eliminations" "lra-lives"
    "lra-remat" "lra-spills" "lto-cgraph" "lto-compress" "lto-opts" "lto-section-in"
    "lto-section-out" "lto-streamer" "lto-streamer-in" "lto-streamer-out" "main" "mcf"
    "mode-switching" "modulo-sched" "omega" "omp-low" "optabs" "opts" "opts-common"
    "opts-global" "params" "passes" "plugin" "postreload" "postreload-gcse" "predict" "prefix"
    "pretty-print" "print-rtl" "print-tree" "profile" "real" "realmpfr" "recog" "ree"
    "reg-stack" "regcprop" "reginfo" "regrename" "regstat" "reload" "reload1" "reorg" "resource"
    "rtl" "rtl-chkp" "rtl-error" "rtlanal" "rtlhash" "rtlhooks" "sanopt" "sbitmap" "sched-deps"
    "sched-ebb" "sched-rgn" "sched-vis" "sdbout" "sel-sched" "sel-sched-dump" "sel-sched-ir"
    "sese" "shrink-wrap" "simplify-rtx" "sparseset" "sreal" "stack-ptr-mod" "statistics" "stmt"
    "stor-layout" "store-motion" "streamer-hooks" "stringpool" "symtab" "target-globals"
    "targhooks" "timevar" "toplev" "tracer" "trans-mem" "tree" "tree-affine" "tree-call-cdce"
    "tree-cfg" "tree-cfgcleanup" "tree-chkp" "tree-chkp-opt" "tree-chrec" "tree-complex"
    "tree-data-ref" "tree-dfa" "tree-diagnostic" "tree-dump" "tree-eh" "tree-emutls"
    "tree-if-conv" "tree-inline" "tree-into-ssa" "tree-iterator" "tree-loop-distribution"
    "tree-nested" "tree-nrv" "tree-object-size" "tree-outof-ssa" "tree-parloops" "tree-phinodes"
    "tree-predcom" "tree-pretty-print" "tree-profile" "tree-scalar-evolution" "tree-sra"
    "tree-ssa" "tree-ssa-address" "tree-ssa-alias" "tree-ssa-ccp" "tree-ssa-coalesce"
    "tree-ssa-copy" "tree-ssa-copyrename" "tree-ssa-dce" "tree-ssa-dom" "tree-ssa-dse"
    "tree-ssa-forwprop" "tree-ssa-ifcombine" "tree-ssa-live" "tree-ssa-loop" "tree-ssa-loop-ch"
    "tree-ssa-loop-im" "tree-ssa-loop-ivcanon" "tree-ssa-loop-ivopts" "tree-ssa-loop-manip"
    "tree-ssa-loop-niter" "tree-ssa-loop-prefetch" "tree-ssa-loop-unswitch" "tree-ssa-math-opts"
    "tree-ssa-operands" "tree-ssa-phiopt" "tree-ssa-phiprop" "tree-ssa-pre" "tree-ssa-propagate"
    "tree-ssa-reassoc" "tree-ssa-sccvn" "tree-ssa-sink" "tree-ssa-strlen" "tree-ssa-structalias"
    "tree-ssa-tail-merge" "tree-ssa-ter" "tree-ssa-threadedge" "tree-ssa-threadupdate"
    "tree-ssa-uncprop" "tree-ssa-uninit" "tree-ssanames" "tree-stdarg" "tree-streamer"
    "tree-streamer-in" "tree-streamer-out" "tree-switch-conversion" "tree-tailcall"
    "tree-vect-data-refs" "tree-vect-generic" "tree-vect-loop" "tree-vect-loop-manip"
    "tree-vect-patterns" "tree-vect-slp" "tree-vect-stmts" "tree-vectorizer" "tree-vrp" "tsan"
    "ubsan" "valtrack" "value-prof" "var-tracking" "varasm" "varpool" "vec" "version"
    "vmsdbgout" "vtable-verify" "web" "xcoffout"
  ];
  # what C and C++ share
  front = [
    "c-family/stub-objc" "c-family/c-common" "c-family/c-cppbuiltin" "c-family/c-dump"
    "c-family/c-format" "c-family/c-gimplify" "c-family/c-lex" "c-family/c-omp"
    "c-family/c-opts" "c-family/c-pch" "c-family/c-ppoutput" "c-family/c-pragma"
    "c-family/c-pretty-print" "c-family/c-semantics" "c-family/c-ada-spec" "c-family/c-cilkplus"
    "c-family/array-notation-common" "c-family/cilk" "c-family/c-ubsan"
  ];
  c = [
    "c/c-array-notation" "c/c-aux-info" "c/c-convert" "c/c-decl" "c/c-errors" "c/c-lang"
    "c/c-objc-common" "c/c-parser" "c/c-typeck"
  ];
  cxx = [
    "cp/cp-lang" "cp/call" "cp/decl" "cp/expr" "cp/pt" "cp/typeck2" "cp/class" "cp/decl2"
    "cp/error" "cp/lex" "cp/parser" "cp/ptree" "cp/rtti" "cp/typeck" "cp/cvt" "cp/except"
    "cp/friend" "cp/init" "cp/method" "cp/search" "cp/semantics" "cp/tree" "cp/repo" "cp/dump"
    "cp/optimize" "cp/mangle" "cp/cp-objcp-common" "cp/name-lookup" "cp/cxx-pretty-print"
    "cp/cp-cilkplus" "cp/cp-gimplify" "cp/cp-array-notation" "cp/lambda"
    "cp/vtable-class-hierarchy" "cp/constexpr" "cp/cp-ubsan"
  ];
  cpp = [
    "charset" "directives" "directives-only" "errors" "expr" "files" "identifiers" "init" "lex"
    "line-map" "macro" "mkdeps" "pch" "symtab" "traditional"
  ];
  decimal = [
    "decNumber" "decContext" "bid/decimal32" "bid/decimal64" "bid/decimal128" "bid/bid2dpd_dpd2bid"
    "bid/host-ieee32" "bid/host-ieee64" "bid/host-ieee128"
  ];
  zlib = [
    "adler32" "compress" "crc32" "deflate" "infback" "inffast" "inflate" "inftrees" "trees"
    "uncompr" "zutil"
  ];
  iberty = [
    "regex" "stack-limit" "dwarfnames" "getopt" "getopt1" "vasprintf" "asprintf" "vprintf-support" "d-demangle" "cplus-dem" "cp-demangle" "md5" "sha1" "alloca" "argv" "concat" "cp-demint" "crc32"
    "dyn-string" "fibheap" "filename_cmp" "floatformat" "fnmatch" "fopen_unlocked" "getpwd"
    "getruntime" "hashtab" "hex" "lbasename" "lrealpath" "make-relative-prefix" "make-temp-file"
    "objalloc" "obstack" "partition" "physmem" "safe-ctype" "sort" "spaces" "splay-tree"
    "unlink-if-ordinary" "xasprintf" "xatexit" "xexit" "xmalloc" "xmemdup" "xstrdup" "xstrerror"
    "xstrndup" "xvasprintf"
  ];
  # where to look for types that garbage collection must know
  types = [
    "../libcpp/include/line-map.h" "../libcpp/include/cpplib.h"
    "../libcpp/include/cpp-id-data.h" "input.h" "coretypes.h" "../include/ansidecl.h"
    "config/vxworks-dummy.h" "config/i386/biarch64.h" "config/i386/i386.h" "config/i386/unix.h"
    "config/i386/att.h" "config/dbxelf.h" "config/elfos.h" "config/gnu-user.h"
    "config/glibc-stdint.h" "config/i386/x86-64.h" "config/i386/gnu-user-common.h"
    "config/i386/gnu-user64.h" "config/linux.h" "config/linux-android.h"
    "config/i386/linux-common.h" "config/i386/linux64.h" "config/initfini-array.h" "defaults.h"
    "../include/hashtab.h" "../include/splay-tree.h" "bitmap.h" "wide-int.h" "alias.h"
    "coverage.c" "rtl.h" "optabs.h" "tree.h" "tree-core.h" "libfuncs.h"
    "../libcpp/include/symtab.h" "../include/obstack.h" "real.h" "function.h" "insn-addr.h"
    "hwint.h" "fixed-value.h" "output.h" "cfgloop.h" "cfg.h" "cselib.h" "basic-block.h"
    "ipa-ref.h" "cgraph.h" "reload.h" "caller-save.c" "symtab.c" "alias.c" "bitmap.c" "cselib.c"
    "cgraph.c" "ipa-prop.c" "ipa-cp.c" "ipa-utils.h" "dbxout.c" "signop.h" "dwarf2out.h"
    "dwarf2asm.c" "dwarf2cfi.c" "dwarf2out.c" "tree-vect-generic.c" "dojump.c" "emit-rtl.c"
    "except.h" "explow.c" "expr.c" "expr.h" "function.c" "except.c" "gcse.c" "godump.c"
    "lists.c" "optabs.c" "profile.c" "mcf.c" "reg-stack.c" "cfgrtl.c" "sdbout.c" "stor-layout.c"
    "stringpool.c" "tree.c" "varasm.c" "gimple.h" "gimple-ssa.h" "tree-chkp.c" "tree-ssanames.c"
    "tree-eh.c" "tree-ssa-address.c" "tree-cfg.c" "tree-dfa.c" "tree-iterator.c" "gimple-expr.c"
    "tree-chrec.h" "tree-scalar-evolution.c" "tree-ssa-operands.h" "tree-profile.c"
    "tree-nested.c" "omp-low.c" "omp-low.h" "targhooks.c" "config/i386/i386.c" "passes.c"
    "cgraphunit.c" "cgraphclones.c" "tree-phinodes.c" "tree-ssa-alias.h" "tree-ssanames.h"
    "ipa-prop.h" "trans-mem.c" "lto-streamer.h" "target-globals.h" "ipa-inline.h"
    "vtable-verify.c" "asan.c" "ubsan.c" "tsan.c" "sanopt.c" "ipa-devirt.c" "internal-fn.h"
  ];
  typesC = [
    "c/c-lang.c" "c/c-tree.h" "c/c-decl.c" "c-family/c-common.c" "c-family/c-common.h"
    "c-family/c-objc.h" "c-family/c-cppbuiltin.c" "c-family/c-pragma.h" "c-family/c-pragma.c"
    "c/c-objc-common.c" "c/c-parser.c" "c/c-lang.h"
  ];
  typesCxx = [
    "cp/rtti.c" "cp/mangle.c" "cp/name-lookup.h" "cp/name-lookup.c" "cp/cp-tree.h" "cp/decl.h"
    "cp/call.c" "cp/decl.c" "cp/decl2.c" "cp/pt.c" "cp/repo.c" "cp/semantics.c" "cp/tree.c"
    "cp/parser.h" "cp/parser.c" "cp/method.c" "cp/typeck2.c" "c-family/c-common.c"
    "c-family/c-common.h" "c-family/c-objc.h" "c-family/c-lex.c" "c-family/c-pragma.h"
    "c-family/c-pragma.c" "cp/class.c" "cp/cp-objcp-common.c" "cp/cp-lang.c" "cp/except.c"
    "cp/vtable-class-hierarchy.c" "cp/constexpr.c"
  ];
}
