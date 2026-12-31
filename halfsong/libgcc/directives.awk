# .ver files for the preprocessor
/^[ \t]*#/ { next }
/^%(if|ifdef|ifndef|else|elif|endif|define|undef)/ { sub(/%/, "#") }
{ gsub(/__PFX__/, "__"); gsub(/__FIXPTPFX__/, "__gnu_"); print }
