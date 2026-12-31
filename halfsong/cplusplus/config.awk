# config.h, for the end of c++config.h, and what that leaves open
FILENAME ~ /config\.h$/ { if ($1 == "#define") { if ($2 !~ /^_GLIBCXX|^_[A-Z]/) sub(/#define /, "#define _GLIBCXX_"); print "#ifndef " name() "\n" $0 "\n#endif" } next }
/^#define _GLIBCXX_RELEASE$/ { print $0 " 16"; next }
/^#define __GLIBCXX__$/ { print $0 " 20260807"; next }
/^#define _GLIBCXX_INLINE_VERSION/ { print "#define _GLIBCXX_INLINE_VERSION 0"; next }
/^#[ \t]*define _GLIBCXX_(HAVE_ATTRIBUTE_VISIBILITY|EXTERN_TEMPLATE|USE_DUAL_ABI|USE_CXX11_ABI|USE_ALLOCATOR_NEW|USE_FLOAT128)[ \t]*$/ { print $0 " 1"; next }
/^#undef _GLIBCXX_VERBOSE_ASSERT/ { print "#define _GLIBCXX_VERBOSE_ASSERT 1"; next }
{ print }
function name(  w) { split($0, w, " "); sub(/\(.*/, "", w[2]); return w[2] }
END { print "#endif" }
