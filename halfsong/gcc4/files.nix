{
  # the compiler proper
  back = [
    "alias" "alloc-pool" "bb-reorder" "bitmap" "bt-load" "builtins" "caller-save" "calls" "cfg"
    "cfganal" "cfgbuild" "cfgcleanup" "cfgexpand" "cfghooks" "cfglayout" "cfgloop" "cfgloopanal"
    "cfgloopmanip" "cfgrtl" "cgraph" "cgraphunit" "combine" "config/i386/i386" "conflict"
    "convert" "coverage" "cse" "cselib" "dbxout" "ddg" "debug" "df-core" "df-problems" "df-scan"
    "dfp" "diagnostic" "dojump" "dominance" "domwalk" "double-int" "dwarf2asm" "dwarf2out"
    "emit-rtl" "et-forest" "except" "explow" "expmed" "expr" "final" "flow" "fold-const"
    "function" "gcse" "ggc-common" "ggc-page" "gimple-low" "gimplify" "global" "graph"
    "haifa-sched" "hooks" "host-default" "ifcvt" "integrate" "intl" "ipa" "ipa-cp" "ipa-inline"
    "ipa-prop" "ipa-pure-const" "ipa-reference" "ipa-type-escape" "ipa-utils" "jump"
    "lambda-code" "lambda-mat" "lambda-trans" "langhooks" "lcm" "lists" "local-alloc"
    "loop-doloop" "loop-init" "loop-invariant" "loop-iv" "loop-unroll" "loop-unswitch"
    "mode-switching" "modulo-sched" "omp-low" "optabs" "opts" "opts-common" "params" "passes"
    "pointer-set" "postreload" "postreload-gcse" "predict" "pretty-print" "print-rtl"
    "print-tree" "profile" "real" "recog" "reg-stack" "regclass" "regmove" "regrename" "reload"
    "reload1" "reorg" "resource" "rtl" "rtl-error" "rtl-factoring" "rtlanal" "rtlhooks"
    "sbitmap" "sched-deps" "sched-ebb" "sched-rgn" "sched-vis" "sdbout" "see" "simplify-rtx"
    "sreal" "stmt" "stor-layout" "stringpool" "struct-equiv" "targhooks" "timevar" "toplev"
    "tracer" "tree" "tree-cfg" "tree-cfgcleanup" "tree-chrec" "tree-complex" "tree-data-ref"
    "tree-dfa" "tree-dump" "tree-eh" "tree-gimple" "tree-if-conv" "tree-inline" "tree-into-ssa"
    "tree-iterator" "tree-loop-linear" "tree-nested" "tree-nrv" "tree-object-size"
    "tree-optimize" "tree-outof-ssa" "tree-phinodes" "tree-pretty-print" "tree-profile"
    "tree-scalar-evolution" "tree-sra" "tree-ssa" "tree-ssa-address" "tree-ssa-alias"
    "tree-ssa-ccp" "tree-ssa-copy" "tree-ssa-copyrename" "tree-ssa-dce" "tree-ssa-dom"
    "tree-ssa-dse" "tree-ssa-forwprop" "tree-ssa-live" "tree-ssa-loop" "tree-ssa-loop-ch"
    "tree-ssa-loop-im" "tree-ssa-loop-ivcanon" "tree-ssa-loop-ivopts" "tree-ssa-loop-manip"
    "tree-ssa-loop-niter" "tree-ssa-loop-prefetch" "tree-ssa-loop-unswitch" "tree-ssa-math-opts"
    "tree-ssa-operands" "tree-ssa-phiopt" "tree-ssa-pre" "tree-ssa-propagate" "tree-ssa-reassoc"
    "tree-ssa-sink" "tree-ssa-structalias" "tree-ssa-threadedge" "tree-ssa-threadupdate"
    "tree-ssa-uncprop" "tree-ssanames" "tree-stdarg" "tree-tailcall" "tree-vect-analyze"
    "tree-vect-generic" "tree-vect-patterns" "tree-vect-transform" "tree-vectorizer" "tree-vn"
    "tree-vrp" "value-prof" "var-tracking" "varasm" "varray" "vec" "version" "vmsdbgout" "web"
    "xcoffout"
  ];
  # what C and C++ share
  front = [
    "stub-objc" "attribs" "c-lex" "c-pragma" "c-common" "c-opts" "c-format" "c-semantics"
    "c-incpath" "cppdefault" "c-ppoutput" "c-cppbuiltin" "prefix" "c-dump" "c-pch" "c-gimplify"
    "tree-mudflap" "c-pretty-print" "c-omp" "main"
  ];
  c = [
    "c-lang" "c-errors" "c-decl" "c-typeck" "c-convert" "c-aux-info" "c-objc-common" "c-parser"
  ];
  cxx = [
    "call" "class" "cp-gimplify" "cp-lang" "cp-objcp-common" "cvt" "cxx-pretty-print" "decl"
    "decl2" "dump" "error" "except" "expr" "friend" "init" "lex" "mangle" "method" "name-lookup"
    "optimize" "parser" "pt" "ptree" "repo" "rtti" "search" "semantics" "tree" "typeck"
    "typeck2"
  ];
  cpp = [
    "charset" "directives" "errors" "expr" "files" "identifiers" "init" "lex" "line-map" "macro"
    "mkdeps" "pch" "symtab" "traditional"
  ];
  decimal = [
    "decContext" "decimal128" "decimal32" "decimal64" "decNumber" "decUtility"
  ];
  iberty = [
    "regex" "cplus-dem" "cp-demangle" "md5" "argv" "alloca" "concat" "cp-demint" "dyn-string"
    "fibheap" "floatformat" "getpwd" "hashtab" "hex" "lbasename" "lrealpath"
    "make-relative-prefix" "make-temp-file" "objalloc" "obstack" "partition" "physmem"
    "safe-ctype" "sort" "spaces" "splay-tree" "ternary" "unlink-if-ordinary" "xatexit" "xexit"
    "xmalloc" "xmemdup" "xstrdup" "xstrerror" "xstrndup" "getruntime" "fopen_unlocked"
    "vasprintf" "asprintf" "fnmatch"
  ];
  # where to look for types that garbage collection must know
  types = [
    "input.h" "coretypes.h" "../libcpp/include/line-map.h" "../libcpp/include/cpplib.h"
    "../libcpp/include/cpp-id-data.h" "../include/ansidecl.h" "config/i386/biarch64.h"
    "config/i386/i386.h" "config/i386/unix.h" "config/i386/att.h" "config/dbxelf.h"
    "config/elfos.h" "config/svr4.h" "config/linux.h" "config/i386/x86-64.h"
    "config/i386/linux64.h" "defaults.h" "../include/hashtab.h" "../include/splay-tree.h"
    "bitmap.h" "coverage.c" "rtl.h" "optabs.h" "tree.h" "function.h" "libfuncs.h"
    "../libcpp/include/symtab.h" "real.h" "varray.h" "insn-addr.h" "hwint.h" "ipa-reference.h"
    "output.h" "cselib.h" "basic-block.h" "cgraph.h" "c-common.h" "c-tree.h" "reload.h"
    "alias.c" "bitmap.c" "cselib.c" "cgraph.c" "ipa-prop.c" "ipa-cp.c" "ipa-inline.c" "dbxout.c"
    "dwarf2out.c" "dwarf2asm.c" "dojump.c" "tree-profile.c" "emit-rtl.c" "except.c" "explow.c"
    "expr.c" "function.c" "except.h" "gcse.c" "integrate.c" "lists.c" "optabs.c" "profile.c"
    "regclass.c" "reg-stack.c" "cfglayout.c" "sdbout.c" "stor-layout.c" "stringpool.c" "tree.c"
    "varasm.c" "tree-mudflap.c" "tree-flow.h" "c-objc-common.c" "c-common.c" "c-parser.c"
    "tree-ssanames.c" "tree-eh.c" "tree-ssa-address.c" "tree-phinodes.c" "tree-cfg.c"
    "tree-dfa.c" "tree-ssa-propagate.c" "tree-iterator.c" "gimplify.c" "tree-chrec.h"
    "tree-vect-generic.c" "tree-ssa-operands.h" "tree-ssa-operands.c" "tree-profile.c"
    "tree-nested.c" "ipa-reference.c" "tree-ssa-structalias.h" "tree-ssa-structalias.c"
    "c-pragma.h" "omp-low.c" "targhooks.c" "cgraphunit.c" "config/i386/i386.c"
  ];
  typesCxx = [
    "cp/rtti.c" "cp/mangle.c" "cp/name-lookup.h" "cp/name-lookup.c" "cp/cp-tree.h" "cp/decl.h"
    "cp/call.c" "cp/decl.c" "cp/decl2.c" "cp/pt.c" "cp/repo.c" "cp/semantics.c" "cp/tree.c"
    "cp/parser.c" "cp/method.c" "cp/typeck2.c" "c-common.c" "c-common.h" "c-lex.c" "c-pragma.c"
    "cp/class.c" "cp/cp-objcp-common.c"
  ];
  typesC = [
    "c-lang.c" "c-tree.h" "c-decl.c" "c-common.c" "c-common.h" "c-pragma.c" "c-objc-common.c"
    "c-parser.c"
  ];
}
