// as OUT IN: assembly, as GNU writes it for x86-64, to an object file. It knows what
// our cc and GCC write, no more. Every jump is a long one, so sizes are never in doubt.

enum { N_SYMBOL = N_MORE, N_REGISTER, N_INSTRUCTION, N_PLACE, N_NOTHING };

// A symbol. Section 0 is elsewhere, COMMON is for the linker to make room for
enum { COMMON = 1 };
enum { S_NAME, S_SECTION, S_VALUE, S_GLOBAL, S_SIZE, S_INDEX, S_NEXT, S_SECTION_OF, S_BYTES = 64 };
long symbols;
long symbols_last;

// A section. What goes into it is in pieces, between what goes into the others
enum { C_NAME, C_TYPE, C_FLAGS, C_SIZE, C_ALIGN, C_NUMBER, C_FIXES, C_FIXES_LAST, C_SYMBOL, C_LEFT, C_BYTES = 80 };
enum { SECTIONS = 2000, NOTHING = 8 };   // the type of a .bss
long sections[SECTIONS];
long section_count;
long here;                      // the one being filled

enum { BYTES = 200000000 };
char bytes[BYTES];
long bytes_top;
enum { PIECES = 1000000 };
long piece_section[PIECES];
long piece_start[PIECES];
long piece_count;

// Something to fill in once all is read
enum { X_NEXT, X_OFFSET, X_AT, X_KIND, X_SYMBOL, X_ADD, X_LESS, X_DONE, X_BYTES = 64 };
enum { ABS64 = 1, PC32 = 2, ABS32 = 10, ABS32S = 11, DIFFERENCE = 100 };

char *line;
long line_number;
char *file;
char class[256];                // 1 in a name, 2 a digit, also in a name

long show_number(long n) {
  char *d = "0123456789";
  if (n > 9) show_number(n / 10);
  return sys(WRITE, 2, d + n % 10, 1);
}

long wrong(char *what) {
  long n = 0;
  complain(file); complain(":"); show_number(line_number); complain(": ");
  complain(what); complain(": ");
  while (line[n] && line[n] != '\n') n = n + 1;
  sys(WRITE, 2, line, n);
  return fail("");
}

// ---- what is written

long byte(long v) {
  long *c = here;
  if (c[C_TYPE] == NOTHING) {   // only its size counts
    if (v) wrong("nothing can be kept here");
    c[C_SIZE] = c[C_SIZE] + 1;
    return 0;
  }
  if (bytes_top == BYTES) wrong("too much");
  bytes[bytes_top] = v;
  bytes_top = bytes_top + 1;
  c[C_SIZE] = c[C_SIZE] + 1;
  return 0;
}

long little(long v, long n) {
  while (n) { byte(v & 255); v = v >> 8; n = n - 1; }
  return 0;
}

long same_name(long *a, char *s) { return a[N_LENGTH] == length(s) && same(a[N_TEXT], s, a[N_LENGTH]); }

long new_symbol(long name) {
  long *s = alloc(S_BYTES);
  long *l = symbols_last;
  s[S_NAME] = name;
  if (l) l[S_NEXT] = s; else symbols = s;
  symbols_last = s;
  return s;
}

long section(long *name, long type, long flags) {
  long i = 0;
  long *c;
  while (i < section_count) {
    c = sections[i];
    if (c[C_NAME] == name) break;
    i = i + 1;
  }
  if (i == section_count) {
    c = alloc(C_BYTES);
    c[C_NAME] = name;
    c[C_TYPE] = type;
    c[C_FLAGS] = flags;
    c[C_ALIGN] = 1;
    c[C_SYMBOL] = alloc(S_BYTES);
    name = c[C_SYMBOL];
    name[S_SECTION] = c;
    if (i == SECTIONS) wrong("too many sections");
    sections[i] = c;
    section_count = i + 1;
  }
  here = c;
  if (piece_count == PIECES) wrong("too many changes of section");
  piece_section[piece_count] = c;
  piece_start[piece_count] = bytes_top;
  piece_count = piece_count + 1;
  return 0;
}

long fix(long kind, long symbol, long less, long add) { // before its bytes are written
  long *x = alloc(X_BYTES);
  long *c = here;
  long *l = c[C_FIXES_LAST];
  x[X_OFFSET] = c[C_SIZE];
  x[X_AT] = bytes_top;
  x[X_KIND] = kind;
  x[X_SYMBOL] = symbol;
  x[X_LESS] = less;
  x[X_ADD] = add;
  if (l) l[X_NEXT] = x; else c[C_FIXES] = x;
  c[C_FIXES_LAST] = x;
  return 0;
}

// ---- reading a line

long blanks() { while (line[0] == ' ' || line[0] == 9) line = line + 1; return line[0]; }

long at_end() { long c = blanks(); return c == '\n' || c == 0 || c == '#' || c == ';'; }

long name() {
  char *s = line;
  while (class[line[0]]) line = line + 1;
  if (line == s) wrong("a name was expected");
  return intern(s, line - s);
}

long symbol(long *id) {
  long *s = id[N_SYMBOL];
  if (s) return s;
  s = new_symbol(id);
  id[N_SYMBOL] = s;
  return s;
}

long read_number() {
  long base = 10;
  long v = 0;
  long c;
  if (line[0] == '0') {
    base = 8;
    if ((line[1] | 32) == 'x') { base = 16; line = line + 2; }
  }
  while (1) {
    c = line[0];
    if (class[c] == 2) c = c - '0';
    else {
      c = (c | 32) - 'a' + 10;
      if (base != 16 || c < 10 || c > 15) return v;
    }
    v = v * base + c;
    line = line + 1;
  }
}

long e_symbol;                  // an expression: a symbol, less another, and a number
long e_less;
long e_add;

long here_symbol() {            // the place we are at
  long *s = alloc(S_BYTES);
  long *c = here;
  s[S_SECTION] = here;
  s[S_VALUE] = c[C_SIZE];
  return s;
}

long expression() {
  long minus = 0;
  long c;
  long s;
  e_symbol = 0;
  e_less = 0;
  e_add = 0;
  while (1) {
    c = blanks();
    if (c == '-') { minus = !minus; line = line + 1; continue; }
    if (c == '+') { line = line + 1; continue; }
    if (class[c] == 2) {
      s = read_number();
      if (minus) e_add = e_add - s; else e_add = e_add + s;
    } else {
      if (c == '.' && !class[line[1]]) { line = line + 1; s = here_symbol(); }
      else s = symbol(name());
      if (minus) e_less = s; else { if (e_symbol) wrong("two symbols"); e_symbol = s; }
    }
    minus = 0;
    c = blanks();
    if (c != '+' && c != '-') return 0;
  }
}

long absolute() {
  expression();
  if (e_symbol || e_less) wrong("a number was expected");
  return e_add;
}

long comma() { if (blanks() != ',') return 0; line = line + 1; return 1; }

// ---- instructions
//
// The table: a name, a kind, then bytes in hex or a number, as the kind needs.

enum {
  FIXED = 1,    // nothing but its bytes
  ALU,          // add and its like; the number tells which
  ONE,          // not, neg, mul...: F6
  STEP,         // inc, dec: FE
  SHIFT,
  WIDEN,        // bytes, size it reads, size it makes
  LOAD,         // a register from a register or memory
  SETS,         // a byte
  JUMP,
  SSE,          // prefix, what loads, what stores if there is such a thing
  SSE_WHOLE,    // xmm from a whole number
  WHOLE_SSE,    // and back
  SSE_IMMEDIATE,        // with one more byte
  SSE_SHIFT,    // by a number: prefix, byte, which
  COMPARES,     // prefix, which
  MOV, TEST, LEA, IMUL, PUSH, POP, CALL, XCHG, BIT, DOUBLE, SWAP, STORE, PREFIX, MOVD,
  X87_MEMORY,   // byte, which
  X87,          // on st and another
  X87_TWO,      // the same, but what st gets, and what the other one gets
  X87_STATUS
};
enum { I_KIND, I_A, I_B, I_C, I_BYTES = 32 };

long table_add(char *s) {
  long *i;
  long *id;
  long n;
  long f;
  long kind = 0;
  long c;
  long v;
  while (s[0]) {
    while (s[0] == ' ' || s[0] == '\n') s = s + 1;
    if (s[0] == '=') {          // the kind of those that follow
      s = s + 1;
      kind = 0;
      while (s[0] >= '0') { kind = kind * 10 + s[0] - '0'; s = s + 1; }
      continue;
    }
    if (!s[0]) break;
    n = 0;
    while (s[n] > ' ') n = n + 1;
    id = intern(s, n);
    s = s + n;
    i = alloc(I_BYTES);
    id[N_INSTRUCTION] = i;
    i[I_KIND] = kind;
    f = I_A;
    while (s[0] == ' ' && s[1] != '=' && s[1] < 'a') {   // names are small letters, bytes are not
      s = s + 1;
      v = 0;
      while (s[0] > ' ') {
        c = s[0] - '0';
        if (c > 9) c = c - 7;
        v = v * 16 + c;
        s = s + 1;
      }
      i[f] = v;
      f = f + 1;
    }
  }
  return 0;
}

long conditions(char *before, char *s, long kind, long from) {  // 16 of them
  char *d;
  long i = 0;
  long n;
  long *id;
  long *t;
  while (s[0]) {
    d = alloc(20);
    n = copy(d, before, length(before));
    while (s[0] > ' ') { d[n] = s[0]; n = n + 1; s = s + 1; }
    id = intern(d, n);
    t = alloc(I_BYTES);
    t[I_KIND] = kind;
    t[I_A] = from + i;
    id[N_INSTRUCTION] = t;
    i = i + 1;
    if (s[0]) s = s + 1;
  }
  return 0;
}

long registers(char *s, long size) {    // the 16 of a size
  long i = 0;
  long n;
  long *id;
  while (s[0]) {
    n = 0;
    while (s[n] > ' ') n = n + 1;
    id = intern(s, n);
    id[N_REGISTER] = size * 32 + i + 1;
    i = i + 1;
    s = s + n;
    while (s[0] == ' ') s = s + 1;
  }
  return 0;
}

enum { XMM = 16, HIGH = 32, ST = 64 };  // sizes that are none: ah and the like are HIGH

long tables_start() {
  char *c = "o no b ae e ne be a s ns p np l ge le g";
  char *e = "@ @ nae nb";
  char *d = "@ @ c nc z nz na nbe @ @ pe po nge nl ng nle";
  registers("al cl dl bl spl bpl sil dil r8b r9b r10b r11b r12b r13b r14b r15b", 1);
  registers("ax cx dx bx sp bp si di r8w r9w r10w r11w r12w r13w r14w r15w", 2);
  registers("eax ecx edx ebx esp ebp esi edi r8d r9d r10d r11d r12d r13d r14d r15d", 4);
  registers("rax rcx rdx rbx rsp rbp rsi rdi r8 r9 r10 r11 r12 r13 r14 r15", 8);
  registers("xmm0 xmm1 xmm2 xmm3 xmm4 xmm5 xmm6 xmm7 xmm8 xmm9 xmm10 xmm11 xmm12 xmm13 xmm14 xmm15", XMM);
  registers("@ @ @ @ ah ch dh bh", HIGH);
  registers("st", ST);
  conditions("j", c, JUMP, 0x80); conditions("j", d, JUMP, 0x80); conditions("j", e, JUMP, 0x80);
  conditions("set", c, SETS, 0x90); conditions("set", d, SETS, 0x90); conditions("set", e, SETS, 0x90);
  conditions("cmov", c, LOAD, 0x0F40); conditions("cmov", d, LOAD, 0x0F40); conditions("cmov", e, LOAD, 0x0F40);
  table_add("=1 ret C3 leave C9 nop 90 hlt F4 ud2 0F0B syscall 0F05 cpuid 0FA2 cld FC std FD sahf 9E pause F390");
  table_add("=1 cltq 4898 cqto 4899 cltd 99 cwtl 98 cwtd 6699 cbtw 6698 mfence 0FAEF0 lfence 0FAEE8 sfence 0FAEF8");
  table_add("=1 stosb AA stosw 66AB stosl AB stosq 48AB movsb A4 movsw 66A5 movsl A5 movsq 48A5 scasb AE cmpsb A6 lodsb AC");
  table_add("=2 add 0 or 1 adc 2 sbb 3 and 4 sub 5 xor 6 cmp 7");
  table_add("=3 not 2 neg 3 mul 4 div 6 idiv 7 =4 inc 0 dec 1");
  table_add("=5 rol 0 ror 1 rcl 2 rcr 3 shl 4 sal 4 shr 5 sar 7");
  table_add("=6 movzbw 0FB6 1 2 movzbl 0FB6 1 4 movzbq 0FB6 1 8 movzwl 0FB7 2 4 movzwq 0FB7 2 8");
  table_add("=6 movsbw 0FBE 1 2 movsbl 0FBE 1 4 movsbq 0FBE 1 8 movswl 0FBF 2 4 movswq 0FBF 2 8 movslq 63 4 8");
  table_add("=7 bsf 0FBC bsr 0FBD");
  table_add("=10 movss F3 10 11 movsd F2 10 11 movaps 0 28 29 movapd 66 28 29 movdqa 66 6F 7F movdqu F3 6F 7F");
  table_add("=10 movups 0 10 11 movupd 66 10 11 movlps 0 12 13 movlpd 66 12 13 movhps 0 16 17 movhpd 66 16 17 movhlps 0 12 movlhps 0 16");
  table_add("=10 addss F3 58 addsd F2 58 addps 0 58 addpd 66 58 mulss F3 59 mulsd F2 59 mulps 0 59 mulpd 66 59");
  table_add("=10 subss F3 5C subsd F2 5C subps 0 5C subpd 66 5C divss F3 5E divsd F2 5E divps 0 5E divpd 66 5E");
  table_add("=10 minss F3 5D minsd F2 5D maxss F3 5F maxsd F2 5F sqrtss F3 51 sqrtsd F2 51");
  table_add("=10 andps 0 54 andpd 66 54 andnps 0 55 andnpd 66 55 orps 0 56 orpd 66 56 xorps 0 57 xorpd 66 57");
  table_add("=10 ucomiss 0 2E ucomisd 66 2E comiss 0 2F comisd 66 2F unpcklps 0 14 unpcklpd 66 14 unpckhps 0 15 unpckhpd 66 15");
  table_add("=10 cvtss2sd F3 5A cvtsd2ss F2 5A cvtps2pd 0 5A cvtpd2ps 66 5A cvtdq2pd F3 E6 cvtdq2ps 0 5B cvttps2dq F3 5B cvttpd2dq 66 E6");
  table_add("=10 pxor 66 EF por 66 EB pand 66 DB pandn 66 DF paddb 66 FC paddw 66 FD paddd 66 FE paddq 66 D4 psubb 66 F8 psubw 66 F9 psubd 66 FA psubq 66 FB");
  table_add("=10 punpcklbw 66 60 punpcklwd 66 61 punpckldq 66 62 punpcklqdq 66 6C punpckhbw 66 68 punpckhwd 66 69 punpckhdq 66 6A punpckhqdq 66 6D");
  table_add("=10 pcmpeqb 66 74 pcmpeqw 66 75 pcmpeqd 66 76 pcmpgtb 66 64 pcmpgtw 66 65 pcmpgtd 66 66 pmuludq 66 F4 pmullw 66 D5 packuswb 66 67 packssdw 66 6B");
  table_add("=11 cvtsi2ss F3 2A cvtsi2sd F2 2A =12 cvttss2si F3 2C cvttsd2si F2 2C cvtss2si F3 2D cvtsd2si F2 2D movmskpd 66 50 movmskps 0 50 pmovmskb 66 D7");
  table_add("=13 shufps 0 C6 shufpd 66 C6 pshufd 66 70 pshuflw F2 70 pshufhw F3 70");
  table_add("=14 psrldq 66 73 3 pslldq 66 73 7 psrlq 66 73 2 psllq 66 73 6 psrld 66 72 2 psrad 66 72 4 pslld 66 72 6 psrlw 66 71 2 psraw 66 71 4 psllw 66 71 6");
  table_add("=15 cmpeqss F3 0 cmpltss F3 1 cmpless F3 2 cmpunordss F3 3 cmpneqss F3 4 cmpnltss F3 5 cmpnless F3 6 cmpordss F3 7");
  table_add("=15 cmpeqsd F2 0 cmpltsd F2 1 cmplesd F2 2 cmpunordsd F2 3 cmpneqsd F2 4 cmpnltsd F2 5 cmpnlesd F2 6 cmpordsd F2 7");
  table_add("=16 mov movabs =17 test =18 lea 8D =19 imul =20 push =21 pop =22 call E8 2 jmp E9 4 =23 xchg");
  table_add("=24 bt 4 bts 5 btr 6 btc 7 =25 shld 0FA4 shrd 0FAC =26 bswap =27 cmpxchg 0FB0 xadd 0FC0");
  table_add("=28 rep F3 repe F3 repz F3 repne F2 repnz F2 lock F0 =29 movd");
  table_add("=30 flds D9 0 fldl DD 0 fldt DB 5 fsts D9 2 fstl DD 2 fstps D9 3 fstpl DD 3 fstpt DB 7 fldcw D9 5 fnstcw D9 7 fldenv D9 4 fnstenv D9 6");
  table_add("=30 filds DF 0 fildl DB 0 fildll DF 5 fildq DF 5 fists DF 2 fistl DB 2 fistps DF 3 fistpl DB 3 fistpll DF 7 fistpq DF 7 fisttps DF 1 fisttpl DB 1 fisttpll DD 1");
  table_add("=30 fadds D8 0 fmuls D8 1 fcoms D8 2 fcomps D8 3 fsubs D8 4 fsubrs D8 5 fdivs D8 6 fdivrs D8 7");
  table_add("=30 faddl DC 0 fmull DC 1 fcoml DC 2 fcompl DC 3 fsubl DC 4 fsubrl DC 5 fdivl DC 6 fdivrl DC 7");
  table_add("=30 fiaddl DA 0 fimull DA 1 fisubl DA 4 fisubrl DA 5 fidivl DA 6 fidivrl DA 7 fiadds DE 0 fimuls DE 1 fisubs DE 4 fisubrs DE 5 fidivs DE 6 fidivrs DE 7");
  table_add("=31 fld D9C0 fxch D9C8 ffree DDC0 fst DDD0 fstp DDD8 fucom DDE0 fucomp DDE8 fucomi DBE8 fcomi DBF0 fucomip DFE8 fcomip DFF0");
  table_add("=31 faddp DEC0 fmulp DEC8 fsubp DEE0 fsubrp DEE8 fdivp DEF0 fdivrp DEF8");
  table_add("=31 fcmovb DAC0 fcmove DAC8 fcmovbe DAD0 fcmovu DAD8 fcmovnb DBC0 fcmovne DBC8 fcmovnbe DBD0 fcmovnu DBD8");
  table_add("=32 fadd D8C0 DCC0 fmul D8C8 DCC8 fsub D8E0 DCE0 fsubr D8E8 DCE8 fdiv D8F0 DCF0 fdivr D8F8 DCF8");
  table_add("=1 fchs D9E0 fabs D9E1 ftst D9E4 fxam D9E5 fld1 D9E8 fldl2t D9E9 fldl2e D9EA fldpi D9EB fldlg2 D9EC fldln2 D9ED fldz D9EE fsqrt D9FA");
  table_add("=1 f2xm1 D9F0 fyl2x D9F1 fpatan D9F3 fprem D9F8 frndint D9FC fscale D9FD fsin D9FE fcos D9FF fucompp DAE9 fnclex DBE2 fninit DBE3 fwait 9B");
  table_add("=33 fnstsw");
  return 0;
}

// Operands, in the order they are written: the last one is what changes
enum { IMMEDIATE = 1, REGISTER, MEMORY };
long o_kind[4];
long o_register[4];             // or the base of a place in memory; -1 none, -2 rip
long o_size[4];
long o_index[4];
long o_scale[4];
long o_symbol[4];
long o_less[4];
long o_add[4];
long o_star;
long count;

long register_name() {          // after its %
  long *id;
  if (line[0] != '%') wrong("a register was expected");
  line = line + 1;
  id = name();
  if (!id[N_REGISTER] && !same_name(id, "rip")) wrong("no such register");
  if (!id[N_REGISTER]) return -2;
  return id[N_REGISTER] - 1;
}

long operand() {
  long i = count;
  long r;
  long c = blanks();
  if (i == 4) wrong("too many operands");
  count = count + 1;
  o_symbol[i] = 0;
  o_add[i] = 0;
  o_size[i] = 0;
  if (c == '*') { o_star = 1; line = line + 1; c = blanks(); }
  if (c == '$') {
    line = line + 1;
    expression();
    o_kind[i] = IMMEDIATE;
    o_symbol[i] = e_symbol;
    o_less[i] = e_less;
    o_add[i] = e_add;
    return 0;
  }
  if (c == '%') {
    r = register_name();
    o_kind[i] = REGISTER;
    o_register[i] = r & 31;
    o_size[i] = r >> 5;
    if (o_size[i] == ST && line[0] == '(') {
      o_register[i] = line[1] - '0';
      line = line + 3;
    }
    return 0;
  }
  o_kind[i] = MEMORY;
  o_register[i] = -1;
  o_index[i] = -1;
  o_scale[i] = 0;
  if (c != '(') {
    expression();
    if (e_less) wrong("not in an address");
    o_symbol[i] = e_symbol;
    o_add[i] = e_add;
  }
  if (blanks() != '(') return 0;
  line = line + 1;
  if (blanks() != ',') {
    r = register_name();
    if (r != -2) r = r & 31;
    o_register[i] = r;
  }
  if (comma()) {
    blanks();
    o_index[i] = register_name() & 31;
    if (comma()) {
      r = absolute();
      while (r > 1) { r = r / 2; o_scale[i] = o_scale[i] + 1; }
    }
  }
  if (blanks() != ')') wrong("a ) was expected");
  line = line + 1;
  return 0;
}

// Prefixes, what the instruction is, and its operands. r is the register field, m the
// operand that may be memory, after how many bytes will follow both.
long encode(long prefix, long wide, long code, long r, long r_size, long m, long after) {
  long rex = 0;
  long mod = 0;
  long b = 0;
  long v;
  long n;
  if (m >= 0) b = o_register[m];
  if (prefix) byte(prefix);
  if (wide == 2) byte(0x66);
  if (wide == 8) rex = 0x48;
  if (r > 7) rex = rex | 0x44;
  if (b > 7) rex = rex | 0x41;
  if (o_kind[m] == MEMORY) if (o_index[m] > 7) rex = rex | 0x42;
  if (r_size == 1 && r > 3) rex = rex | 0x40;
  if (o_kind[m] == REGISTER && o_size[m] == 1 && b > 3) rex = rex | 0x40;
  if (rex) {
    if (r_size == HIGH || o_size[m] == HIGH) wrong("ah cannot go there");
    byte(rex);
  }
  if (code >> 16) byte(code >> 16);
  if (code >> 8 & 255) byte(code >> 8 & 255);
  byte(code & 255);
  r = (r & 7) << 3;
  if (o_kind[m] == REGISTER) return byte(0xC0 | r | b & 7);
  v = o_add[m];
  if (b == -2) {                // from the next instruction
    byte(r | 5);
    if (!o_symbol[m]) wrong("how far?");
    fix(PC32, o_symbol[m], 0, v - 4 - after);
    return little(0, 4);
  }
  if (b == -1) {                // no base: 32 bits
    byte(r | 4);
    n = 0x25;
    if (o_index[m] >= 0) n = o_scale[m] << 6 | (o_index[m] & 7) << 3 | 5;
    byte(n);
    if (o_symbol[m]) { fix(ABS32S, o_symbol[m], 0, v); v = 0; }
    return little(v, 4);
  }
  if (o_symbol[m]) mod = 2;
  else if (v == 0 && (b & 7) != 5) mod = 0;
  else if (v >= -128 && v < 128) mod = 1;
  else mod = 2;
  if (o_index[m] >= 0 || (b & 7) == 4) {
    byte(mod << 6 | r | 4);
    n = 4;
    if (o_index[m] >= 0) n = o_index[m] & 7;
    byte(o_scale[m] << 6 | n << 3 | b & 7);
  } else byte(mod << 6 | r | b & 7);
  if (mod == 1) return byte(v & 255);
  if (mod == 0) return 0;
  if (o_symbol[m]) { fix(ABS32S, o_symbol[m], 0, v); v = 0; }
  return little(v, 4);
}

long is_small(long i) { return !o_symbol[i] && o_add[i] >= -128 && o_add[i] < 128; }

long immediate(long i, long n) {
  if (o_symbol[i]) {
    if (n == 8) fix(ABS64, o_symbol[i], 0, o_add[i]);
    else if (n == 4) fix(ABS32S, o_symbol[i], 0, o_add[i]);
    else wrong("an address does not fit");
    return little(0, n);
  }
  return little(o_add[i], n);
}

long least(long a, long b) { if (a < b) return a; return b; }

long is_register(long i) { return o_kind[i] == REGISTER; }

long needs(long n) { if (count != n) wrong("not that many operands"); return 0; }

long move(long size) {
  long full;
  needs(2);
  if (o_size[0] == XMM || o_size[1] == XMM) {   // movq
    if (is_register(0) && o_size[0] != XMM) return encode(0x66, 8, 0x0F6E, o_register[1], 0, 0, 0);
    if (is_register(1) && o_size[1] != XMM) return encode(0x66, 8, 0x0F7E, o_register[0], 0, 1, 0);
    if (o_size[1] == XMM) return encode(0xF3, 0, 0x0F7E, o_register[1], 0, 0, 0);
    return encode(0x66, 0, 0x0FD6, o_register[0], 0, 1, 0);
  }
  full = size > 1;
  if (o_kind[0] == IMMEDIATE) {
    if (is_register(1) && size == 8 && (o_symbol[0] == 0 && (o_add[0] < -0x80000000L || o_add[0] > 0x7FFFFFFF))) {
      byte(0x48 | o_register[1] >> 3);
      byte(0xB8 | o_register[1] & 7);
      return immediate(0, 8);
    }
    encode(0, size, 0xC6 + full, 0, 0, 1, least(size, 4));
    return immediate(0, least(size, 4));
  }
  if (is_register(0)) return encode(0, size, 0x88 + full, o_register[0], o_size[0], 1, 0);
  return encode(0, size, 0x8A + full, o_register[1], o_size[1], 0, 0);
}

long instruction(long *i, long size) {
  long kind = i[I_KIND];
  long a = i[I_A];
  long b = i[I_B];
  long c = i[I_C];
  long full;
  if (kind == PREFIX) { byte(a); return 0; }
  if (kind == FIXED) {
    if (count) {
      if (a == 0xC3) { byte(0xC2); return little(o_add[0], 2); }
      wrong("no operands here");
    }
    if (a >> 16) byte(a >> 16);
    if (a >> 8) byte(a >> 8 & 255);
    return byte(a & 255);
  }
  if (!size) {                  // as large as its registers
    if (count) if (is_register(count - 1)) size = o_size[count - 1];
    if (!size && count > 1) if (is_register(count - 2)) size = o_size[count - 2];
    if (size == HIGH) size = 1;
  }
  full = size > 1;
  if (kind == MOV) return move(size);
  if (kind == ALU) {
    needs(2);
    if (o_kind[0] == IMMEDIATE) {
      if (size == 1) { encode(0, 0, 0x80, a, 0, 1, 1); return immediate(0, 1); }
      if (is_small(0)) { encode(0, size, 0x83, a, 0, 1, 1); return immediate(0, 1); }
      encode(0, size, 0x81, a, 0, 1, least(size, 4));
      return immediate(0, least(size, 4));
    }
    if (is_register(0)) return encode(0, size, a * 8 + full, o_register[0], o_size[0], 1, 0);
    return encode(0, size, a * 8 + 2 + full, o_register[1], o_size[1], 0, 0);
  }
  if (kind == TEST) {
    needs(2);
    if (o_kind[0] == IMMEDIATE) {
      encode(0, size, 0xF6 + full, 0, 0, 1, least(size, 4));
      return immediate(0, least(size, 4));
    }
    if (is_register(0)) return encode(0, size, 0x84 + full, o_register[0], o_size[0], 1, 0);
    return encode(0, size, 0x84 + full, o_register[1], o_size[1], 0, 0);
  }
  if (kind == ONE) { needs(1); return encode(0, size, 0xF6 + full, a, 0, 0, 0); }
  if (kind == STEP) { needs(1); return encode(0, size, 0xFE + full, a, 0, 0, 0); }
  if (kind == SHIFT) {
    if (count == 1) return encode(0, size, 0xD0 + full, a, 0, 0, 0);
    if (o_kind[0] == IMMEDIATE) {
      if (o_add[0] == 1) return encode(0, size, 0xD0 + full, a, 0, 1, 0);
      encode(0, size, 0xC0 + full, a, 0, 1, 1);
      return immediate(0, 1);
    }
    return encode(0, size, 0xD2 + full, a, 0, 1, 0);
  }
  if (kind == WIDEN) {
    needs(2);
    if (is_register(0)) if (o_size[0] != b && !(b == 1 && o_size[0] == HIGH)) wrong("not that register");
    return encode(0, c, a, o_register[1], 0, 0, 0);
  }
  if (kind == LOAD || kind == LEA) { needs(2); return encode(0, size, a, o_register[1], 0, 0, 0); }
  if (kind == SETS) { needs(1); return encode(0, 0, 0x0F00 + a, 0, 0, 0, 0); }
  if (kind == IMUL) {
    if (count == 1) return encode(0, size, 0xF6 + full, 5, 0, 0, 0);
    if (o_kind[0] == IMMEDIATE) {
      a = 1;
      if (count == 2) a = 1;
      if (is_small(0)) { encode(0, size, 0x6B, o_register[count - 1], 0, a, 1); return immediate(0, 1); }
      encode(0, size, 0x69, o_register[count - 1], 0, a, least(size, 4));
      return immediate(0, least(size, 4));
    }
    return encode(0, size, 0x0FAF, o_register[1], 0, 0, 0);
  }
  if (kind == PUSH || kind == POP) {
    needs(1);
    if (o_kind[0] == IMMEDIATE) {
      if (is_small(0)) { byte(0x6A); return immediate(0, 1); }
      byte(0x68);
      return immediate(0, 4);
    }
    if (is_register(0)) {
      if (o_register[0] > 7) byte(0x41);
      if (kind == PUSH) return byte(0x50 | o_register[0] & 7);
      return byte(0x58 | o_register[0] & 7);
    }
    if (kind == PUSH) return encode(0, 0, 0xFF, 6, 0, 0, 0);
    return encode(0, 0, 0x8F, 0, 0, 0, 0);
  }
  if (kind == CALL) {
    needs(1);
    if (o_star) return encode(0, 0, 0xFF, b, 0, 0, 0);
    byte(a);
    if (!o_symbol[0]) wrong("where to?");
    fix(PC32, o_symbol[0], 0, o_add[0] - 4);
    return little(0, 4);
  }
  if (kind == JUMP) {
    byte(0x0F);
    byte(a);
    if (!o_symbol[0]) wrong("where to?");
    fix(PC32, o_symbol[0], 0, o_add[0] - 4);
    return little(0, 4);
  }
  if (kind == XCHG) {
    if (is_register(0)) return encode(0, size, 0x86 + full, o_register[0], o_size[0], 1, 0);
    return encode(0, size, 0x86 + full, o_register[1], o_size[1], 0, 0);
  }
  if (kind == STORE) return encode(0, size, a + full, o_register[0], o_size[0], 1, 0);
  if (kind == BIT) {
    if (o_kind[0] == IMMEDIATE) { encode(0, size, 0x0FBA, a, 0, 1, 1); return immediate(0, 1); }
    return encode(0, size, 0x0F83 + a * 8, o_register[0], 0, 1, 0);
  }
  if (kind == DOUBLE) {
    if (count == 2) return encode(0, size, a + 1, o_register[0], 0, 1, 0);       // by cl, unsaid
    needs(3);
    if (o_kind[0] == IMMEDIATE) { encode(0, size, a, o_register[1], 0, 2, 1); return immediate(0, 1); }
    return encode(0, size, a + 1, o_register[1], 0, 2, 0);
  }
  if (kind == SWAP) {
    a = 0x40 | o_register[0] >> 3;
    if (size == 8) a = a | 8;
    if (a != 0x40) byte(a);
    byte(0x0F);
    return byte(0xC8 | o_register[0] & 7);
  }
  if (kind == MOVD) {
    if (o_size[1] == XMM) return encode(0x66, o_size[0], 0x0F6E, o_register[1], 0, 0, 0);
    return encode(0x66, o_size[1], 0x0F7E, o_register[0], 0, 1, 0);
  }
  if (kind == X87_MEMORY) { needs(1); return encode(0, 0, a, b, 0, 0, 0); }
  if (kind == X87 || kind == X87_TWO) {
    c = 1;                      // st(1), if nothing is said
    if (count) c = o_register[0];
    if (count == 2) {
      if (c == 0 && o_register[1]) { c = o_register[1]; if (kind == X87_TWO) a = b; }
    }
    byte(a >> 8);
    return byte((a & 255) + c);
  }
  if (kind == X87_STATUS) {
    if (count) if (o_kind[0] == MEMORY) return encode(0, 0, 0xDD, 7, 0, 0, 0);
    byte(0xDF);
    return byte(0xE0);
  }
  // SSE from here on
  if (kind == SSE) {
    needs(2);
    if (o_size[1] == XMM) return encode(a, 0, 0x0F00 + b, o_register[1], 0, 0, 0);
    if (!c) wrong("it does not store");
    return encode(a, 0, 0x0F00 + c, o_register[0], 0, 1, 0);
  }
  if (kind == SSE_WHOLE) {
    if (is_register(0)) size = o_size[0];
    if (size == XMM) size = 4;
    return encode(a, size, 0x0F00 + b, o_register[1], 0, 0, 0);
  }
  if (kind == WHOLE_SSE) return encode(a, o_size[1], 0x0F00 + b, o_register[1], 0, 0, 0);
  if (kind == SSE_IMMEDIATE) { needs(3); encode(a, 0, 0x0F00 + b, o_register[2], 0, 1, 1); return immediate(0, 1); }
  if (kind == SSE_SHIFT) { encode(a, 0, 0x0F00 + b, c, 0, 1, 1); return immediate(0, 1); }
  if (kind == COMPARES) { needs(2); encode(a, 0, 0x0FC2, o_register[1], 0, 0, 1); return byte(b); }
  return wrong("no such kind");
}

long read_instruction(long *id) {
  long *i = id[N_INSTRUCTION];
  char *s = id[N_TEXT];
  long n = id[N_LENGTH];
  long size = 0;
  if (!i) {                     // its last letter is a size
    n = n - 1;
    if (s[n] == 'b') size = 1;
    if (s[n] == 'w') size = 2;
    if (s[n] == 'l') size = 4;
    if (s[n] == 'q') size = 8;
    id = intern(s, n);
    i = id[N_INSTRUCTION];
    if (!i || !size) { line = id[N_TEXT]; } if (!i || !size) wrong("no such instruction");
    if (i[I_KIND] == PUSH || i[I_KIND] == POP || i[I_KIND] == CALL) size = 0;
  }
  count = 0;
  o_star = 0;
  if (i[I_KIND] == PREFIX) return instruction(i, 0);
  if (!at_end()) while (1) {
    operand();
    if (!comma()) break;
  }
  return instruction(i, size);
}

// ---- directives

long read_string() {            // in quotes, onto the section
  long c;
  long v;
  long n;
  if (blanks() != '"') wrong("a string was expected");
  line = line + 1;
  while (line[0] != '"') {
    c = line[0];
    if (c == '\n' || c == 0) wrong("a string is not closed");
    line = line + 1;
    if (c == '\\') {
      c = line[0];
      line = line + 1;
      if (c >= '0' && c <= '7') {
        v = c - '0';
        n = 1;
        while (n < 3 && line[0] >= '0' && line[0] <= '7') { v = v * 8 + line[0] - '0'; line = line + 1; n = n + 1; }
        c = v;
      }
      else if (c == 'n') c = 10;
      else if (c == 't') c = 9;
      else if (c == 'r') c = 13;
      else if (c == 'b') c = 8;
      else if (c == 'f') c = 12;
    }
    byte(c);
  }
  line = line + 1;
  return 0;
}

long read_base64() {            // the same, 6 bits to a letter
  long v = 0;
  long n = 0;
  long c;
  if (blanks() != '"') wrong("a string was expected");
  line = line + 1;
  while (line[0] != '"') {
    c = line[0];
    line = line + 1;
    if (c == '=') continue;
    if (c >= 'a' && c <= 'z') c = c - 'a' + 26;
    else if (c >= 'A' && c <= 'Z') c = c - 'A';
    else if (c >= '0' && c <= '9') c = c - '0' + 52;
    else if (c == '+') c = 62;
    else if (c == '/') c = 63;
    else wrong("not base64");
    v = (v << 6 | c) & 0xFFFF;
    if (n) byte(v >> 6 - n & 255);
    n = n + 2 & 7;
  }
  line = line + 1;
  return 0;
}

long values(long n) {
  while (1) {
    expression();
    if (e_symbol) {
      if (e_less) fix(DIFFERENCE + n, e_symbol, e_less, e_add);
      else if (n == 8) fix(ABS64, e_symbol, 0, e_add);
      else if (n == 4) fix(ABS32, e_symbol, 0, e_add);
      else wrong("an address does not fit");
      little(0, n);
    } else little(e_add, n);
    if (!comma()) return 0;
  }
}

long align(long n) {
  long *c = here;
  long filler = 0;
  if (c[C_FLAGS] & 4) filler = 0x90;
  if (n > c[C_ALIGN]) c[C_ALIGN] = n;
  while (c[C_SIZE] % n) byte(filler);
  return 0;
}

long zeros(long n) {
  long *c = here;
  if (c[C_TYPE] == NOTHING) { c[C_SIZE] = c[C_SIZE] + n; return 0; }
  while (n > 0) { byte(0); n = n - 1; }
  return 0;
}

long place(long *s) {           // a label: this is where it is
  long *c = here;
  if (s[S_SECTION]) wrong("it is somewhere already");
  s[S_SECTION] = here;
  s[S_VALUE] = c[C_SIZE];
  return 0;
}

long skip_line() {
  long quoted = 0;
  while (line[0] && line[0] != '\n' && (line[0] != ';' || quoted)) {
    if (line[0] == '"') quoted = !quoted;
    if (line[0] == '\\' && quoted) line = line + 1;
    line = line + 1;
  }
  return 0;
}

long d_text; long d_data; long d_bss; long d_section; long d_globl; long d_global; long d_local; long d_comm;
long d_byte; long d_value; long d_long; long d_quad; long d_zero; long d_ascii; long d_string; long d_asciz;
long d_base64; long d_balign; long d_align; long d_p2align; long d_set; long d_weak; long d_short; long d_word; long d_int; long d_skip;

long nothing_we_need(char *name) { long *id = named(name); id[N_NOTHING] = 1; return 0; }

long directives_start() {
  nothing_we_need(".file"); nothing_we_need(".ident"); nothing_we_need(".type"); nothing_we_need(".size"); nothing_we_need(".hidden");
  d_text = named(".text"); d_data = named(".data"); d_bss = named(".bss"); d_section = named(".section");
  d_globl = named(".globl"); d_global = named(".global"); d_local = named(".local"); d_comm = named(".comm");
  d_byte = named(".byte"); d_value = named(".value"); d_long = named(".long"); d_quad = named(".quad");
  d_zero = named(".zero"); d_ascii = named(".ascii"); d_string = named(".string"); d_asciz = named(".asciz");
  d_base64 = named(".base64"); d_balign = named(".balign"); d_align = named(".align"); d_p2align = named(".p2align"); d_set = named(".set");
  d_weak = named(".weak"); d_short = named(".short"); d_word = named(".word"); d_int = named(".int"); d_skip = named(".skip");
  return 0;
}

long read_section() {
  char *s = line;
  long *id;
  long flags = 2;
  long type = 1;
  while (line[0] > ' ' && line[0] != ',') line = line + 1;
  id = intern(s, line - s);
  s = id[N_TEXT];
  if (same(s, ".text", 5)) flags = 6;
  if (same(s, ".data", 5)) flags = 3;
  if (same(s, ".bss", 4)) { flags = 3; type = NOTHING; }
  if (same(s, ".note", 5) || same(s, ".comment", 8) || same(s, ".debug", 6)) flags = 0;
  if (comma()) {
    if (blanks() == '"') {
      flags = 0;
      line = line + 1;
      while (line[0] != '"') {
        if (line[0] == 'a') flags = flags | 2;
        if (line[0] == 'w') flags = flags | 1;
        if (line[0] == 'x') flags = flags | 4;
        line = line + 1;
      }
      line = line + 1;
      if (comma()) { blanks(); if (same(line, "@nobits", 7)) type = NOTHING; }
    }
  }
  skip_line();
  return section(id, type, flags);
}

long directive(long *id) {
  long *s;
  long n;
  long *c;
  if (id == d_byte) return values(1);
  if (id == d_long || id == d_int) return values(4);
  if (id == d_quad) return values(8);
  if (id == d_value || id == d_short || id == d_word) return values(2);
  if (id == d_text) return section(id, 1, 6);
  if (id == d_data) return section(id, 1, 3);
  if (id == d_bss) return section(id, NOTHING, 3);
  if (id == d_section) { blanks(); return read_section(); }
  if (id == d_zero || id == d_skip) {
    return zeros(absolute());
  }
  if (id == d_ascii || id == d_string || id == d_asciz) {
    while (1) {
      read_string();
      if (id != d_ascii) byte(0);
      if (!comma()) return 0;
    }
  }
  if (id == d_base64) {
    while (1) { read_base64(); if (!comma()) return 0; }
  }
  if (id == d_balign || id == d_align) { n = absolute(); skip_line(); return align(n); }
  if (id == d_p2align) { n = 1 << absolute(); skip_line(); return align(n); }
  if (id == d_globl || id == d_global || id == d_weak) {
    blanks();
    s = symbol(name());
    s[S_GLOBAL] = 1;
    if (id == d_weak) s[S_GLOBAL] = 2;
    return 0;
  }
  if (id == d_comm) {
    blanks();
    s = symbol(name());
    comma();
    s[S_SIZE] = absolute();
    n = 8;
    if (comma()) n = absolute();
    if (s[S_GLOBAL] == -1) {    // it was .local: room is made here
      c = here;
      section(d_bss, NOTHING, 3);
      align(n);
      place(s);
      zeros(s[S_SIZE]);
      s[S_GLOBAL] = 0;
      return section(c[C_NAME], 0, 0);
    }
    s[S_GLOBAL] = 1;
    s[S_SECTION] = COMMON;
    s[S_VALUE] = n;
    return 0;
  }
  if (id == d_local) { blanks(); s = symbol(name()); s[S_GLOBAL] = -1; return 0; }
  if (id == d_set) {
    blanks();
    s = symbol(name());
    comma();
    expression();
    if (!e_symbol) wrong("only to another symbol");
    s[S_SECTION_OF] = e_symbol;
    s[S_VALUE] = e_add;
    return 0;
  }
  if (!id[N_NOTHING] && !same(id[N_TEXT], ".cfi_", 5)) wrong("no such directive");
  return skip_line();
}

long read_all() {
  long *id;
  char *s;
  while (line[0]) {
    if (at_end()) {
      if (line[0] == ';') { line = line + 1; continue; }
      skip_line();
      if (line[0] == '#') while (line[0] && line[0] != '\n') line = line + 1;
      if (line[0] == '\n') { line = line + 1; line_number = line_number + 1; }
      continue;
    }
    id = name();
    if (line[0] == ':') { line = line + 1; place(symbol(id)); continue; }
    s = id[N_TEXT];
    if (s[0] == '.') directive(id); else read_instruction(id);
  }
  return 0;
}

// ---- what can be filled in now is; the rest is left to the linker

long real(long *s) {            // what a .set stands for
  long *t;
  while (s[S_SECTION_OF]) {
    t = real(s[S_SECTION_OF]);
    s[S_SECTION] = t[S_SECTION];
    s[S_VALUE] = s[S_VALUE] + t[S_VALUE];
    s[S_SECTION_OF] = 0;
  }
  return s;
}

long left;                      // how many are left, of the section at hand

long settle(long *c) {
  long *x = c[C_FIXES];
  long *s;
  long *l;
  long v;
  long n;
  long at;
  left = 0;
  while (x) {
    s = real(x[X_SYMBOL]);
    n = 0;
    if (x[X_KIND] >= DIFFERENCE) {
      l = real(x[X_LESS]);
      if (!s[S_SECTION] || s[S_SECTION] != l[S_SECTION]) wrong("these two are not in the same section");
      v = s[S_VALUE] - l[S_VALUE] + x[X_ADD];
      n = x[X_KIND] - DIFFERENCE;
    }
    else if (x[X_KIND] == PC32 && s[S_SECTION] == c && s[S_GLOBAL] != 2) {
      v = s[S_VALUE] + x[X_ADD] - x[X_OFFSET];
      n = 4;
    }
    else left = left + 1;
    if (n) x[X_DONE] = 1;
    at = x[X_AT];
    while (n) { bytes[at] = v & 255; v = v >> 8; at = at + 1; n = n - 1; }
    x = x[X_NEXT];
  }
  return left;
}

long written;
long out(long v, long n) {
  written = written + n;
  while (n) { put(v & 255); v = v >> 8; n = n - 1; }
  return 0;
}

long pad(long n) { while (written % n) out(0, 1); return 0; }

long out_section(long name, long type, long flags, long at, long size, long link, long info, long align, long each) {
  out(name, 4); out(type, 4); out(flags, 8); out(0, 8); out(at, 8); out(size, 8);
  out(link, 4); out(info, 4); out(align, 8); return out(each, 8);
}

long out_symbol(long name, long info, long section, long value, long size) {
  out(name, 4); out(info, 1); out(0, 1); out(section, 2); out(value, 8); return out(size, 8);
}

long out_name(long *id) {
  char *s = id[N_TEXT];
  long i = 0;
  while (i <= id[N_LENGTH]) { out(s[i], 1); i = i + 1; }
  return 0;
}

long is_hidden(long *s) {       // a label only this file needs
  long *id = s[S_NAME];
  char *t = id[N_TEXT];
  return t[0] == '.' && t[1] == 'L' && s[S_SECTION];
}

long section_number(long *s) {
  long *c = s[S_SECTION];
  if (c == COMMON) return 0xFFF2;
  if (c) return c[C_NUMBER];
  return 0;
}

long out_bytes(long *c) {        // all its pieces
  long p = 0;
  long at;
  long n;
  while (p < piece_count) {
    if (piece_section[p] == c) {
      n = bytes_top;
      if (p + 1 < piece_count) n = piece_start[p + 1];
      at = piece_start[p];
      written = written + n - at;
      while (at < n) { put(bytes[at]); at = at + 1; }
    }
    p = p + 1;
  }
  return 0;
}

long out_fixes(long *c) {
  long *x = c[C_FIXES];
  long *s;
  long *t;
  long add;
  while (x) {
    if (!x[X_DONE]) {
      s = x[X_SYMBOL];
      add = x[X_ADD];
      if (!s[S_GLOBAL]) {       // ours alone: by its section
        t = s[S_SECTION];
        add = add + s[S_VALUE];
        s = t[C_SYMBOL];
      }
      out(x[X_OFFSET], 8);
      out(x[X_KIND], 4);
      out(s[S_INDEX], 4);
      out(add, 8);
    }
    x = x[X_NEXT];
  }
  return 0;
}

// The symbols of the file: those it keeps to itself, or the others
long out_symbols(long global) {
  long *s = symbols;
  long *id;
  while (s) {
    if (s[S_INDEX] && (s[S_GLOBAL] > 0) == global) {
      id = s[S_NAME];
      out_symbol(id[N_PLACE], s[S_GLOBAL] << 4, section_number(s), s[S_VALUE], s[S_SIZE]);
    }
    s = s[S_NEXT];
  }
  return 0;
}

long out_names(long global) {
  long *s = symbols;
  while (s) {
    if (s[S_INDEX] && (s[S_GLOBAL] > 0) == global) out_name(s[S_NAME]);
    s = s[S_NEXT];
  }
  return 0;
}

long names_size;
long symbol_count;
long number_symbols(long global) {
  long *s = symbols;
  long *id;
  while (s) {
    if ((s[S_GLOBAL] > 0) == global && (global || !is_hidden(s))) {
      id = s[S_NAME];
      s[S_INDEX] = symbol_count;
      symbol_count = symbol_count + 1;
      id[N_PLACE] = names_size;
      names_size = names_size + id[N_LENGTH] + 1;
    }
    s = s[S_NEXT];
  }
  return symbol_count;
}

// Header, the list of sections, what is in them, symbols, their names, the names of
// sections, what is left to fill in. C_LEFT is how many of those a section has.
long write_out() {
  long i = 0;
  long n = section_count;
  long *c;
  long *s;
  long *id;
  long at;
  long local_count;
  long titles = 1;
  while (i < n) {
    c = sections[i];
    s = c[C_SYMBOL];
    s[S_INDEX] = i + 1;
    c[C_NUMBER] = i + 1;
    c[C_LEFT] = settle(c);
    i = i + 1;
  }
  s = symbols;
  while (s) {
    real(s);
    if (s[S_GLOBAL] < 0) s[S_GLOBAL] = 0;
    if (!s[S_SECTION]) if (!s[S_GLOBAL]) s[S_GLOBAL] = 1;
    s = s[S_NEXT];
  }
  symbol_count = n + 1;
  names_size = 1;
  local_count = number_symbols(0);
  number_symbols(1);

  out(0x464C457F, 4); out(0x00010102, 4); out(0, 8);
  out(1, 2); out(62, 2); out(1, 4); out(0, 8); out(0, 8); out(64, 8); out(0, 4);
  out(64, 2); out(0, 2); out(0, 2); out(64, 2); out(2 * n + 4, 2); out(n + 3, 2);
  at = 64 + (2 * n + 4) * 64;
  out_section(0, 0, 0, 0, 0, 0, 0, 0, 0);
  i = 0;
  while (i < n) {
    c = sections[i];
    id = c[C_NAME];
    if (c[C_TYPE] != NOTHING) at = at + c[C_ALIGN] - 1 & -c[C_ALIGN];
    out_section(titles, c[C_TYPE], c[C_FLAGS], at, c[C_SIZE], 0, 0, c[C_ALIGN], 0);
    if (c[C_TYPE] != NOTHING) at = at + c[C_SIZE];
    titles = titles + id[N_LENGTH] + 1;
    i = i + 1;
  }
  at = at + 7 & -8;
  out_section(0, 2, 0, at, symbol_count * 24, n + 2, local_count, 8, 24);
  at = at + symbol_count * 24;
  out_section(0, 3, 0, at, names_size, 0, 0, 1, 0);
  at = at + names_size;
  out_section(0, 3, 0, at, titles, 0, 0, 1, 0);
  at = at + titles + 7 & -8;
  i = 0;
  while (i < n) {
    c = sections[i];
    out_section(0, 4, 0, at, c[C_LEFT] * 24, n + 1, i + 1, 8, 24);
    at = at + c[C_LEFT] * 24;
    i = i + 1;
  }

  i = 0;
  while (i < n) {
    c = sections[i];
    if (c[C_TYPE] != NOTHING) { pad(c[C_ALIGN]); out_bytes(c); }
    i = i + 1;
  }
  pad(8);
  out_symbol(0, 0, 0, 0, 0);
  i = 0;
  while (i < n) { out_symbol(0, 3, i + 1, 0, 0); i = i + 1; }
  out_symbols(0);
  out_symbols(1);
  out(0, 1);
  out_names(0);
  out_names(1);
  out(0, 1);
  i = 0;
  while (i < n) { c = sections[i]; out_name(c[C_NAME]); i = i + 1; }
  pad(8);
  i = 0;
  while (i < n) { out_fixes(sections[i]); i = i + 1; }
  return 0;
}

long main(long argc, char **argv) {
  char *s = "ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz$.";
  if (argc != 3) fail("as OUT IN");
  while (s[0]) { class[s[0]] = 1; s = s + 1; }
  s = "0123456789";
  while (s[0]) { class[s[0]] = 2; s = s + 1; }
  tables_start();
  directives_start();
  file = argv[2];
  line = read_file(file);
  if (!line) fail("as: no such file");
  line_number = 1;
  section(d_text, 1, 6);
  section(d_data, 1, 3);
  section(d_text, 1, 6);
  read_all();
  create(argv[1]);
  write_out();
  return flush();
}
