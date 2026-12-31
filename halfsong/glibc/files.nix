# What glibc is made of, by the part of its source each is listed in. default.nix says how a
# name leads to a file.
{
  libc = {
    csu = "check_fds dso_handle errno errno-loc init-first libc-start sysdep unwind-resume version";
    iconv = ''
      gconv gconv_builtin gconv_cache gconv_charset gconv_close gconv_conf gconv_db gconv_dl gconv_open gconv_simple gconv_trans iconv iconv_close
      iconv_open
    '';
    locale = ''
      C-address C-collate C-ctype C-identification C-measurement C-messages C-monetary C-name C-numeric C-paper C-telephone C-time C_name SYS_libc
      coll-lookup duplocale findlocale freelocale global-locale lc-address lc-collate lc-ctype lc-identification lc-measurement lc-messages
      lc-monetary lc-name lc-numeric lc-paper lc-telephone lc-time loadarchive loadlocale localeconv localename mb_cur_max newlocale nl_langinfo
      nl_langinfo_l setlocale uselocale xlocale
    '';
    "assert" = "__assert __libc_assert_fail assert assert-perr";
    ctype = "ctype ctype-c99 ctype-c99_l ctype-extn ctype-info ctype_l isctype";
    intl = ''
      bindtextdom dcgettext dcigettext dcngettext dgettext dngettext explodename finddomain gettext hash-string l10nflist loadmsgcat localealias
      ngettext plural plural-exp textdomain
    '';
    catgets = "catgets open_catalog";
    math = ''
      fpu_control s_copysign s_copysignf s_copysignf128 s_copysignl s_finite s_finitef s_finitef128 s_finitel s_frexp s_frexpf s_frexpf128 s_frexpl
      s_isinf s_isinff s_isinff128 s_isinfl s_isnan s_isnanf s_isnanf128 s_isnanl s_ldexp s_ldexpf s_ldexpf128 s_ldexpl s_modf s_modf-avx
      s_modf-sse4_1 s_modff s_modff-avx s_modff-sse4_1 s_modff128 s_modfl s_scalbn s_scalbnf s_scalbnf128 s_scalbnl s_signbit s_signbitf s_signbitf128
      s_signbitl setfpucw
    '';
    setjmp = "__longjmp __longjmp_cancel bsd-_setjmp bsd-setjmp jmp-unwind longjmp setjmp sigjmp";
    signal = ''
      allocrtsig kill killpg libc_sigaction raise sigaction sigaddset sigaltstack sigandset sigblock sigdelset sigempty sigfillset siggetmask sighold
      sigignore sigintr sigisempty sigismem signal sigorset sigpause sigpending sigprocmask sigqueue sigrelse sigreturn sigset sigsetmask sigsetops
      sigstack sigsuspend sigtimedwait sigvec sigwait sigwaitinfo sysv_signal
    '';
    stdlib = ''
      __start_context a64l abort abs add_n addmul_1 allocate-shadow-stack arc4random arc4random_uniform atof atoi atol atoll bsearch canonicalize cmp
      cxa_at_quick_exit cxa_atexit cxa_finalize cxa_thread_atexit_impl dbl2mpn div divmod_1 divrem drand48 drand48-iter drand48_r erand48 erand48_r
      exit float1282mpn fmtmsg fpioconst getcontext getentropy getenv getrandom getsubopt grouping groupingwc inlines jrand48 jrand48_r l64a labs
      lcong48 lcong48_r ldbl2mpn ldiv llabs lldiv lrand48 lrand48_r lshift makecontext mblen mbstowcs mbtowc memalignment mod_1 mpn2dbl mpn2float128
      mpn2flt mpn2ldbl mrand48 mrand48_r mul mul_1 mul_n nrand48 nrand48_r old_atexit on_exit putenv qsort quick_exit rand rand_r random random_r
      rpmatch rshift secure-getenv seed48 seed48_r setcontext setenv srand48 srand48_r stdc_bit_ceil_uc stdc_bit_ceil_ui stdc_bit_ceil_ul
      stdc_bit_ceil_ull stdc_bit_ceil_us stdc_bit_floor_uc stdc_bit_floor_ui stdc_bit_floor_ul stdc_bit_floor_ull stdc_bit_floor_us stdc_bit_width_uc
      stdc_bit_width_ui stdc_bit_width_ul stdc_bit_width_ull stdc_bit_width_us stdc_count_ones_uc stdc_count_ones_ui stdc_count_ones_ul
      stdc_count_ones_ull stdc_count_ones_us stdc_count_zeros_uc stdc_count_zeros_ui stdc_count_zeros_ul stdc_count_zeros_ull stdc_count_zeros_us
      stdc_first_leading_one_uc stdc_first_leading_one_ui stdc_first_leading_one_ul stdc_first_leading_one_ull stdc_first_leading_one_us
      stdc_first_leading_zero_uc stdc_first_leading_zero_ui stdc_first_leading_zero_ul stdc_first_leading_zero_ull stdc_first_leading_zero_us
      stdc_first_trailing_one_uc stdc_first_trailing_one_ui stdc_first_trailing_one_ul stdc_first_trailing_one_ull stdc_first_trailing_one_us
      stdc_first_trailing_zero_uc stdc_first_trailing_zero_ui stdc_first_trailing_zero_ul stdc_first_trailing_zero_ull stdc_first_trailing_zero_us
      stdc_has_single_bit_uc stdc_has_single_bit_ui stdc_has_single_bit_ul stdc_has_single_bit_ull stdc_has_single_bit_us stdc_leading_ones_uc
      stdc_leading_ones_ui stdc_leading_ones_ul stdc_leading_ones_ull stdc_leading_ones_us stdc_leading_zeros_uc stdc_leading_zeros_ui
      stdc_leading_zeros_ul stdc_leading_zeros_ull stdc_leading_zeros_us stdc_trailing_ones_uc stdc_trailing_ones_ui stdc_trailing_ones_ul
      stdc_trailing_ones_ull stdc_trailing_ones_us stdc_trailing_zeros_uc stdc_trailing_zeros_ui stdc_trailing_zeros_ul stdc_trailing_zeros_ull
      stdc_trailing_zeros_us strfmon strfmon_l strfromd strfromf strfromf128 strfroml strtod strtod_l strtod_nan strtof strtof128 strtof128_l
      strtof128_nan strtof_l strtof_nan strtol strtol_l strtold strtold_l strtold_nan strtoll strtoll_l strtoul strtoul_l strtoull strtoull_l sub_n
      submul_1 swapcontext system tens_in_limb uabs ulabs ullabs wcstombs wctomb xpg_basename
    '';
    stdio-common = ''
      _fitoa_word _itoa _itowa asprintf ctermid cuserid dprintf errlist errlist-data errname flockfile fprintf fscanf ftrylockfile funlockfile
      fxprintf gentempfd getline getw grouping_iterator iovfscanf isoc23_fscanf isoc23_scanf isoc23_sscanf isoc23_vfscanf isoc23_vscanf isoc23_vsscanf
      isoc99_fscanf isoc99_scanf isoc99_sscanf isoc99_vfscanf isoc99_vscanf isoc99_vsscanf itoa-digits itoa-udigits itowa-digits perror printf
      printf-parsemb printf-parsewc printf-prs printf_buffer_as_file printf_buffer_done printf_buffer_flush printf_buffer_pad_1 printf_buffer_putc_1
      printf_buffer_puts_1 printf_buffer_to_file printf_buffer_write printf_fp printf_fphex printf_function_invoke printf_size psiginfo psignal putw
      reg-modifier reg-printf reg-type remove rename renameat renameat2 scanf siglist snprintf sprintf sscanf tempnam tempname tmpdir tmpfile
      tmpfile64 tmpnam tmpnam_r translated_number_width vfprintf vfprintf-internal vfscanf vfscanf-internal vfwprintf vfwprintf-internal vfwscanf
      vfwscanf-internal vprintf wprintf_buffer_as_file wprintf_buffer_done wprintf_buffer_flush wprintf_buffer_pad_1 wprintf_buffer_putc_1
      wprintf_buffer_puts_1 wprintf_buffer_to_file wprintf_buffer_write wprintf_function_invoke
    '';
    libio = ''
      __fbufsize __flbf __fpending __fpurge __freadable __freading __fsetlocking __fwritable __fwriting clearerr clearerr_u fcloseall feof feof_u
      ferror ferror_u filedoalloc fileno fileops fmemopen fputc fputc_u fputwc fputwc_u freopen freopen64 fseek fseeko fseeko64 ftello ftello64 fwide
      fwprintf fwscanf genops getc getc_u getchar getchar_u getwc getwc_u getwchar getwchar_u iofclose iofdopen iofflush iofflush_u iofgetpos
      iofgetpos64 iofgets iofgets_u iofgetws iofgetws_u iofopen iofopen64 iofopncook iofputs iofputs_u iofputws iofputws_u iofread iofread_u iofsetpos
      iofsetpos64 ioftell iofwide iofwrite iofwrite_u iogetdelim iogetline iogets iogetwline iopadn iopopen ioputs ioseekoff ioseekpos iosetbuffer
      iosetvbuf ioungetc ioungetwc iovdprintf iovsprintf iovsscanf iovswscanf iowpadn libc_fatal memstream obprintf oldfileops oldfmemopen oldiofclose
      oldiofdopen oldiofgetpos oldiofgetpos64 oldiofopen oldiofsetpos oldiofsetpos64 oldiopopen oldpclose oldstdfiles oldtmpfile pclose peekc putc
      putc_u putchar putchar_u putwc putwc_u putwchar putwchar_u rewind setbuf setlinebuf stdfiles stdio strops swprintf swscanf vasprintf vscanf
      vsnprintf vswprintf vtables vwprintf vwscanf wfiledoalloc wfileops wgenops wmemstream wprintf wscanf wstrops
    '';
    dlfcn = "dladdr dladdr1 dlclose dlerror dlinfo dlmopen dlopen dlopenold dlsym dlvsym libc_dlerror_result";
    nptl = ''
      alloca_cutoff call_once cancellation cleanup cleanup_compat cleanup_defer cleanup_defer_compat cleanup_routine cnd_broadcast cnd_destroy
      cnd_init cnd_signal cnd_timedwait cnd_wait events futex-internal libc-cleanup lowlevellock mtx_destroy mtx_init mtx_lock mtx_timedlock
      mtx_trylock mtx_unlock nptl-stack nptl_deallocate_tsd nptl_free_tcb nptl_nthreads nptl_setxid nptlfreeres old_pthread_cond_broadcast
      old_pthread_cond_destroy old_pthread_cond_init old_pthread_cond_signal old_pthread_cond_timedwait old_pthread_cond_wait pthread_atfork_compat
      pthread_attr_copy pthread_attr_destroy pthread_attr_extension pthread_attr_getaffinity pthread_attr_getdetachstate pthread_attr_getguardsize
      pthread_attr_getinheritsched pthread_attr_getschedparam pthread_attr_getschedpolicy pthread_attr_getscope pthread_attr_getsigmask
      pthread_attr_getstack pthread_attr_getstackaddr pthread_attr_getstacksize pthread_attr_init pthread_attr_setaffinity pthread_attr_setdetachstate
      pthread_attr_setguardsize pthread_attr_setinheritsched pthread_attr_setschedparam pthread_attr_setschedpolicy pthread_attr_setscope
      pthread_attr_setsigmask pthread_attr_setsigmask_internal pthread_attr_setstack pthread_attr_setstackaddr pthread_attr_setstacksize
      pthread_barrier_destroy pthread_barrier_init pthread_barrier_wait pthread_barrierattr_destroy pthread_barrierattr_getpshared
      pthread_barrierattr_init pthread_barrierattr_setpshared pthread_cancel pthread_cleanup_upto pthread_clockjoin pthread_cond_broadcast
      pthread_cond_destroy pthread_cond_init pthread_cond_signal pthread_cond_wait pthread_condattr_destroy pthread_condattr_getclock
      pthread_condattr_getpshared pthread_condattr_init pthread_condattr_setclock pthread_condattr_setpshared pthread_create pthread_detach
      pthread_equal pthread_exit pthread_getaffinity pthread_getattr_default_np pthread_getattr_np pthread_getconcurrency pthread_getcpuclockid
      pthread_getname pthread_getschedparam pthread_getspecific pthread_gettid_np pthread_join pthread_join_common pthread_key_create
      pthread_key_delete pthread_keys pthread_kill pthread_kill_other_threads pthread_mutex_cond_lock pthread_mutex_conf pthread_mutex_consistent
      pthread_mutex_destroy pthread_mutex_getprioceiling pthread_mutex_init pthread_mutex_lock pthread_mutex_setprioceiling pthread_mutex_timedlock
      pthread_mutex_trylock pthread_mutex_unlock pthread_mutexattr_destroy pthread_mutexattr_getprioceiling pthread_mutexattr_getprotocol
      pthread_mutexattr_getpshared pthread_mutexattr_getrobust pthread_mutexattr_gettype pthread_mutexattr_init pthread_mutexattr_setprioceiling
      pthread_mutexattr_setprotocol pthread_mutexattr_setpshared pthread_mutexattr_setrobust pthread_mutexattr_settype pthread_once
      pthread_rwlock_clockrdlock pthread_rwlock_clockwrlock pthread_rwlock_destroy pthread_rwlock_init pthread_rwlock_rdlock
      pthread_rwlock_timedrdlock pthread_rwlock_timedwrlock pthread_rwlock_tryrdlock pthread_rwlock_trywrlock pthread_rwlock_unlock
      pthread_rwlock_wrlock pthread_rwlockattr_destroy pthread_rwlockattr_getkind_np pthread_rwlockattr_getpshared pthread_rwlockattr_init
      pthread_rwlockattr_setkind_np pthread_rwlockattr_setpshared pthread_self pthread_setaffinity pthread_setattr_default_np pthread_setcancelstate
      pthread_setcanceltype pthread_setconcurrency pthread_setname pthread_setschedparam pthread_setschedprio pthread_setspecific pthread_sigmask
      pthread_sigqueue pthread_spin_destroy pthread_spin_init pthread_spin_lock pthread_spin_trylock pthread_spin_unlock pthread_testcancel
      pthread_timedjoin pthread_tryjoin pthread_yield sem_clockwait sem_close sem_destroy sem_getvalue sem_init sem_open sem_post sem_routines
      sem_timedwait sem_unlink sem_wait syscall_cancel thrd_create thrd_current thrd_detach thrd_equal thrd_exit thrd_join thrd_sleep thrd_yield tpp
      tss_create tss_delete tss_get tss_set unwind vars
    '';
    rt = ''
      aio_cancel aio_error aio_fsync aio_misc aio_notify aio_read aio_read64 aio_return aio_sigqueue aio_suspend aio_write aio_write64 lio_listio
      lio_listio64 mq_close mq_getattr mq_notify mq_open mq_receive mq_send mq_setattr mq_timedreceive mq_timedsend mq_unlink shm_open shm_unlink
      timer_create timer_delete timer_getoverr timer_gettime timer_routines timer_settime
    '';
    malloc = ''
      alloc_buffer_alloc_array alloc_buffer_allocate alloc_buffer_copy_bytes alloc_buffer_copy_string alloc_buffer_create_failure dynarray_at_failure
      dynarray_emplace_enlarge dynarray_finalize dynarray_resize dynarray_resize_clear malloc mcheck mtrace obstack reallocarray scratch_buffer_grow
      scratch_buffer_grow_preserve scratch_buffer_set_array_size set-freeres thread-freeres
    '';
    string = ''
      _strerror argz-addsep argz-append argz-count argz-create argz-ctsep argz-delete argz-extract argz-insert argz-next argz-replace argz-stringify
      basename bcopy bzero cacheinfo envz explicit_bzero ffs ffsll memccpy memchr memchr-avx2 memchr-avx2-rtm memchr-evex memchr-evex-rtm
      memchr-evex512 memchr-sse2 memcmp memcmp-avx2-movbe memcmp-avx2-movbe-rtm memcmp-evex-movbe memcmp-sse2 memcmpeq memcmpeq-avx2 memcmpeq-avx2-rtm
      memcmpeq-evex memcmpeq-sse2 memcpy memfrob memmem memmove memmove-avx-unaligned-erms memmove-avx-unaligned-erms-rtm memmove-avx512-no-vzeroupper
      memmove-avx512-unaligned-erms memmove-erms memmove-evex-unaligned-erms memmove-sse2-unaligned-erms memmove-ssse3 mempcpy memrchr memrchr-avx2
      memrchr-avx2-rtm memrchr-evex memrchr-sse2 memset memset-avx2-unaligned-erms memset-avx2-unaligned-erms-rtm memset-avx512-no-vzeroupper
      memset-avx512-unaligned-erms memset-erms memset-evex-unaligned-erms memset-sse2-unaligned-erms memset_explicit rawmemchr rawmemchr-avx2
      rawmemchr-avx2-rtm rawmemchr-evex rawmemchr-evex-rtm rawmemchr-evex512 rawmemchr-sse2 sigabbrev_np sigdescr_np stpcpy stpcpy-avx2
      stpcpy-avx2-rtm stpcpy-evex stpcpy-sse2 stpcpy-sse2-unaligned stpncpy stpncpy-avx2 stpncpy-avx2-rtm stpncpy-evex stpncpy-sse2-unaligned
      strcasecmp strcasecmp_l strcasecmp_l-avx2 strcasecmp_l-avx2-rtm strcasecmp_l-evex strcasecmp_l-nonascii strcasecmp_l-sse2 strcasecmp_l-sse4_2
      strcasestr strcat strcat-avx2 strcat-avx2-rtm strcat-evex strcat-sse2 strcat-sse2-unaligned strchr strchr-avx2 strchr-avx2-rtm strchr-evex
      strchr-evex512 strchr-sse2 strchr-sse2-no-bsf strchrnul strchrnul-avx2 strchrnul-avx2-rtm strchrnul-evex strchrnul-evex512 strchrnul-sse2 strcmp
      strcmp-avx2 strcmp-avx2-rtm strcmp-evex strcmp-sse2 strcmp-sse2-unaligned strcmp-sse4_2 strcoll strcoll_l strcpy strcpy-avx2 strcpy-avx2-rtm
      strcpy-evex strcpy-sse2 strcpy-sse2-unaligned strcspn strcspn-generic strcspn-sse4 strdup strerror strerror_l strerrordesc_np strerrorname_np
      strfry string-inlines strlcat strlcpy strlen strlen-avx2 strlen-avx2-rtm strlen-evex strlen-evex512 strlen-sse2 strncase strncase_l
      strncase_l-avx2 strncase_l-avx2-rtm strncase_l-evex strncase_l-nonascii strncase_l-sse2 strncase_l-sse4_2 strncat strncat-avx2 strncat-avx2-rtm
      strncat-evex strncat-sse2-unaligned strncmp strncmp-avx2 strncmp-avx2-rtm strncmp-evex strncmp-sse2 strncmp-sse4_2 strncpy strncpy-avx2
      strncpy-avx2-rtm strncpy-evex strncpy-sse2-unaligned strndup strnlen strnlen-avx2 strnlen-avx2-rtm strnlen-evex strnlen-evex512 strnlen-sse2
      strpbrk strpbrk-generic strpbrk-sse4 strrchr strrchr-avx2 strrchr-avx2-rtm strrchr-evex strrchr-evex512 strrchr-sse2 strsep strsignal strspn
      strspn-generic strspn-sse4 strstr strstr-sse2-unaligned strtok strtok_r strverscmp strxfrm strxfrm_l swab tls-internal varshift wordcopy
      xpg-strerror
    '';
    wcsmbs = ''
      btowc c16rtomb c32rtomb c8rtomb isoc23_fwscanf isoc23_swscanf isoc23_vfwscanf isoc23_vswscanf isoc23_vwscanf isoc23_wscanf isoc99_fwscanf
      isoc99_swscanf isoc99_vfwscanf isoc99_vswscanf isoc99_vwscanf isoc99_wscanf mbrlen mbrtoc16 mbrtoc32 mbrtoc8 mbrtowc mbsinit mbsnrtowcs
      mbsrtowcs mbsrtowcs_l wcpcpy wcpcpy-avx2 wcpcpy-evex wcpcpy-generic wcpncpy wcpncpy-avx2 wcpncpy-evex wcpncpy-generic wcrtomb wcscasecmp
      wcscasecmp_l wcscat wcscat-avx2 wcscat-evex wcscat-generic wcschr wcschr-avx2 wcschr-avx2-rtm wcschr-evex wcschr-evex512 wcschr-sse2 wcschrnul
      wcscmp wcscmp-avx2 wcscmp-avx2-rtm wcscmp-evex wcscmp-sse2 wcscoll wcscoll_l wcscpy wcscpy-avx2 wcscpy-evex wcscpy-generic wcscpy-ssse3 wcscspn
      wcsdup wcslcat wcslcpy wcslen wcslen-avx2 wcslen-avx2-rtm wcslen-evex wcslen-evex512 wcslen-sse2 wcslen-sse4_1 wcsmbsload wcsncase wcsncase_l
      wcsncat wcsncat-avx2 wcsncat-evex wcsncat-generic wcsncmp wcsncmp-avx2 wcsncmp-avx2-rtm wcsncmp-evex wcsncmp-generic wcsncpy wcsncpy-avx2
      wcsncpy-evex wcsncpy-generic wcsnlen wcsnlen-avx2 wcsnlen-avx2-rtm wcsnlen-evex wcsnlen-evex512 wcsnlen-generic wcsnlen-sse4_1 wcsnrtombs
      wcspbrk wcsrchr wcsrchr-avx2 wcsrchr-avx2-rtm wcsrchr-evex wcsrchr-evex512 wcsrchr-sse2 wcsrtombs wcsspn wcsstr wcstod wcstod_l wcstod_nan
      wcstof wcstof128 wcstof128_l wcstof128_nan wcstof_l wcstof_nan wcstok wcstol wcstol_l wcstold wcstold_l wcstold_nan wcstoll wcstoll_l wcstoul
      wcstoul_l wcstoull wcstoull_l wcswidth wcsxfrm wcsxfrm_l wctob wcwidth wmemchr wmemchr-avx2 wmemchr-avx2-rtm wmemchr-evex wmemchr-evex-rtm
      wmemchr-evex512 wmemchr-sse2 wmemcmp wmemcmp-avx2-movbe wmemcmp-avx2-movbe-rtm wmemcmp-evex-movbe wmemcmp-sse2 wmemcpy wmemmove wmempcpy wmemset
    '';
    time = ''
      adjtime alt_digit asctime clock clock_getcpuclockid clock_getres clock_gettime clock_nanosleep clock_settime ctime ctime_r difftime dysize era
      ftime getdate getitimer gettimeofday gmtime lc-time-cleanup localtime mktime ntp_gettime ntp_gettimex offtime setitimer settimeofday settimezone
      stime strftime strftime_l strptime strptime_l time timegm timespec_get timespec_getres tzfile tzset wcsftime wcsftime_l
    '';
    dirent = ''
      alphasort alphasort64 closedir dirfd fdopendir getdents getdents64 getdirentries getdirentries64 opendir readdir readdir64 readdir64_r readdir_r
      rewinddir scandir scandir-cancel scandir-tail scandir64 scandir64-tail scandirat scandirat64 seekdir telldir versionsort versionsort64
    '';
    posix = ''
      _Fork _exit alarm bsd-getpgrp confstr environ execl execle execlp execv execve execveat execvp execvpe fexecve fnmatch fork fpathconf
      gai_strerror get_child_max getcpu getegid geteuid getgid getgroups getopt getopt1 getpgid getpgrp getpid getppid getresgid getresuid getsid
      getuid glob glob-lstat-compat glob64 glob64-lstat-compat glob64-time64 glob_pattern_p globfree globfree64 globfree64-time64 group_member
      init-posix nanosleep oldglob pathconf pause pidfd_getpid pidfd_spawn pidfd_spawnp posix_madvise pread pread64 procutils pwrite pwrite64 regex
      register-atfork sched_cpualloc sched_cpucount sched_cpufree sched_getaffinity sched_getcpu sched_getp sched_gets sched_primax sched_primin
      sched_rr_gi sched_setaffinity sched_setp sched_sets sched_yield setgid setgroups setpgid setpgrp setresgid setresuid setsid setuid shm-directory
      sleep spawn spawn_faction_addchdir spawn_faction_addclose spawn_faction_addclosefrom spawn_faction_adddup2 spawn_faction_addfchdir
      spawn_faction_addopen spawn_faction_addtcsetpgrp_np spawn_faction_destroy spawn_faction_init spawn_valid_fd spawnattr_destroy
      spawnattr_getcgroup_np spawnattr_getdefault spawnattr_getflags spawnattr_getpgroup spawnattr_getschedparam spawnattr_getschedpolicy
      spawnattr_getsigmask spawnattr_init spawnattr_setcgroup_np spawnattr_setdefault spawnattr_setflags spawnattr_setpgroup spawnattr_setschedparam
      spawnattr_setschedpolicy spawnattr_setsigmask spawni spawnp streams-compat sysconf times uname vfork wait wait3 wait4 waitid waitpid wordexp
    '';
    io = ''
      access chdir chmod chown close close_nocancel close_nocancel_nostatus close_range closefrom copy_file_range creat creat64 dup dup2 dup3
      euidaccess faccessat fallocate fallocate64 fchdir fchmod fchmodat fchown fchownat fcntl fcntl64 fcntl_nocancel file_change_detection flock fstat
      fstat64 fstatat fstatat64 fstatfs fstatfs64 fstatvfs fstatvfs64 fts fts64 fts64-time64 ftw ftw64 ftw64-time64 futimens getcwd getdirname getwd
      internal_statvfs lchmod lchown link linkat lockf lockf64 lseek lseek64 lstat lstat64 mkdir mkdirat mkfifo mkfifoat mknod mknodat open open64
      open64_2 open64_nocancel open_2 open_nocancel openat openat2 openat64 openat64_2 openat64_nocancel openat_2 openat_nocancel pipe pipe2 poll
      posix_fadvise posix_fadvise64 posix_fallocate posix_fallocate64 ppoll pread64_nocancel read read_nocancel readlink readlinkat rmdir sendfile
      sendfile64 stat stat64 stat_t64_cp statfs statfs64 statvfs statvfs64 statx statx_cp symlink symlinkat sync_file_range ttyname ttyname_r umask
      unlink unlinkat utime utimensat write write_nocancel xstatconv
    '';
    termios = ''
      baud cfmakeraw cfsetbaud cfsetspeed isatty isatty_nostatus speed tcdrain tcflow tcflush tcgetattr tcgetpgrp tcgetsid tcsendbrk tcsetattr
      tcsetpgrp
    '';
    resource = "getpriority getrlimit getrlimit64 getrusage nice setpriority setrlimit setrlimit64 ulimit vlimit vtimes";
    misc = ''
      acct adjtimex allocate_once arch_prctl atomic_wide_counter brk capget capset chflags chroot clock_adjtime clone clone-internal
      clone-pidfd-support clone3 closefrom_fallback convert_scm_timestamps create_module daemon delete_module dirname efgcvt efgcvt_r epoll_create
      epoll_create1 epoll_ctl epoll_pwait epoll_pwait2 epoll_wait err error eventfd eventfd_read eventfd_write fanotify_init fanotify_mark fchflags
      fd_to_filename fdatasync fgetxattr flistxattr fremovexattr fsconfig fsetxattr fsmount fsopen fspick fstab fsync ftruncate ftruncate64 futimes
      futimesat fxstat fxstat64 fxstatat fxstatat64 get_kernel_syms getauxval getclktck getdomain getdtsz gethostid gethostname getloadavg getpagesize
      getpass getsysstats gettid getttyent getusershell getxattr gtty hash hsearch hsearch_r hugepages ifunc-impl-list init-misc init_module
      inotify_add_watch inotify_init inotify_init1 inotify_rm_watch insremque ioctl ioperm iopl klogctl lgetxattr listxattr llistxattr lremovexattr
      lsearch lsetxattr lutimes lxstat lxstat64 madvise makedev memfd_create mincore mkdtemp mkostemp mkostemp64 mkostemps mkostemps64 mkstemp
      mkstemp64 mkstemps mkstemps64 mktemp mlock mlock2 mlockall mmap mmap64 mntent mntent_r modify_ldt mount mount_setattr move_mount mprotect mremap
      mseal msync munlock munlockall munmap name_to_handle_at next-prime nfsservctl open_by_handle_at open_tree personality pidfd_getfd pidfd_open
      pidfd_send_signal pivot_root pkey_alloc pkey_free pkey_get pkey_mprotect pkey_set prctl preadv preadv2 preadv64 preadv64v2 prlimit prlimit64
      process_madvise process_mrelease process_vm_readv process_vm_writev pselect pselect32 ptrace pwritev pwritev2 pwritev64 pwritev64v2 qefgcvt
      qefgcvt_r query_module quotactl readahead readv reboot regexp remap_file_pages removexattr revoke sbrk sched_getattr sched_setattr select
      setdomain setegid seteuid setfsgid setfsuid sethostid sethostname setns setregid setreuid setvmaname setxattr signalfd single_threaded splice
      sstk stty stub-syscalls swapoff swapon sync syncfs syscall syscall_clock_gettime sysctl sysinfo syslog tee tgkill timerfd_create timerfd_gettime
      timerfd_settime truncate truncate64 tsearch ttyslot ualarm umount umount2 unshare unwind-link uselib usleep ustat utimes vhangup vmsplice writev
      xmknod xmknodat xstat xstat64
    '';
    socket = ''
      accept accept4 bind cmsg_nxthdr connect getpeername getsockname getsockopt isfdtype listen opensock recv recvfrom recvmmsg recvmsg sa_len send
      sendmmsg sendmsg sendto setsockopt shutdown sockaddr_un_set sockatmark socket socketpair
    '';
    sysvipc = "ftok msgctl msgget msgrcv msgsnd semctl semget semop semtimedop shmat shmctl shmdt shmget";
    gmon = "_mcount gmon mcount prof-freq profil sprofil";
    wctype = "iswctype iswctype_l towctrans towctrans_l wcfuncs wcfuncs_l wctrans wctrans_l wctype wctype_l";
    argp = "argp-ba argp-eexst argp-fmtstream argp-fs-xinl argp-help argp-parse argp-pv argp-pvh argp-xinl";
    debug = ''
      ____longjmp_chk asprintf_chk backtrace backtracesyms backtracesymsfd chk_fail confstr_chk dprintf_chk explicit_bzero_chk fdelt_chk fgets_chk
      fgets_u_chk fgetws_chk fgetws_u_chk fortify_fail fprintf_chk fread_chk fread_u_chk fwprintf_chk getcwd_chk getdomainname_chk getgroups_chk
      gethostname_chk gets_chk getwd_chk inet_ntop_chk inet_pton_chk longjmp_chk mbsnrtowcs_chk mbsrtowcs_chk mbstowcs_chk memcpy_chk
      memcpy_chk-nonshared memmove_chk memmove_chk-nonshared mempcpy_chk mempcpy_chk-nonshared memset_chk memset_chk-nonshared memset_explicit_chk
      noophooks obprintf_chk poll_chk ppoll_chk pread64_chk pread_chk printf_chk read_chk readlink_chk readlinkat_chk readonly-area
      readonly-area-fallback realpath_chk recv_chk recvfrom_chk snprintf_chk sprintf_chk stack_chk_fail stpcpy_chk stpncpy_chk strcat_chk strcpy_chk
      strlcat_chk strlcpy_chk strncat_chk strncpy_chk swprintf_chk ttyname_r_chk vasprintf_chk vdprintf_chk vfprintf_chk vfwprintf_chk vobprintf_chk
      vprintf_chk vsnprintf_chk vsprintf_chk vswprintf_chk vwprintf_chk wcpcpy_chk wcpncpy_chk wcrtomb_chk wcscat_chk wcscpy_chk wcslcat_chk
      wcslcpy_chk wcsncat_chk wcsncpy_chk wcsnrtombs_chk wcsrtombs_chk wcstombs_chk wctomb_chk wmemcpy_chk wmemmove_chk wmempcpy_chk wmemset_chk
      wmemset_chk-nonshared wprintf_chk
    '';
    inet = ''
      bindresvport check_native check_pf deadline ether_aton ether_aton_r ether_line ether_ntoa ether_ntoa_r getipv4sourcefilter getsourcefilter
      herrno herrno-loc htonl htons idna idna_name_classify if_index ifaddrs ifreq in6_addr inet6_opt inet6_option inet6_rth inet6_scopeid_pton
      inet_lnaof inet_mkadr inet_net inet_netof inet_ntoa netlink_assert_response rcmd rexec ruserpass setipv4sourcefilter setsourcefilter
    '';
    resolv = ''
      dn_comp dn_expand dn_skipname dns-canon dns-host dns-network gai_cancel gai_error gai_misc gai_notify gai_sigqueue gai_suspend getaddrinfo_a
      herror inet_addr inet_ntop inet_pton inet_pton_length ns_makecanon ns_name_compress ns_name_length_uncompressed ns_name_ntop ns_name_pack
      ns_name_pton ns_name_skip ns_name_uncompress ns_name_unpack ns_rr_cursor_init ns_rr_cursor_next ns_samebinaryname ns_samename nsap_addr
      nss_dns_functions res-close res-name-checking res-noaaaa res-state res_context_hostalias res_enable_icmp res_get_nsaddr res_hconf res_init
      res_libc res_mkquery res_nameinquery res_queriesmatch res_query res_randomid res_send resolv_conf resolv_context
    '';
    nss = ''
      alias-lookup compat-lookup digits_dots ether_hton ether_ntoh ethers-lookup fgetgrent fgetgrent_r fgetpwent fgetpwent_r fgetsgent fgetsgent_r
      fgetspent fgetspent_r files-alias files-ethers files-grp files-hosts files-init files-initgroups files-netgrp files-network files-proto
      files-pwd files-rpc files-service files-sgrp files-spwd getaddrinfo getaliasent getaliasent_r getaliasname getaliasname_r getgrent getgrent_r
      getgrgid getgrgid_r getgrnam getgrnam_r gethstbyad gethstbyad_r gethstbynm gethstbynm2 gethstbynm2_r gethstbynm_r gethstent gethstent_r
      getnameinfo getnetbyad getnetbyad_r getnetbynm getnetbynm_r getnetent getnetent_r getnetgrent getnetgrent_r getnssent getnssent_r getproto
      getproto_r getprtent getprtent_r getprtname getprtname_r getpw getpwent getpwent_r getpwnam getpwnam_r getpwuid getpwuid_r getrpcbyname
      getrpcbyname_r getrpcbynumber getrpcbynumber_r getrpcent getrpcent_r getservent getservent_r getsgent getsgent_r getsgnam getsgnam_r getspent
      getspent_r getspnam getspnam_r getsrvbynm getsrvbynm_r getsrvbypt getsrvbypt_r grp-lookup grp-merge hosts-lookup initgroups key-lookup lckpwdf
      netgrp-lookup network-lookup nss_action nss_action_parse nss_database nss_fgetent_r nss_files_data nss_files_fopen nss_files_functions nss_hash
      nss_module nss_parse_line_result nss_readline nsswitch proto-lookup putgrent putpwent putsgent putspent pwd-lookup rewrite_field rpc-lookup
      service-lookup sgetsgent sgetsgent_r sgetspent sgetspent_r sgrp-lookup spwd-lookup valid_field valid_list_field
    '';
    sunrpc = ''
      auth_des auth_none auth_unix authdes_prot authuxprot clnt_gen clnt_perr clnt_raw clnt_simp clnt_tcp clnt_udp clnt_unix create_xid des_crypt
      des_impl des_soft get_myaddr getrpcport key_call key_prot netname openchild pm_getmaps pm_getport pmap_clnt pmap_prot pmap_prot2 pmap_rmt
      publickey rpc_cmsg rpc_common rpc_dtable rpc_gethostbyname rpc_prot rpc_thread rtime svc svc_auth svc_authux svc_raw svc_run svc_simple svc_tcp
      svc_udp svc_unix svcauth_des xcrypt xdr xdr_array xdr_float xdr_intXX_t xdr_mem xdr_rec xdr_ref xdr_sizeof xdr_stdio
    '';
    login = ''
      endutxent forkpty getlogin getlogin_r getlogin_r_chk getpt getutent getutent_r getutid getutid_r getutline getutline_r getutmp getutmpx
      getutxent getutxid getutxline grantpt login login_tty logout logwtmp openpty ptsname ptsname_r_chk pututxline setlogin setutxent unlockpt
      updwtmp updwtmpx utmp_file utmpname utmpxname
    '';
    elf = "dl-addr dl-addr-obj dl-iteratephdr dl-libc dl-sym get-cpuid-feature-leaf libc-dl-profstub libc-dl_find_object libc_early_init";
  };
  libm = {
    math = ''
      cabs cabsf cabsf128 cabsl carg cargf cargf128 cargl cimag cimagf cimagf128 cimagl conj conjf conjf128 conjl creal crealf crealf128 creall e_acos
      e_acosf e_acosf128 e_acosh e_acoshf e_acoshf128 e_acoshl e_acosl e_asin e_asin-fma e_asin-fma4 e_asinf e_asinf128 e_asinl e_atan2 e_atan2-avx
      e_atan2-fma e_atan2-fma4 e_atan2f e_atan2f128 e_atan2l e_atanh e_atanh-fma e_atanhf e_atanhf128 e_atanhl e_cosh e_cosh-fma e_cosh_data e_coshf
      e_coshf128 e_coshl e_coshsinh_data e_exp e_exp-avx e_exp-fma e_exp-fma4 e_exp10 e_exp10f e_exp10f128 e_exp10l e_exp2 e_exp2f e_exp2f-fma
      e_exp2f128 e_exp2f_data e_exp2l e_exp_data e_expf e_expf-fma e_expf128 e_expl e_fmod e_fmodf e_fmodf128 e_fmodl e_gamma_r e_gammaf128_r
      e_gammaf_r e_gammal_r e_hypot e_hypotf e_hypotf128 e_hypotl e_ilogb e_ilogbf e_ilogbf128 e_ilogbl e_j0 e_j0f e_j0f128 e_j0l e_j1 e_j1f e_j1f128
      e_j1l e_jn e_jnf e_jnf128 e_jnl e_lgamma_r e_lgammaf128_r e_lgammaf_r e_lgammal_r e_log e_log-avx e_log-fma e_log-fma4 e_log10 e_log10f
      e_log10f128 e_log10l e_log2 e_log2-fma e_log2_data e_log2f e_log2f-fma e_log2f128 e_log2f_data e_log2l e_log_data e_logf e_logf-fma e_logf128
      e_logf_data e_logl e_pow e_pow-fma e_pow-fma4 e_pow_log_data e_powf e_powf-fma e_powf128 e_powf_log2_data e_powl e_rem_pio2 e_rem_pio2f128
      e_rem_pio2l e_remainder e_remainderf e_remainderf128 e_remainderl e_scalb e_scalbf e_scalbf128 e_scalbl e_sincoshf_data e_sinh e_sinh-fma
      e_sinh_data e_sinhf e_sinhf128 e_sinhl e_sqrt e_sqrtf e_sqrtf128 e_sqrtl e_tanh_data fclrexcpt fedisblxcpt feenablxcpt fegetenv fegetexcept
      fegetmode fegetround feholdexcpt fesetenv fesetexcept fesetmode fesetround fetestexceptflag feupdateenv fgetexcptflg fraiseexcpt fsetexcptflg
      ftestexcept gamma_productf128 gamma_productl k_casinh k_casinhf k_casinhf128 k_casinhl k_cosf128 k_cosl k_rem_pio2 k_sincosf128 k_sincosl
      k_sinf128 k_sinl k_standard k_standardf k_standardl k_tan k_tanf k_tanf128 k_tanl lgamma_negf128 lgamma_negl lgamma_productf128 lgamma_productl
      m_copysign m_copysignf m_copysignf128 m_copysignl m_finite m_finitef m_finitef128 m_finitel m_frexp m_frexpf m_frexpf128 m_frexpl m_isinf
      m_isinff m_isinff128 m_isinfl m_isnan m_isnanf m_isnanf128 m_isnanl m_ldexp m_ldexpf m_ldexpf128 m_ldexpl m_modf m_modf-avx m_modf-sse4_1
      m_modff m_modff-avx m_modff-sse4_1 m_modff128 m_modfl m_scalbn m_scalbnf m_scalbnf128 m_scalbnl m_signbit m_signbitf m_signbitf128 m_signbitl
      math_err math_errf powl_helper s_acospi s_acospif s_acospif128 s_acospil s_asincosf_data s_asincosh_data s_asincoshf_data s_asincospif_data
      s_asinh s_asinhf s_asinhf128 s_asinhl s_asinpi s_asinpif s_asinpif128 s_asinpil s_atan s_atan-avx s_atan-fma s_atan-fma4 s_atan2pi s_atan2pif
      s_atan2pif128 s_atan2pil s_atanf s_atanf128 s_atanh_data s_atanl s_atanpi s_atanpif s_atanpif128 s_atanpil s_cacos s_cacosf s_cacosf128 s_cacosh
      s_cacoshf s_cacoshf128 s_cacoshl s_cacosl s_canonicalize s_canonicalizef s_canonicalizef128 s_canonicalizel s_casin s_casinf s_casinf128
      s_casinh s_casinhf s_casinhf128 s_casinhl s_casinl s_catan s_catanf s_catanf128 s_catanh s_catanhf s_catanhf128 s_catanhl s_catanl s_cbrt
      s_cbrtf s_cbrtf128 s_cbrtl s_ccos s_ccosf s_ccosf128 s_ccosh s_ccoshf s_ccoshf128 s_ccoshl s_ccosl s_ceil s_ceil-c s_ceil-sse4_1 s_ceilf
      s_ceilf-c s_ceilf-sse4_1 s_ceilf128 s_ceill s_cexp s_cexpf s_cexpf128 s_cexpl s_clog s_clog10 s_clog10f s_clog10f128 s_clog10l s_clogf
      s_clogf128 s_clogl s_compat_fromfp s_compat_fromfpf s_compat_fromfpf128 s_compat_fromfpl s_compat_fromfpx s_compat_fromfpxf s_compat_fromfpxf128
      s_compat_fromfpxl s_compat_ufromfp s_compat_ufromfpf s_compat_ufromfpf128 s_compat_ufromfpl s_compat_ufromfpx s_compat_ufromfpxf
      s_compat_ufromfpxf128 s_compat_ufromfpxl s_compoundn s_compoundnf s_compoundnf128 s_compoundnl s_cos s_cosf s_cosf-fma s_cosf-sse2 s_cosf128
      s_cosl s_cospi s_cospif s_cospif128 s_cospil s_cpow s_cpowf s_cpowf128 s_cpowl s_cproj s_cprojf s_cprojf128 s_cprojl s_csin s_csinf s_csinf128
      s_csinh s_csinhf s_csinhf128 s_csinhl s_csinl s_csqrt s_csqrtf s_csqrtf128 s_csqrtl s_ctan s_ctanf s_ctanf128 s_ctanh s_ctanhf s_ctanhf128
      s_ctanhl s_ctanl s_daddl s_ddivl s_dfmal s_dmull s_dsqrtl s_dsubl s_erf s_erf_common s_erf_data s_erfc s_erfc_data s_erfcf s_erfcf128 s_erfcl
      s_erff s_erff128 s_erfl s_exp10m1 s_exp10m1f s_exp10m1f-fma s_exp10m1f128 s_exp10m1l s_exp2m1 s_exp2m1f s_exp2m1f-fma s_exp2m1f128 s_exp2m1l
      s_expm1 s_expm1-fma s_expm1f s_expm1f128 s_expm1l s_f32addf128 s_f32divf128 s_f32fmaf128 s_f32mulf128 s_f32sqrtf128 s_f32subf128 s_f32xaddf64
      s_f32xdivf64 s_f32xfmaf64 s_f32xmulf64 s_f32xsqrtf64 s_f32xsubf64 s_f64addf128 s_f64divf128 s_f64fmaf128 s_f64mulf128 s_f64sqrtf128 s_f64subf128
      s_f64xaddf128 s_f64xdivf128 s_f64xfmaf128 s_f64xmulf128 s_f64xsqrtf128 s_f64xsubf128 s_fabs s_fabsf s_fabsf128 s_fabsl s_fadd s_faddl s_fdim
      s_fdimf s_fdimf128 s_fdiml s_fdiv s_fdivl s_ffma s_ffmal s_floor s_floor-c s_floor-sse4_1 s_floorf s_floorf-c s_floorf-sse4_1 s_floorf128
      s_floorl s_fma s_fmaf s_fmaf128 s_fmal s_fmax s_fmaxf s_fmaxf128 s_fmaximum s_fmaximum_mag s_fmaximum_mag_num s_fmaximum_mag_numf
      s_fmaximum_mag_numf128 s_fmaximum_mag_numl s_fmaximum_magf s_fmaximum_magf128 s_fmaximum_magl s_fmaximum_num s_fmaximum_numf s_fmaximum_numf128
      s_fmaximum_numl s_fmaximumf s_fmaximumf128 s_fmaximuml s_fmaxl s_fmaxmag s_fmaxmagf s_fmaxmagf128 s_fmaxmagl s_fmin s_fminf s_fminf128
      s_fminimum s_fminimum_mag s_fminimum_mag_num s_fminimum_mag_numf s_fminimum_mag_numf128 s_fminimum_mag_numl s_fminimum_magf s_fminimum_magf128
      s_fminimum_magl s_fminimum_num s_fminimum_numf s_fminimum_numf128 s_fminimum_numl s_fminimumf s_fminimumf128 s_fminimuml s_fminl s_fminmag
      s_fminmagf s_fminmagf128 s_fminmagl s_fmul s_fmull s_fpclassify s_fpclassifyf s_fpclassifyf128 s_fpclassifyl s_fromfp s_fromfpf s_fromfpf128
      s_fromfpl s_fromfpx s_fromfpxf s_fromfpxf128 s_fromfpxl s_fsqrt s_fsqrtl s_fsub s_fsubl s_getpayload s_getpayloadf s_getpayloadf128
      s_getpayloadl s_iscanonicall s_iseqsig s_iseqsigf s_iseqsigf128 s_iseqsigl s_issignaling s_issignalingf s_issignalingf128 s_issignalingl
      s_lib_version s_llrint s_llrintf s_llrintf128 s_llrintl s_llround s_llroundf s_llroundf128 s_llroundl s_log10p1 s_log10p1f s_log10p1f128
      s_log10p1l s_log1p s_log1p-fma s_log1pf s_log1pf128 s_log1pl s_log2p1 s_log2p1f s_log2p1f128 s_log2p1l s_logb s_logbf s_logbf128 s_logbl s_lrint
      s_lrintf s_lrintf128 s_lrintl s_lround s_lroundf s_lroundf128 s_lroundl s_matherr s_nan s_nanf s_nanf128 s_nanl s_nearbyint s_nearbyint-c
      s_nearbyint-sse4_1 s_nearbyintf s_nearbyintf-c s_nearbyintf-sse4_1 s_nearbyintf128 s_nearbyintl s_nextafter s_nextafterf s_nextafterf128
      s_nextafterl s_nextdown s_nextdownf s_nextdownf128 s_nextdownl s_nexttoward s_nexttowardf s_nexttowardf128 s_nexttowardl s_nextup s_nextupf
      s_nextupf128 s_nextupl s_pown s_pownf s_pownf128 s_pownl s_powr s_powrf s_powrf128 s_powrl s_remquo s_remquof s_remquof128 s_remquol s_rint
      s_rint-c s_rint-sse4_1 s_rintf s_rintf-c s_rintf-sse4_1 s_rintf128 s_rintl s_rootn s_rootnf s_rootnf128 s_rootnl s_round s_roundeven
      s_roundeven-c s_roundeven-sse4_1 s_roundevenf s_roundevenf-c s_roundevenf-sse4_1 s_roundevenf128 s_roundevenl s_roundf s_roundf128 s_roundl
      s_rsqrt s_rsqrtf s_rsqrtf128 s_rsqrtl s_scalbln s_scalblnf s_scalblnf128 s_scalblnl s_setpayload s_setpayloadf s_setpayloadf128 s_setpayloadl
      s_setpayloadsig s_setpayloadsigf s_setpayloadsigf128 s_setpayloadsigl s_signgam s_significand s_significandf s_significandf128 s_significandl
      s_sin s_sin-avx s_sin-fma s_sin-fma4 s_sincos s_sincos-avx s_sincos-fma s_sincos-fma4 s_sincosf s_sincosf-fma s_sincosf-sse2 s_sincosf128
      s_sincosf_data s_sincosl s_sincospif_data s_sinf s_sinf-fma s_sinf-sse2 s_sinf128 s_sinl s_sinpi s_sinpif s_sinpif128 s_sinpil s_tan s_tan-avx
      s_tan-fma s_tan-fma4 s_tanf s_tanf128 s_tanh s_tanh-fma s_tanhf s_tanhf128 s_tanhl s_tanl s_tanpi s_tanpif s_tanpif128 s_tanpil s_totalorder
      s_totalorderf s_totalorderf128 s_totalorderl s_totalordermag s_totalordermagf s_totalordermagf128 s_totalordermagl s_trunc s_trunc-c
      s_trunc-sse4_1 s_truncf s_truncf-c s_truncf-sse4_1 s_truncf128 s_truncl s_ufromfp s_ufromfpf s_ufromfpf128 s_ufromfpl s_ufromfpx s_ufromfpxf
      s_ufromfpxf128 s_ufromfpxl sfp-exceptions sincostab t_sincosf128 t_sincosl w_acos w_acos_compat w_acosf w_acosf128 w_acosf_compat w_acosh
      w_acosh_compat w_acoshf w_acoshf128 w_acoshf_compat w_acoshl w_acoshl_compat w_acosl w_acosl_compat w_asin w_asin_compat w_asinf w_asinf128
      w_asinf_compat w_asinl w_asinl_compat w_atan2 w_atan2_compat w_atan2f w_atan2f128 w_atan2f_compat w_atan2l w_atan2l_compat w_atanh
      w_atanh_compat w_atanhf w_atanhf128 w_atanhf_compat w_atanhl w_atanhl_compat w_cosh w_cosh_compat w_coshf w_coshf128 w_coshf_compat w_coshl
      w_coshl_compat w_exp w_exp10 w_exp10_compat w_exp10f w_exp10f128 w_exp10f_compat w_exp10l w_exp10l_compat w_exp2 w_exp2_compat w_exp2f
      w_exp2f128 w_exp2f_compat w_exp2l w_exp2l_compat w_exp_compat w_expf w_expf128 w_expf_compat w_expl w_expl_compat w_fmod w_fmod_compat w_fmodf
      w_fmodf128 w_fmodf_compat w_fmodl w_fmodl_compat w_hypot w_hypot_compat w_hypotf w_hypotf128 w_hypotf_compat w_hypotl w_hypotl_compat w_ilogb
      w_ilogbf w_ilogbf128 w_ilogbl w_j0 w_j0_compat w_j0f w_j0f128 w_j0f_compat w_j0l w_j0l_compat w_j1 w_j1_compat w_j1f w_j1f128 w_j1f_compat w_j1l
      w_j1l_compat w_jn w_jn_compat w_jnf w_jnf128 w_jnf_compat w_jnl w_jnl_compat w_lgamma w_lgamma_compat w_lgamma_compat2 w_lgamma_compatf
      w_lgamma_compatl w_lgamma_r w_lgamma_r_compat w_lgammaf w_lgammaf128 w_lgammaf128_r w_lgammaf_compat2 w_lgammaf_r w_lgammaf_r_compat w_lgammal
      w_lgammal_compat2 w_lgammal_r w_lgammal_r_compat w_llogb w_llogbf w_llogbf128 w_llogbl w_log w_log10 w_log10_compat w_log10f w_log10f128
      w_log10f_compat w_log10l w_log10l_compat w_log1p w_log1pf w_log1pf128 w_log1pl w_log2 w_log2_compat w_log2f w_log2f128 w_log2f_compat w_log2l
      w_log2l_compat w_log_compat w_logf w_logf128 w_logf_compat w_logl w_logl_compat w_pow w_pow_compat w_powf w_powf128 w_powf_compat w_powl
      w_powl_compat w_remainder w_remainder_compat w_remainderf w_remainderf128 w_remainderf_compat w_remainderl w_remainderl_compat w_scalb
      w_scalb_compat w_scalbf w_scalbf128 w_scalbf_compat w_scalbl w_scalbl_compat w_scalbln w_scalblnf w_scalblnf128 w_scalblnl w_sinh w_sinh_compat
      w_sinhf w_sinhf128 w_sinhf_compat w_sinhl w_sinhl_compat w_sqrt w_sqrt_compat w_sqrtf w_sqrtf128 w_sqrtf_compat w_sqrtl w_sqrtl_compat w_tgamma
      w_tgamma_compat w_tgammaf w_tgammaf128 w_tgammaf_compat w_tgammal w_tgammal_compat x2y2m1 x2y2m1f x2y2m1f128 x2y2m1l
    '';
  };
  libresolv = {
    resolv = ''
      base64 compat-gethnamaddr compat-hooks inet_net_ntop inet_net_pton inet_neta ns_date ns_name ns_netint ns_parse ns_print ns_samedomain ns_ttl
      res-putget res_data res_debug res_hostalias res_isourserver resolv-deprecated
    '';
  };
  rtld = {
    elf = ''
      dl-audit dl-brk dl-cache dl-call-libc-early-init dl-call_fini dl-catch dl-close dl-compat dl-debug dl-debug-symbols dl-debug_state dl-deps
      dl-diagnostics dl-diagnostics-cpu dl-diagnostics-kernel dl-environ dl-exception dl-execstack dl-execstack-tunable dl-find_object dl-fini
      dl-get-cpu-features dl-getcwd dl-hwcaps dl-hwcaps-subdirs dl-hwcaps_split dl-init dl-libc_freeres dl-load dl-lookup dl-lookup-direct
      dl-map-segment-align dl-minimal dl-minimal-malloc dl-misc dl-mutex dl-object dl-open dl-openat64 dl-opendir dl-origin dl-printf dl-profile
      dl-readonly-area dl-reloc dl-rseq-symbols dl-runtime dl-sbrk dl-scope dl-scratch-buffer dl-setup_hash dl-sort-maps dl-sysdep
      dl-thread_gscope_wait dl-tls dl-tls_init_tp dl-tlsdesc dl-trampoline dl-tunables dl-usage dl-version dl-write rtld tls_get_addr tlsdesc
    '';
  };
  # what the loader borrows from libc, if it wants it
  rtld-libc = {
    csu = "check_fds errno";
    debug = "memcpy_chk memmove_chk mempcpy_chk memset_chk stpcpy_chk strcpy_chk";
    dirent = "closedir fdopendir getdents64 readdir64 rewinddir";
    elf = "dl-addr-obj";
    gmon = "prof-freq profil";
    io = ''
      access close_nocancel close_nocancel_nostatus fcntl_nocancel fstat64 fstatat64 lseek64 lstat64 open64_nocancel openat64 pread64_nocancel
      read_nocancel readlink stat64 write_nocancel
    '';
    malloc = "scratch_buffer_set_array_size";
    misc = "fd_to_filename mmap64 mprotect munmap setvmaname";
    nptl = "lowlevellock";
    posix = "_exit environ getpid uname";
    setjmp = "__longjmp setjmp";
    signal = "libc_sigaction";
    stdio-common = "_fitoa_word errname itoa-udigits";
    stdlib = "getenv";
    string = ''
      cacheinfo memchr memchr-avx2 memchr-avx2-rtm memchr-evex memchr-evex-rtm memchr-evex512 memchr-sse2 memcmp memcmp-avx2-movbe
      memcmp-avx2-movbe-rtm memcmp-evex-movbe memcmp-sse2 memcpy memmove memmove-avx-unaligned-erms memmove-avx-unaligned-erms-rtm
      memmove-avx512-no-vzeroupper memmove-avx512-unaligned-erms memmove-erms memmove-evex-unaligned-erms memmove-sse2-unaligned-erms memmove-ssse3
      mempcpy memset memset-avx2-unaligned-erms memset-avx2-unaligned-erms-rtm memset-avx512-no-vzeroupper memset-avx512-unaligned-erms memset-erms
      memset-evex-unaligned-erms memset-sse2-unaligned-erms stpcpy stpcpy-avx2 stpcpy-avx2-rtm stpcpy-evex stpcpy-sse2 stpcpy-sse2-unaligned strcat
      strcat-avx2 strcat-avx2-rtm strcat-evex strcat-sse2 strcat-sse2-unaligned strchr strchr-avx2 strchr-avx2-rtm strchr-evex strchr-evex512
      strchr-sse2 strchr-sse2-no-bsf strchrnul strchrnul-avx2 strchrnul-avx2-rtm strchrnul-evex strchrnul-evex512 strchrnul-sse2 strcmp strcmp-avx2
      strcmp-avx2-rtm strcmp-evex strcmp-sse2 strcmp-sse2-unaligned strcmp-sse4_2 strcpy strcpy-avx2 strcpy-avx2-rtm strcpy-evex strcpy-sse2
      strcpy-sse2-unaligned strcspn strcspn-generic strcspn-sse4 strdup strerrorname_np strlen strlen-avx2 strlen-avx2-rtm strlen-evex strlen-evex512
      strlen-sse2 strncmp strncmp-avx2 strncmp-avx2-rtm strncmp-evex strncmp-sse2 strncmp-sse4_2 strncpy strncpy-avx2 strncpy-avx2-rtm strncpy-evex
      strncpy-sse2-unaligned strnlen strnlen-avx2 strnlen-avx2-rtm strnlen-evex strnlen-evex512 strnlen-sse2 varshift
    '';
    time = "setitimer";
  };
  libpthread = {
    nptl = "libpthread-compat";
  };
  librt = {
    rt = "librt-compat rt-unwind-resume";
  };
  libdl = {
    dlfcn = "libdl-compat";
  };
  libutil = {
    login = "libutil-compat";
  };
  libanl = {
    resolv = "libanl-compat";
  };
  nonshared = {
    stdlib = "at_quick_exit atexit";
    nptl = "pthread_atfork";
    debug = "stack_chk_fail_local";
  };
  # those that lock what they write to
  locks = {
    debug = ''
      asprintf_chk dprintf_chk fgets_chk fgets_u_chk fgetws_chk fgetws_u_chk fprintf_chk fread_chk fread_u_chk fwprintf_chk gets_chk obprintf_chk
      printf_chk snprintf_chk sprintf_chk swprintf_chk vasprintf_chk vdprintf_chk vfprintf_chk vfwprintf_chk vprintf_chk vsnprintf_chk vsprintf_chk
      vswprintf_chk vwprintf_chk wprintf_chk
    '';
    nss = "fgetgrent_r fgetpwent_r fgetsgent_r fgetspent_r putgrent putpwent putsgent putspent";
    posix = "fork";
    stdlib = "strfmon strfmon_l strfromd strfromf strfromf128 strfroml";
  };
  # those that clean up when a thread is cancelled in them, or an error is thrown through them
  throws = {
    csu = "unwind-resume";
    signal = "sigpause sigsuspend sigtimedwait sigwait sigwaitinfo";
    stdlib = "bsearch fmtmsg qsort system";
    stdio-common = ''
      cuserid fprintf fscanf isoc23_fscanf isoc23_scanf isoc23_vfscanf isoc23_vscanf isoc99_fscanf isoc99_scanf isoc99_vfscanf isoc99_vscanf printf
      psignal scanf tempname tmpfile tmpfile64 vfprintf vfscanf vfwprintf vfwscanf vprintf
    '';
    libio = ''
      fileops fputc fputwc freopen freopen64 fseek fseeko fseeko64 ftello ftello64 fwide genops getc getchar getwc getwchar iofclose iofflush
      iofgetpos iofgetpos64 iofgets iofgetws iofopen iofopen64 iofputs iofputws iofread iofsetpos iofsetpos64 ioftell iofwrite iogetdelim iogetline
      iogets iogetwline ioputs ioseekoff ioseekpos iosetbuffer iosetvbuf ioungetc ioungetwc oldfileops oldiofclose oldiofgetpos oldiofgetpos64
      oldiofopen oldiofsetpos oldiofsetpos64 oldtmpfile peekc putc putchar putwc putwchar rewind wfileops wgenops
    '';
    nptl = ''
      cancellation futex-internal pthread_cancel pthread_clockjoin pthread_cond_wait pthread_exit pthread_join pthread_kill pthread_once
      pthread_setcancelstate pthread_setcanceltype pthread_testcancel pthread_timedjoin sem_clockwait sem_timedwait sem_wait unwind
    '';
    rt = "aio_suspend mq_receive mq_send mq_timedreceive mq_timedsend";
    malloc = "obstack";
    wcsmbs = "isoc23_fwscanf isoc23_vfwscanf isoc23_vwscanf isoc23_wscanf isoc99_fwscanf isoc99_vfwscanf isoc99_vwscanf isoc99_wscanf";
    time = "clock_nanosleep getdate";
    dirent = "scandir scandir-tail scandir64 scandir64-tail";
    posix = ''
      fpathconf getopt glob glob64 nanosleep pathconf pause pread pread64 pwrite pwrite64 sleep spawn spawni spawnp sysconf wait wait4 waitid waitpid
      wordexp
    '';
    io = ''
      close creat creat64 fallocate fallocate64 fcntl fcntl64 fstatfs fstatvfs fts fts64 fts64-time64 ftw ftw64 ftw64-time64 lockf lockf64 open open64
      poll posix_fallocate posix_fallocate64 ppoll read statfs statvfs write
    '';
    termios = "tcdrain";
    misc = ''
      err error fdatasync fsync gethostid getpass getsysstats getusershell lsearch mkstemp mkstemp64 msync open_by_handle_at preadv preadv2 preadv64
      preadv64v2 pselect pselect32 pwritev pwritev2 pwritev64 pwritev64v2 readv select splice syslog tee tsearch usleep vmsplice writev
    '';
    socket = "accept connect recv recvfrom recvmmsg recvmsg send sendmmsg sendmsg sendto";
    sysvipc = "msgrcv msgsnd";
    argp = "argp-fmtstream argp-help argp-parse";
    debug = ''
      dprintf_chk fgets_chk fgets_u_chk fgetws_chk fgetws_u_chk fprintf_chk fread_chk fread_u_chk fwprintf_chk gets_chk pread64_chk pread_chk
      printf_chk read_chk recv_chk recvfrom_chk vdprintf_chk vfprintf_chk vfwprintf_chk vprintf_chk vwprintf_chk wprintf_chk
    '';
    inet = "check_pf rcmd";
    resolv = "res_hconf";
    nss = ''
      fgetgrent fgetgrent_r fgetsgent fgetsgent_r fgetspent fgetspent_r getaddrinfo getaliasent getaliasent_r getgrent getgrent_r getgrgid getgrgid_r
      getgrnam getgrnam_r gethstbyad gethstbyad_r gethstbynm gethstbynm2 gethstbynm2_r gethstbynm_r gethstent gethstent_r getnetbyad getnetbyad_r
      getnetbynm getnetbynm_r getnetent getnetent_r getnetgrent getnetgrent_r getprtent getprtent_r getpw getpwent getpwent_r getrpcent getrpcent_r
      getservent getservent_r getsgent getsgent_r getsgnam getsgnam_r getspent getspent_r getspnam getspnam_r initgroups putgrent putsgent putspent
    '';
    sunrpc = "auth_unix clnt_perr key_call openchild pmap_rmt";
    login = "getpt";
    elf = "dl-iteratephdr dl-lookup dl-runtime";
  };
  headers = {
    general = ''
      a.out bits/a.out bits/atomic_wide_counter bits/byteswap bits/cloexec bits/confname bits/dirent bits/dirent_ext bits/dl_find_object bits/dlfcn
      bits/elfclass bits/endianness bits/environments bits/epoll bits/errno bits/eventfd bits/fcntl bits/fcntl-linux bits/fcntl-linux-fortify
      bits/fenv bits/floatn bits/floatn-common bits/flt-eval-method bits/fp-fast bits/fp-logb bits/hwcap bits/in bits/indirect-return bits/initspin
      bits/inotify bits/ioctl-types bits/ioctls bits/ipc bits/ipc-perm bits/ipctypes bits/iscanonical bits/libc-header-start bits/libm-simd-decl-stubs
      bits/link bits/link_lavcurrent bits/local_lim bits/long-double bits/math-vector bits/mathdef bits/mman bits/mman-linux
      bits/mman-map-flags-generic bits/mman-shared bits/mman_ext bits/mqueue bits/msq bits/netdb bits/openat2 bits/param bits/platform/features
      bits/platform/x86 bits/poll bits/posix_opt bits/procfs bits/procfs-extra bits/procfs-id bits/procfs-prregset bits/pthread_stack_min
      bits/pthread_stack_min-dynamic bits/pthreadtypes bits/pthreadtypes-arch bits/ptrace-shared bits/resource bits/rseq bits/sched bits/select
      bits/sem bits/semaphore bits/setjmp bits/shm bits/shmlba bits/sigaction bits/sigcontext bits/sigevent-consts bits/siginfo-arch
      bits/siginfo-consts bits/siginfo-consts-arch bits/signal_ext bits/signalfd bits/signum-arch bits/signum-generic bits/sigstack bits/sigstksz
      bits/sigthread bits/sockaddr bits/socket bits/socket-constants bits/socket_type bits/spawn_ext bits/ss_flags bits/stat bits/statfs bits/statvfs
      bits/statx bits/stdint-intn bits/stdint-least bits/stdint-uintn bits/stdio_lim bits/stdlib-bsearch bits/struct_mutex bits/struct_rwlock
      bits/struct_stat bits/struct_stat_time64_helper bits/syslog-path bits/sysmacros bits/termios bits/termios-baud bits/termios-c_cc
      bits/termios-c_cflag bits/termios-c_iflag bits/termios-c_lflag bits/termios-c_oflag bits/termios-cbaud bits/termios-misc bits/termios-struct
      bits/termios-tcflow bits/thread-shared-types bits/time bits/time64 bits/timerfd bits/timesize bits/timex bits/types/__sigset_t
      bits/types/error_t bits/types/idtype_t bits/types/once_flag bits/types/sigevent_t bits/types/siginfo_t bits/types/stack_t
      bits/types/struct_msqid64_ds bits/types/struct_msqid64_ds_helper bits/types/struct_msqid_ds bits/types/struct_sched_param
      bits/types/struct_semid64_ds bits/types/struct_semid64_ds_helper bits/types/struct_semid_ds bits/types/struct_shmid64_ds
      bits/types/struct_shmid64_ds_helper bits/types/struct_shmid_ds bits/typesizes bits/uintn-identity bits/uio-ext bits/uio_lim bits/unistd_ext
      bits/utmp bits/utmpx bits/utsname bits/waitflags bits/waitstatus bits/wchar bits/wordsize features-time64 finclude/math-vector-fortran
      fpu_control ieee754 net/ethernet net/if net/if_arp net/if_packet net/if_ppp net/if_shaper net/if_slip net/ppp-comp net/ppp_defs net/route
      netash/ash netatalk/at netax25/ax25 neteconet/ec netinet/if_ether netinet/if_fddi netinet/if_tr netinet/in_systm netinet/ip netinet/ip_icmp
      netinet/tcp netinet/udp netipx/ipx netiucv/iucv netpacket/packet netrom/netrom netrose/rose nfs/nfs paths proc_service pthread scsi/scsi
      scsi/scsi_ioctl scsi/sg semaphore sys/acct sys/debugreg sys/elf sys/epoll sys/eventfd sys/fanotify sys/fsuid sys/inotify sys/io sys/kd sys/klog
      sys/mount sys/mtio sys/pci sys/perm sys/personality sys/pidfd sys/platform/x86 sys/prctl sys/procfs sys/ptrace sys/quota sys/raw sys/reboot
      sys/reg sys/rseq sys/signalfd sys/socketvar sys/soundcard sys/swap sys/syscall sys/sysinfo sys/timerfd sys/timex sys/ttydefaults sys/ucontext
      sys/user sys/vm86 sys/vt thread_db threads utmpx
    '';
    rt = "aio bits/mqueue2 mqueue";
    nss = "aliases grp gshadow nss pwd shadow";
    stdlib = ''
      alloca bits/monetary-ldbl bits/stdlib bits/stdlib-float bits/stdlib-ldbl errno fmtmsg inttypes monetary stdbit stdint stdlib sys/errno
      sys/random ucontext
    '';
    misc = ''
      ar bits/err-ldbl bits/error bits/error-ldbl bits/select-decl bits/select2 bits/stab.def bits/syslog bits/syslog-decl bits/syslog-ldbl
      bits/types/struct_iovec err error fstab libgen mntent regexp search sgtty stab sys/auxv sys/cdefs sys/dir sys/file sys/ioctl sys/mman sys/param
      sys/queue sys/select sys/single_threaded sys/syslog sys/sysmacros sys/uio sys/xattr syscall sysexits syslog ttyent
    '';
    argp = "argp bits/argp-ldbl";
    string = "argz bits/endian bits/string_fortified bits/strings_fortified byteswap endian envz memory string strings";
    inet = ''
      arpa/ftp arpa/inet arpa/telnet arpa/tftp bits/inet-fortified bits/inet-fortified-decl ifaddrs netinet/ether netinet/icmp6 netinet/igmp
      netinet/in netinet/ip6 protocols/routed protocols/rwhod protocols/talkd protocols/timed rpc/netdb
    '';
    resolv = "arpa/nameser arpa/nameser_compat bits/types/res_state netdb resolv sys/bitypes";
    "assert" = "assert";
    math = "bits/cmathcalls bits/mathcalls bits/mathcalls-helper-functions bits/mathcalls-macros bits/mathcalls-narrow complex fenv math tgmath";
    posix = ''
      bits/cpu-set bits/getopt_core bits/getopt_ext bits/getopt_posix bits/posix1_lim bits/posix2_lim bits/types bits/unistd bits/unistd-decl cpio
      fnmatch getopt glob re_comp regex sched spawn sys/times sys/types sys/unistd sys/utsname sys/wait tar unistd wait wordexp
    '';
    io = ''
      bits/fcntl2 bits/poll2 bits/statx-generic bits/types/struct_statx bits/types/struct_statx_timestamp fcntl fts ftw poll sys/fcntl sys/poll
      sys/sendfile sys/stat sys/statfs sys/statvfs sys/vfs utime
    '';
    locale = "bits/locale bits/types/__locale_t bits/types/locale_t langinfo locale";
    stdio-common = "bits/printf-ldbl printf stdio_ext";
    setjmp = "bits/setjmp2 bits/types/struct___jmp_buf_tag setjmp";
    socket = "bits/socket2 bits/types/struct_osockaddr sys/socket sys/un";
    libio = ''
      bits/stdio bits/stdio-ldbl bits/stdio2 bits/stdio2-decl bits/types/FILE bits/types/__FILE bits/types/__fpos64_t bits/types/__fpos_t
      bits/types/cookie_io_functions_t bits/types/struct_FILE stdio
    '';
    wcsmbs = "bits/types/__mbstate_t bits/types/mbstate_t bits/types/wint_t bits/wchar-ldbl bits/wchar2 bits/wchar2-decl uchar wchar";
    signal = "bits/types/__sigval_t bits/types/sig_atomic_t bits/types/sigset_t bits/types/sigval_t bits/types/struct_sigstack signal sys/signal";
    time = ''
      bits/types/clock_t bits/types/clockid_t bits/types/struct_itimerspec bits/types/struct_timeb bits/types/struct_timespec
      bits/types/struct_timeval bits/types/struct_tm bits/types/time_t bits/types/timer_t sys/time sys/timeb time
    '';
    resource = "bits/types/struct_rusage sys/resource sys/vlimit ulimit";
    wctype = "bits/wctype-wchar wctype";
    include = "bits/xopen_lim features gnu-versions gnu/libc-version limits stdc-predef values";
    ctype = "ctype";
    dirent = "dirent";
    dlfcn = "dlfcn";
    elf = "elf link";
    debug = "execinfo";
    iconv = "gconv iconv";
    login = "lastlog pty utmp";
    intl = "libintl";
    malloc = "malloc mcheck obstack";
    catgets = "nl_types";
    gmon = "sys/gmon sys/gmon_out sys/profil";
    sysvipc = "sys/ipc sys/msg sys/sem sys/shm";
    termios = "sys/termios sys/ttychars termios";
  };
}
