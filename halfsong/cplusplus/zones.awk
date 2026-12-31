# The time zones, as a text in C++
BEGIN { print "static const char tzdata_chars[] = R\"__libstdcxx__(" }
{ print }
END { print ")__libstdcxx__\";" }
