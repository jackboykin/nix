# Versions files for the preprocessor: % says what # does there, and # was a comment
/^[ \t]*%/ { sub(/%/, "#"); print; next }
{ sub(/#.*/, "") }
NF
