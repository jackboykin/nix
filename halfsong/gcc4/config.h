/* What GCC's configure would have found, for our libc. libcpp and libiberty use it too. */
#ifndef CONFIG_H
#define CONFIG_H
#define STDC_HEADERS 1
#define HAVE_LIMITS_H 1
#define HAVE_STDDEF_H 1
#define HAVE_STDINT_H 1
#define HAVE_INTTYPES_H 1
#define HAVE_STDLIB_H 1
#define HAVE_STRING_H 1
#define HAVE_STRINGS_H 1
#define STRING_WITH_STRINGS 1
#define HAVE_FCNTL_H 1
#define HAVE_UNISTD_H 1
#define HAVE_TIME_H 1
#define HAVE_SYS_TYPES_H 1
#define HAVE_SYS_STAT_H 1
#define HAVE_SYS_TIME_H 1
#define HAVE_SYS_WAIT_H 1
#define HAVE_SYS_PARAM_H 1
#define TIME_WITH_SYS_TIME 1
#define HAVE_CLOCK 1
#define HAVE_CLOCK_T 1
#define HAVE_GETTIMEOFDAY 1
#define HAVE_GETCWD 1
#define HAVE_GETPAGESIZE 1
#define HAVE_FORK 1
#define HAVE_WORKING_FORK 1
#define HAVE_KILL 1
#define HAVE_WAITPID 1
#define HAVE_LONG_LONG 1
#define HAVE_MEMCPY 1
#define HAVE_MEMMOVE 1
#define HAVE_MEMSET 1
#define HAVE_MEMCMP 1
#define HAVE_MEMCHR 1
#define HAVE_STRCHR 1
#define HAVE_STRRCHR 1
#define HAVE_STRSTR 1
#define HAVE_STRTOL 1
#define HAVE_STRTOUL 1
#define HAVE_STRERROR 1
#define HAVE_STRSIGNAL 1
#define HAVE_SNPRINTF 1
#define HAVE_VSNPRINTF 1
#define HAVE_VPRINTF 1
#define HAVE_VFPRINTF 1
#define HAVE_VSPRINTF 1
#define HAVE_SBRK 1
#define HAVE_MKSTEMPS 1
#define HAVE_UINTPTR_T 1
#define HAVE_DECL_ABORT 1
#define HAVE_DECL_ATOF 1
#define HAVE_DECL_ATOL 1
#define HAVE_DECL_CALLOC 1
#define HAVE_DECL_CLOCK 1
#define HAVE_DECL_ERRNO 1
#define HAVE_DECL_FREE 1
#define HAVE_DECL_GETCWD 1
#define HAVE_DECL_GETENV 1
#define HAVE_DECL_GETPAGESIZE 1
#define HAVE_DECL_MALLOC 1
#define HAVE_DECL_REALLOC 1
#define HAVE_DECL_SBRK 1
#define HAVE_DECL_SNPRINTF 1
#define HAVE_DECL_STRSIGNAL 1
#define HAVE_DECL_STRSTR 1
#define HAVE_DECL_VSNPRINTF 1
#define HAVE_DECL_GETOPT 0
#define HAVE_DECL_BASENAME 0
#define HAVE_DECL_ASPRINTF 0
#define HAVE_DECL_VASPRINTF 0
#define HAVE_DECL_STRVERSCMP 0
#define HAVE_DECL_FFS 0
#define SIZEOF_SHORT 2
#define SIZEOF_INT 4
#define SIZEOF_LONG 8
#define SIZEOF_LONG_LONG 8
#define SIZEOF_VOID_P 8
#define REGEX_MALLOC 1
#define STACK_DIRECTION -1
#define ICONV_CONST
#define PACKAGE "cpplib"
#define PACKAGE_BUGREPORT ""
#define HOST_WIDE_INT long
#define UNSIGNED_64BIT_TYPE unsigned long

/* what it is to make code for, and with which assembler and linker */
#define NEED_64BIT_HOST_WIDE_INT 1
#define EXTRA_MODES_FILE "config/i386/i386-modes.def"
#define ENABLE_DECIMAL_FLOAT 0
#define DEFAULT_USE_CXA_ATEXIT 2
#define HAVE_AS_GOTOFF_IN_DATA 0
#define HAVE_GAS_BALIGN_AND_P2ALIGN 1
#define HAVE_GAS_MAX_SKIP_P2ALIGN 1
#define HAVE_GAS_WEAK 1
#define HAVE_GAS_HIDDEN 1
#define HAVE_COMDAT_GROUP 1
#define HAVE_LD_EH_FRAME_HDR 1
#define HAVE_GAS_SHF_MERGE 1
#define HAVE_AS_LEB128 1
#define HAVE_GAS_FILDS_FISTS 1
#define HAVE_LD_RO_RW_SECTION_MIXING 1
#define MAXPATHLEN 4096
#define TARGET_NAME "x86_64-unknown-linux-gnu"
#define DEFAULT_TARGET_MACHINE TARGET_NAME
#define DEFAULT_TARGET_VERSION "4.2.4"
#define PREFIX "/usr"
#define GCC_INCLUDE_DIR "/usr/lib/gcc/include"
#define GPLUSPLUS_INCLUDE_DIR "/usr/include/c++"
#define GPLUSPLUS_TOOL_INCLUDE_DIR "/usr/include/c++/x86_64-unknown-linux-gnu"
#define GPLUSPLUS_BACKWARD_INCLUDE_DIR "/usr/include/c++/backward"
#define LOCAL_INCLUDE_DIR "/usr/local/include"
#define CROSS_INCLUDE_DIR "/usr/include"
#define TOOL_INCLUDE_DIR "/usr/include"
#define STANDARD_INCLUDE_DIR "/usr/include"

#ifdef IN_GCC
#undef HOST_WIDE_INT
#include "ansidecl.h"
#endif
#endif
