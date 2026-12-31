# X.src.h, with what the sources say about it where it has INSERT
FILENAME ~ /\.src\.h$/ { if ($0 == "INSERT") { after = 1; next } if (after) rest = rest $0 "\n"; else print; next }
what == "applet" && sub(/^\/\/applet:/, "") { print; next }
what == "usage" && sub(/^\/\/usage:/, "") { if (/^[^ \t]/) print ""; print $0 " \\" }
END { print ""; printf "%s", rest }
