# The type of std::ios::failure catches as the one from before C++11 did, too
/^_ZTISt13__ios_failure:/ { inside = 1 }
inside && sub(/_ZTVN10__cxxabiv120__si_class_type_infoE/, "_ZTVSt19__iosfail_type_info") { inside = 0 }
{ print }
