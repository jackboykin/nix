# The table of system calls to asm/unistd_64.h
BEGIN { print "#ifndef _ASM_UNISTD_64_H\n#define _ASM_UNISTD_64_H" }
/^[0-9]/ && ($2 == "common" || $2 == "64") { print "#define __NR_" $3 " " $1 }
END { print "#endif" }
