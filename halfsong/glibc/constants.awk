# and that assembly to a header
/^[ \t]*@/ { sub(/^[ \t]*@/, ""); sub(/\$/, "", $2); print "#define " $1 " " $2 }
