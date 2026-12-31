# plural.y without its grammar: the first or second part in C before it, or the third, after it
/^%\{/ { part++; next }
/^%\}/ { part = part "x"; next }
/^%%/ { if (rules++) part = 3; next }
part == want
