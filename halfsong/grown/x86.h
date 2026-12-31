// What x86-64 can do, and the bytes for it. as.cc reads the operands and keeps the places.
#pragma once

// What an operand's register holds, in bytes; the last ones are other kinds
enum { BYTE = 1, WORD = 2, LONG = 4, QUAD = 8, XMM = 16, YMM = 32, ZMM = 64, HIGH = 100, MASK, FLOAT, SEGMENT, CONTROL, RIP };

struct Register { Text name; int size, number; };
inline Table<Register> registers;

struct Operand {
  enum { IMMEDIATE, REGISTER, MEMORY } kind;
  int size, number;             // of a register, or of the base of a place in memory: -1 is none, -2 is rip
  int index, scale;             // -1 is none
  int segment;                  // its prefix
  bool narrow;                  // addressed with 32 bits
  bool star;
  bool zero, spread;            // {z}, {1to8}
  int mask;
  Value v;
  bool is(int s) const { return kind == REGISTER && size == s; }
  bool general() const { return kind == REGISTER && (size <= QUAD || size == HIGH); }
  bool vector() const { return kind == REGISTER && size >= XMM && size <= ZMM; }
  bool plain() const { return !v.plus && !v.minus; }
};
inline Operand o[6];
inline int count;
inline List<u8> pending;        // prefixes written on the same line

// ---- the table

enum Kind : u8 {
  FIXED = 1,                    // nothing but its bytes
  ALU, ONE, STEP, SHIFT,        // which of its like
  WIDEN,                        // opcode, size it reads, size it makes
  LOAD,                         // prefix, opcode: a register from a register or memory
  STORE_TOO,                    // and the opcode to store with
  SETS, JUMP, SHORT,            // opcode
  MEMORY,                       // prefix, opcode, which: a place in memory, or a register, of no size
  MOV, MOVABS, TEST, LEA, IMUL, PUSH, POP, CALL, XCHG, BIT, DOUBLE, SWAP, STORE, PREFIX, NOP, CRC, WAITS,
  X87_MEMORY, X87, X87_TWO, X87_STATUS,
  VEX_LOAD, VEX_LAST, VEX_STEP, VEX_FIRST,      // general registers: the extra one is in the middle, first, last
  VECTOR,
};
struct Row { Text name; Kind kind; int a, b, c, d; };
inline Table<Row> rows;

inline void add(Kind kind, const char *s) {     // small letters are a name, then numbers in hex
  while (*s) {
    while (*s == ' ' || *s == '\n') s++;
    if (!*s) return;
    u32 n = 0;
    while (s[n] > ' ') n++;
    Row &r = rows[Text(s, n)];
    r.kind = kind;
    s += n;
    for (int *f = &r.a; *s == ' ' && s[1] < 'a' && s[1] > ' '; f++) {
      s++;
      for (*f = 0; *s > ' '; s++) *f = int(u32(*f) << 4 | u32(*s <= '9' ? *s - '0' : *s - 'A' + 10));
    }
  }
}

// Vector instructions. A name is that of SSE; with a v before it, it is that of AVX.
enum {
  N = 1,                        // as AVX it reads one register more than it did as SSE
  I = 4,                        // a number comes first
  W = 8,                        // the wide bit
  V = 16,                       // since AVX only
  F = 32,                       // since AVX-512 only
  EW = 64,                      // the wide bit, but for AVX-512 only
  R4 = 128,                     // reads three, one of them named in the last byte
  S = 256,                      // says with a letter how large its memory is, when only that tells
  M = 1 << 12,                  // times what the memory holds, when it is not a whole register
  P = 1 << 20,                  // times 1 + the number that its name stands for
};
struct Vector { const char *names; int prefix, code, store, flags; };

constexpr Vector vectors[] = {
  // a few names in a row are ps, pd, ss, sd or b, w, d, q of the same thing: see vectors_start
  {"movss", 0xF3, 0x0F10, 0x0F11, M * 4}, {"movsd", 0xF2, 0x0F10, 0x0F11, M * 8 | EW},
  {"movaps", 0, 0x0F28, 0x0F29}, {"movapd", 0x66, 0x0F28, 0x0F29, EW}, {"movups", 0, 0x0F10, 0x0F11}, {"movupd", 0x66, 0x0F10, 0x0F11, EW},
  {"movdqa", 0x66, 0x0F6F, 0x0F7F}, {"movdqu", 0xF3, 0x0F6F, 0x0F7F}, {"lddqu", 0xF2, 0x0FF0},
  {"vmovdqa32", 0x66, 0x0F6F, 0x0F7F, F}, {"vmovdqa64", 0x66, 0x0F6F, 0x0F7F, F | EW}, {"vmovdqu8", 0xF2, 0x0F6F, 0x0F7F, F},
  {"vmovdqu16", 0xF2, 0x0F6F, 0x0F7F, F | EW}, {"vmovdqu32", 0xF3, 0x0F6F, 0x0F7F, F}, {"vmovdqu64", 0xF3, 0x0F6F, 0x0F7F, F | EW},
  {"movlps", 0, 0x0F12, 0x0F13, N | M * 8}, {"movlpd", 0x66, 0x0F12, 0x0F13, N | M * 8 | EW}, {"movhps", 0, 0x0F16, 0x0F17, N | M * 8}, {"movhpd", 0x66, 0x0F16, 0x0F17, N | M * 8 | EW},
  {"movhlps", 0, 0x0F12, 0, N}, {"movlhps", 0, 0x0F16, 0, N}, {"movntdq", 0x66, 0, 0x0FE7}, {"movntps", 0, 0, 0x0F2B}, {"movntpd", 0x66, 0, 0x0F2B, EW}, {"movntdqa", 0x66, 0x0F382A},
  {"movddup", 0xF2, 0x0F12, 0, EW}, {"movshdup", 0xF3, 0x0F16}, {"movsldup", 0xF3, 0x0F12},
  {"ucomiss", 0, 0x0F2E, 0, M * 4}, {"ucomisd", 0x66, 0x0F2E, 0, M * 8 | EW}, {"comiss", 0, 0x0F2F, 0, M * 4}, {"comisd", 0x66, 0x0F2F, 0, M * 8 | EW},
  {"cvtss2sd", 0xF3, 0x0F5A, 0, N | M * 4}, {"cvtsd2ss", 0xF2, 0x0F5A, 0, N | M * 8 | EW}, {"cvtps2pd", 0, 0x0F5A}, {"cvtpd2ps", 0x66, 0x0F5A, 0, EW | S},
  {"cvtdq2pd", 0xF3, 0x0FE6}, {"cvtdq2ps", 0, 0x0F5B}, {"cvtps2dq", 0x66, 0x0F5B}, {"cvttps2dq", 0xF3, 0x0F5B}, {"cvttpd2dq", 0x66, 0x0FE6, 0, S}, {"cvtpd2dq", 0xF2, 0x0FE6, 0, S},
  {"movmskps", 0, 0x0F50}, {"movmskpd", 0x66, 0x0F50}, {"pmovmskb", 0x66, 0x0FD7}, {"ptest", 0x66, 0x0F3817}, {"vtestps", 0x66, 0x0F380E, 0, V}, {"vtestpd", 0x66, 0x0F380F, 0, V},
  {"shufps", 0, 0x0FC6, 0, N | I}, {"shufpd", 0x66, 0x0FC6, 0, N | I | EW}, {"pshufd", 0x66, 0x0F70, 0, I}, {"pshuflw", 0xF2, 0x0F70, 0, I}, {"pshufhw", 0xF3, 0x0F70, 0, I},
  {"pshufb", 0x66, 0x0F3800, 0, N}, {"palignr", 0x66, 0x0F3A0F, 0, N | I}, {"pblendw", 0x66, 0x0F3A0E, 0, N | I}, {"vpblendd", 0x66, 0x0F3A02, 0, N | I | V},
  {"blendps", 0x66, 0x0F3A0C, 0, N | I}, {"blendpd", 0x66, 0x0F3A0D, 0, N | I}, {"dpps", 0x66, 0x0F3A40, 0, N | I}, {"dppd", 0x66, 0x0F3A41, 0, N | I},
  {"pand", 0x66, 0x0FDB, 0, N}, {"pandn", 0x66, 0x0FDF, 0, N}, {"por", 0x66, 0x0FEB, 0, N}, {"pxor", 0x66, 0x0FEF, 0, N},
  {"vpandd", 0x66, 0x0FDB, 0, N | F}, {"vpandq", 0x66, 0x0FDB, 0, N | F | EW}, {"vpandnd", 0x66, 0x0FDF, 0, N | F}, {"vpandnq", 0x66, 0x0FDF, 0, N | F | EW},
  {"vpord", 0x66, 0x0FEB, 0, N | F}, {"vporq", 0x66, 0x0FEB, 0, N | F | EW}, {"vpxord", 0x66, 0x0FEF, 0, N | F}, {"vpxorq", 0x66, 0x0FEF, 0, N | F | EW},
  {"paddb", 0x66, 0x0FFC, 0, N}, {"paddw", 0x66, 0x0FFD, 0, N}, {"paddd", 0x66, 0x0FFE, 0, N}, {"paddq", 0x66, 0x0FD4, 0, N | EW},
  {"psubb", 0x66, 0x0FF8, 0, N}, {"psubw", 0x66, 0x0FF9, 0, N}, {"psubd", 0x66, 0x0FFA, 0, N}, {"psubq", 0x66, 0x0FFB, 0, N | EW},
  {"paddusb", 0x66, 0x0FDC, 0, N}, {"paddusw", 0x66, 0x0FDD, 0, N}, {"paddsb", 0x66, 0x0FEC, 0, N}, {"paddsw", 0x66, 0x0FED, 0, N},
  {"psubusb", 0x66, 0x0FD8, 0, N}, {"psubusw", 0x66, 0x0FD9, 0, N}, {"psubsb", 0x66, 0x0FE8, 0, N}, {"psubsw", 0x66, 0x0FE9, 0, N},
  {"pcmpeqb", 0x66, 0x0F74, 0, N}, {"pcmpeqw", 0x66, 0x0F75, 0, N}, {"pcmpeqd", 0x66, 0x0F76, 0, N}, {"pcmpeqq", 0x66, 0x0F3829, 0, N | EW},
  {"pcmpgtb", 0x66, 0x0F64, 0, N}, {"pcmpgtw", 0x66, 0x0F65, 0, N}, {"pcmpgtd", 0x66, 0x0F66, 0, N}, {"pcmpgtq", 0x66, 0x0F3837, 0, N | EW},
  {"pminub", 0x66, 0x0FDA, 0, N}, {"pminsw", 0x66, 0x0FEA, 0, N}, {"pmaxub", 0x66, 0x0FDE, 0, N}, {"pmaxsw", 0x66, 0x0FEE, 0, N},
  {"pminsb", 0x66, 0x0F3838, 0, N}, {"pminsd", 0x66, 0x0F3839, 0, N}, {"pminuw", 0x66, 0x0F383A, 0, N}, {"pminud", 0x66, 0x0F383B, 0, N},
  {"pmaxsb", 0x66, 0x0F383C, 0, N}, {"pmaxsd", 0x66, 0x0F383D, 0, N}, {"pmaxuw", 0x66, 0x0F383E, 0, N}, {"pmaxud", 0x66, 0x0F383F, 0, N},
  {"pavgb", 0x66, 0x0FE0, 0, N}, {"pavgw", 0x66, 0x0FE3, 0, N}, {"psadbw", 0x66, 0x0FF6, 0, N}, {"pmaddwd", 0x66, 0x0FF5, 0, N}, {"pmaddubsw", 0x66, 0x0F3804, 0, N},
  {"pmullw", 0x66, 0x0FD5, 0, N}, {"pmulhw", 0x66, 0x0FE5, 0, N}, {"pmulhuw", 0x66, 0x0FE4, 0, N}, {"pmuludq", 0x66, 0x0FF4, 0, N | EW}, {"pmulld", 0x66, 0x0F3840, 0, N}, {"pmuldq", 0x66, 0x0F3828, 0, N | EW},
  {"pabsb", 0x66, 0x0F381C}, {"pabsw", 0x66, 0x0F381D}, {"pabsd", 0x66, 0x0F381E}, {"phaddw", 0x66, 0x0F3801, 0, N}, {"phaddd", 0x66, 0x0F3802, 0, N},
  {"psignb", 0x66, 0x0F3808, 0, N}, {"psignw", 0x66, 0x0F3809, 0, N}, {"psignd", 0x66, 0x0F380A, 0, N}, {"haddps", 0xF2, 0x0F7C, 0, N}, {"haddpd", 0x66, 0x0F7C, 0, N},
  {"packsswb", 0x66, 0x0F63, 0, N}, {"packssdw", 0x66, 0x0F6B, 0, N}, {"packuswb", 0x66, 0x0F67, 0, N}, {"packusdw", 0x66, 0x0F382B, 0, N},
  {"punpcklbw", 0x66, 0x0F60, 0, N}, {"punpcklwd", 0x66, 0x0F61, 0, N}, {"punpckldq", 0x66, 0x0F62, 0, N}, {"punpcklqdq", 0x66, 0x0F6C, 0, N | EW},
  {"punpckhbw", 0x66, 0x0F68, 0, N}, {"punpckhwd", 0x66, 0x0F69, 0, N}, {"punpckhdq", 0x66, 0x0F6A, 0, N}, {"punpckhqdq", 0x66, 0x0F6D, 0, N | EW},
  {"unpcklps", 0, 0x0F14, 0, N}, {"unpcklpd", 0x66, 0x0F14, 0, N | EW}, {"unpckhps", 0, 0x0F15, 0, N}, {"unpckhpd", 0x66, 0x0F15, 0, N | EW},
  {"pcmpestrm", 0x66, 0x0F3A60, 0, I}, {"pcmpestri", 0x66, 0x0F3A61, 0, I}, {"pcmpistrm", 0x66, 0x0F3A62, 0, I}, {"pcmpistri", 0x66, 0x0F3A63, 0, I},
  {"roundps", 0x66, 0x0F3A08, 0, I}, {"roundpd", 0x66, 0x0F3A09, 0, I}, {"roundss", 0x66, 0x0F3A0A, 0, N | I}, {"roundsd", 0x66, 0x0F3A0B, 0, N | I},
  {"aesenc", 0x66, 0x0F38DC, 0, N}, {"aesenclast", 0x66, 0x0F38DD, 0, N}, {"aesdec", 0x66, 0x0F38DE, 0, N}, {"aesdeclast", 0x66, 0x0F38DF, 0, N}, {"aesimc", 0x66, 0x0F38DB}, {"aeskeygenassist", 0x66, 0x0F3ADF, 0, I}, {"pclmulqdq", 0x66, 0x0F3A44, 0, N | I},
  {"pmovsxbw", 0x66, 0x0F3820, 0, M * 8}, {"pmovsxbd", 0x66, 0x0F3821, 0, M * 4}, {"pmovsxbq", 0x66, 0x0F3822, 0, M * 2}, {"pmovsxwd", 0x66, 0x0F3823, 0, M * 8}, {"pmovsxwq", 0x66, 0x0F3824, 0, M * 4}, {"pmovsxdq", 0x66, 0x0F3825, 0, M * 8},
  {"pmovzxbw", 0x66, 0x0F3830, 0, M * 8}, {"pmovzxbd", 0x66, 0x0F3831, 0, M * 4}, {"pmovzxbq", 0x66, 0x0F3832, 0, M * 2}, {"pmovzxwd", 0x66, 0x0F3833, 0, M * 8}, {"pmovzxwq", 0x66, 0x0F3834, 0, M * 4}, {"pmovzxdq", 0x66, 0x0F3835, 0, M * 8},
  {"extractps", 0x66, 0, 0x0F3A17, I | M * 4}, {"pextrb", 0x66, 0, 0x0F3A14, I | M}, {"pextrd", 0x66, 0, 0x0F3A16, I | M * 4}, {"pextrq", 0x66, 0, 0x0F3A16, I | W | M * 8}, {"pextrw", 0x66, 0x0FC5, 0x0F3A15, I | M * 2},
  {"pinsrb", 0x66, 0x0F3A20, 0, N | I | M}, {"pinsrw", 0x66, 0x0FC4, 0, N | I | M * 2}, {"pinsrd", 0x66, 0x0F3A22, 0, N | I | M * 4}, {"pinsrq", 0x66, 0x0F3A22, 0, N | I | W | M * 8}, {"insertps", 0x66, 0x0F3A21, 0, N | I | M * 4},
  {"vextractf128", 0x66, 0, 0x0F3A19, I | V}, {"vextracti128", 0x66, 0, 0x0F3A39, I | V}, {"vinsertf128", 0x66, 0x0F3A18, 0, N | I | V}, {"vinserti128", 0x66, 0x0F3A38, 0, N | I | V}, {"vperm2f128", 0x66, 0x0F3A06, 0, N | I | V}, {"vperm2i128", 0x66, 0x0F3A46, 0, N | I | V},
  {"vpermilps", 0x66, 0x0F3A04, 0, I | V}, {"vpermilpd", 0x66, 0x0F3A05, 0, I | V | EW}, {"vpermq", 0x66, 0x0F3A00, 0, I | V | W}, {"vpermpd", 0x66, 0x0F3A01, 0, I | V | W}, {"vpermd", 0x66, 0x0F3836, 0, N | V}, {"vpermps", 0x66, 0x0F3816, 0, N | V},
  {"vbroadcastss", 0x66, 0x0F3818, 0, V | M * 4}, {"vbroadcastsd", 0x66, 0x0F3819, 0, V | EW | M * 8}, {"vbroadcastf128", 0x66, 0x0F381A, 0, V}, {"vbroadcasti128", 0x66, 0x0F385A, 0, V},
  {"vpbroadcastb", 0x66, 0x0F3878, 0, V | M}, {"vpbroadcastw", 0x66, 0x0F3879, 0, V | M * 2}, {"vpbroadcastd", 0x66, 0x0F3858, 0, V | M * 4}, {"vpbroadcastq", 0x66, 0x0F3859, 0, V | EW | M * 8},
  {"vpsllvd", 0x66, 0x0F3847, 0, N | V}, {"vpsllvq", 0x66, 0x0F3847, 0, N | V | W}, {"vpsrlvd", 0x66, 0x0F3845, 0, N | V}, {"vpsrlvq", 0x66, 0x0F3845, 0, N | V | W}, {"vpsravd", 0x66, 0x0F3846, 0, N | V},
  {"vblendvps", 0x66, 0x0F3A4A, 0, N | V | R4}, {"vblendvpd", 0x66, 0x0F3A4B, 0, N | V | R4}, {"vpblendvb", 0x66, 0x0F3A4C, 0, N | V | R4}, {"pblendvb", 0x66, 0x0F3810}, {"blendvps", 0x66, 0x0F3814}, {"blendvpd", 0x66, 0x0F3815},
  {"vpternlogd", 0x66, 0x0F3A25, 0, N | I | F}, {"vpternlogq", 0x66, 0x0F3A25, 0, N | I | F | EW},
  {"vptestmb", 0x66, 0x0F3826, 0, N | F}, {"vptestmw", 0x66, 0x0F3826, 0, N | F | EW}, {"vptestmd", 0x66, 0x0F3827, 0, N | F}, {"vptestmq", 0x66, 0x0F3827, 0, N | F | EW},
  {"vptestnmb", 0xF3, 0x0F3826, 0, N | F}, {"vptestnmw", 0xF3, 0x0F3826, 0, N | F | EW}, {"vptestnmd", 0xF3, 0x0F3827, 0, N | F}, {"vptestnmq", 0xF3, 0x0F3827, 0, N | F | EW},
  // the registers that masks are kept in
  {"kandw", 0, 0x0F41, 0, N | V}, {"kandb", 0x66, 0x0F41, 0, N | V}, {"kandq", 0, 0x0F41, 0, N | V | W}, {"kandd", 0x66, 0x0F41, 0, N | V | W},
  {"kandnw", 0, 0x0F42, 0, N | V}, {"kandnb", 0x66, 0x0F42, 0, N | V}, {"kandnq", 0, 0x0F42, 0, N | V | W}, {"kandnd", 0x66, 0x0F42, 0, N | V | W},
  {"korw", 0, 0x0F45, 0, N | V}, {"korb", 0x66, 0x0F45, 0, N | V}, {"korq", 0, 0x0F45, 0, N | V | W}, {"kord", 0x66, 0x0F45, 0, N | V | W},
  {"kxorw", 0, 0x0F47, 0, N | V}, {"kxorb", 0x66, 0x0F47, 0, N | V}, {"kxorq", 0, 0x0F47, 0, N | V | W}, {"kxord", 0x66, 0x0F47, 0, N | V | W},
  {"kortestw", 0, 0x0F98, 0, V}, {"kortestb", 0x66, 0x0F98, 0, V}, {"kortestq", 0, 0x0F98, 0, V | W}, {"kortestd", 0x66, 0x0F98, 0, V | W},
  {"knotw", 0, 0x0F44, 0, V}, {"knotb", 0x66, 0x0F44, 0, V}, {"knotq", 0, 0x0F44, 0, V | W}, {"knotd", 0x66, 0x0F44, 0, V | W}, {"kunpckbw", 0x66, 0x0F4B, 0, N | V}, {"kunpckwd", 0, 0x0F4B, 0, N | V}, {"kunpckdq", 0, 0x0F4B, 0, N | V | W},
};
inline List<Vector> more;       // those that are made from a rule

inline void vector_add(Text name, Vector v) {
  Row &r = rows[name];
  r.kind = VECTOR;
  r.a = more.count;
  more.add(v);
}

inline void vectors_start() {
  for (const Vector &v : vectors) vector_add(v.names, v);
  constexpr struct { const char *end; int prefix, flags; bool one; } forms[] = {{"ps", 0, 0}, {"pd", 0x66, EW}, {"ss", 0xF3, M * 4, true}, {"sd", 0xF2, M * 8 | EW, true}};
  constexpr struct { const char *name; int code, flags; bool all; } sums[] = {
    {"add", 0x0F58, N, true}, {"mul", 0x0F59, N, true}, {"sub", 0x0F5C, N, true}, {"min", 0x0F5D, N, true}, {"div", 0x0F5E, N, true}, {"max", 0x0F5F, N, true},
    {"and", 0x0F54, N, false}, {"andn", 0x0F55, N, false}, {"or", 0x0F56, N, false}, {"xor", 0x0F57, N, false}, {"sqrt", 0x0F51, 0, true}, {"cmp", 0x0FC2, N | I, true}};
  constexpr const char *how[] = {"eq", "lt", "le", "unord", "neq", "nlt", "nle", "ord", "eq_uq", "nge", "ngt", "false", "neq_oq", "ge", "gt", "true"};
  constexpr const char *whole[] = {"eq", "lt", "le", "", "neq", "nlt", "nle"};
  for (auto &f : forms) {
    for (auto &s : sums)
      if (s.all || !f.one) vector_add(join(s.name, f.end), {"", f.prefix, s.code, 0, s.flags | f.flags | (f.one ? N : 0)});
    for (int i = 0; i < 16; i++)
      vector_add(join(i < 8 ? "cmp" : "vcmp", how[i], f.end), {"", f.prefix, 0x0FC2, 0, N | f.flags | P * (i + 1) | (i < 8 ? 0 : V)});
    int wide = f.flags & EW ? W : 0;
    constexpr struct { const char *name; int at, fma4; } fused[] = {{"vfmadd", 0x98, 0x68}, {"vfmsub", 0x9A, 0x6C}, {"vfnmadd", 0x9C, 0x78}, {"vfnmsub", 0x9E, 0x7C}, {"vfmaddsub", 0x96, 0x5C}, {"vfmsubadd", 0x97, 0x5E}};
    for (auto &m : fused) {
      if (f.one && m.at < 0x98) continue;
      int odd = m.at >= 0x98 && f.one;
      const char *orders[] = {"132", "213", "231"};
      for (int i = 0; i < 3; i++) vector_add(join(m.name, orders[i], f.end), {"", 0x66, 0x0F3800 + m.at + 16 * i + odd, 0, N | V | wide | (f.flags & ~EW)});
      vector_add(join(m.name, f.end), {"", 0x66, 0x0F3A00 + m.fma4 + 2 * odd + !!wide, 0, N | V | R4});
    }
  }
  for (int i = 0; i < 7; i++) {
    if (i == 3) continue;
    constexpr struct { const char *end; int code, flags; } forms[] = {{"b", 0x0F3A3F, 0}, {"ub", 0x0F3A3E, 0}, {"w", 0x0F3A3F, EW}, {"uw", 0x0F3A3E, EW}, {"d", 0x0F3A1F, 0}, {"ud", 0x0F3A1E, 0}, {"q", 0x0F3A1F, EW}, {"uq", 0x0F3A1E, EW}};
    for (auto &f : forms) {
      if (i) vector_add(join("vpcmp", whole[i], f.end), {"", 0x66, f.code, 0, N | F | f.flags | P * (i + 1)});
      else if (f.end[0] == 'u') vector_add(join("vpcmpeq", f.end), {"", 0x66, f.code, 0, N | F | f.flags | P});
      vector_add(join("vpcmp", f.end), {"", 0x66, f.code, 0, N | I | F | f.flags});
    }
  }
}

inline void conditions(const char *before, Kind kind, int prefix, int from) {
  constexpr const char *names[] = {"o no b ae e ne be a s ns p np l ge le g", "- - c nc z nz na nbe - - pe po nge nl ng nle", "- - nae nb"};
  for (const char *s : names)
    for (int i = 0; *s; i++) {
      u32 n = 0;
      while (s[n] > ' ') n++;
      if (*s != '-') {
        Row &r = rows[join(before, Text(s, n))];
        r.kind = kind;
        r.a = prefix;
        r.b = from + i;
      }
      s += n + (s[n] == ' ');
    }
}

inline void instructions_start() {
  auto regs = [](const char *s, int size) {
    for (int i = 0; *s; i++) {
      u32 n = 0;
      while (s[n] > ' ') n++;
      Register &r = registers[Text(s, n)];
      r.size = size;
      r.number = i;
      s += n + (s[n] == ' ');
    }
  };
  regs("al cl dl bl spl bpl sil dil r8b r9b r10b r11b r12b r13b r14b r15b", BYTE);
  regs("ax cx dx bx sp bp si di r8w r9w r10w r11w r12w r13w r14w r15w", WORD);
  regs("eax ecx edx ebx esp ebp esi edi r8d r9d r10d r11d r12d r13d r14d r15d", LONG);
  regs("rax rcx rdx rbx rsp rbp rsi rdi r8 r9 r10 r11 r12 r13 r14 r15 rip", QUAD);
  regs("? ? ? ? ah ch dh bh", HIGH);
  regs("k0 k1 k2 k3 k4 k5 k6 k7", MASK);
  regs("es cs ss ds fs gs", SEGMENT);
  regs("st", FLOAT);
  registers["rip"].size = RIP;
  for (int i = 0; i < 32; i++) {
    char number[3] = {char(i < 10 ? '0' + i : '0' + i / 10), char(i < 10 ? 0 : '0' + i % 10)};
    for (int size = XMM; size <= ZMM; size *= 2) {
      Register &r = registers[join(size == XMM ? "xmm" : size == YMM ? "ymm" : "zmm", number)];
      r.size = size;
      r.number = i;
    }
  }
  conditions("j", JUMP, 0, 0);
  conditions("set", SETS, 0, 0x0F90);
  conditions("cmov", LOAD, 0, 0x0F40);
  add(FIXED, "leave C9 hlt F4 ud2 0F0B syscall 0F05 cpuid 0FA2 cld FC std FD cli FA sti FB cmc F5 clc F8 stc F9 sahf 9E lahf 9F pushf 9C popf 9D int3 CC");
  add(FIXED, "cltq 4898 cqto 4899 cltd 99 cwtl 98 cwtd 6699 cbtw 6698 mfence 0FAEF0 lfence 0FAEE8 sfence 0FAEF8 pause F390 endbr64 F30F1EFA rdtsc 0F31 rdtscp 0F01F9");
  add(FIXED, "xgetbv 0F01D0 xsetbv 0F01D1 rdpkru 0F01EE wrpkru 0F01EF xend 0F01D5 xtest 0F01D6 emms 0F77 vzeroupper C5F877 vzeroall C5FC77 saveprevssp F30F01EA setssbsy F30F01E8");
  add(FIXED, "stosb AA stosw 66AB stosl AB stosq 48AB movsb A4 movsw 66A5 movsl A5 movsq 48A5 scasb AE cmpsb A6 lodsb AC");
  add(ALU, "add 0 or 1 adc 2 sbb 3 and 4 sub 5 xor 6 cmp 7");
  add(ONE, "not 2 neg 3 mul 4 div 6 idiv 7");
  add(STEP, "inc 0 dec 1");
  add(SHIFT, "rol 0 ror 1 rcl 2 rcr 3 shl 4 sal 4 shr 5 sar 7");
  add(WIDEN, "movzbw 0FB6 1 2 movzbl 0FB6 1 4 movzbq 0FB6 1 8 movzwl 0FB7 2 4 movzwq 0FB7 2 8");
  add(WIDEN, "movsbw 0FBE 1 2 movsbl 0FBE 1 4 movsbq 0FBE 1 8 movswl 0FBF 2 4 movswq 0FBF 2 8 movslq 63 4 8");
  add(LOAD, "bsf 0 0FBC bsr 0 0FBD popcnt F3 0FB8 tzcnt F3 0FBC lzcnt F3 0FBD adcx 66 0F38F6 adox F3 0F38F6");
  add(STORE_TOO, "movbe 0 0F38F0 0F38F1");
  add(MOV, "mov"); add(MOVABS, "movabs"); add(TEST, "test"); add(LEA, "lea"); add(IMUL, "imul"); add(PUSH, "push"); add(POP, "pop"); add(XCHG, "xchg");
  add(CALL, "call E8 2 jmp E9 4 ret C3 xbegin C7F8");
  add(SHORT, "jrcxz E3 jecxz 67E3 loop E2 loope E1 loopne E0");
  add(BIT, "bt 4 bts 5 btr 6 btc 7");
  add(DOUBLE, "shld 0FA4 shrd 0FAC");
  add(SWAP, "bswap"); add(NOP, "nop"); add(CRC, "crc32");
  add(STORE, "cmpxchg 0FB0 xadd 0FC0");
  add(PREFIX, "rep F3 repe F3 repz F3 repne F2 repnz F2 lock F0 data16 66 rex64 48 notrack 3E bnd F2 cs 2E");
  add(MEMORY, "fxsave 0 0FAE 0 fxrstor 0 0FAE 1 ldmxcsr 0 0FAE 2 stmxcsr 0 0FAE 3 xsave 0 0FAE 4 xrstor 0 0FAE 5 xsaveopt 0 0FAE 6 clflush 0 0FAE 7 clflushopt 66 0FAE 7 clwb 66 0FAE 6");
  add(MEMORY, "xsavec 0 0FC7 4 cmpxchg8b 0 0FC7 1 cmpxchg16b 0 0FC7 1 8 fxsave64 0 0FAE 0 8 fxrstor64 0 0FAE 1 8 xsave64 0 0FAE 4 8 xrstor64 0 0FAE 5 8 xsavec64 0 0FC7 4 8 rstorssp F3 0F01 5");
  add(MEMORY, "prefetchnta 0 0F18 0 prefetcht0 0 0F18 1 prefetcht1 0 0F18 2 prefetcht2 0 0F18 3 prefetchw 0 0F0D 1 tpause 66 0FAE 6 umonitor F3 0FAE 6 umwait F2 0FAE 6");
  add(MEMORY, "rdfsbase F3 0FAE 0 rdgsbase F3 0FAE 1 wrfsbase F3 0FAE 2 wrgsbase F3 0FAE 3 incsspq F3 0FAE 5 rdsspq F3 0F1E 1 rdrand 0 0FC7 6 rdseed 0 0FC7 7");
  add(VEX_LOAD, "andn 0 0F38F2 pdep F2 0F38F5 pext F3 0F38F5 mulx F2 0F38F6");
  add(VEX_FIRST, "bzhi 0 0F38F5 bextr 0 0F38F7 shlx 66 0F38F7 sarx F3 0F38F7 shrx F2 0F38F7");
  add(VEX_STEP, "blsr 1 blsmsk 2 blsi 3");
  add(X87_MEMORY, "flds D9 0 fldl DD 0 fldt DB 5 fsts D9 2 fstl DD 2 fstps D9 3 fstpl DD 3 fstpt DB 7 fldcw D9 5 fnstcw D9 7 fldenv D9 4 fnstenv D9 6");
  add(X87_MEMORY, "filds DF 0 fildl DB 0 fildll DF 5 fildq DF 5 fists DF 2 fistl DB 2 fistps DF 3 fistpl DB 3 fistpll DF 7 fistpq DF 7 fisttps DF 1 fisttpl DB 1 fisttpll DD 1 fisttpq DD 1");
  add(X87_MEMORY, "fadds D8 0 fmuls D8 1 fcoms D8 2 fcomps D8 3 fsubs D8 4 fsubrs D8 5 fdivs D8 6 fdivrs D8 7");
  add(X87_MEMORY, "faddl DC 0 fmull DC 1 fcoml DC 2 fcompl DC 3 fsubl DC 4 fsubrl DC 5 fdivl DC 6 fdivrl DC 7");
  add(X87_MEMORY, "fiaddl DA 0 fimull DA 1 fisubl DA 4 fisubrl DA 5 fidivl DA 6 fidivrl DA 7 fiadds DE 0 fimuls DE 1 fisubs DE 4 fisubrs DE 5 fidivs DE 6 fidivrs DE 7");
  add(X87, "fld D9C0 fxch D9C8 ffree DDC0 ffreep DFC0 fst DDD0 fstp DDD8 fucom DDE0 fucomp DDE8 fucomi DBE8 fcomi DBF0 fucomip DFE8 fcomip DFF0 fcom D8D0 fcomp D8D8");
  add(X87, "faddp DEC0 fmulp DEC8 fsubp DEE0 fsubrp DEE8 fdivp DEF0 fdivrp DEF8 fcmovb DAC0 fcmove DAC8 fcmovbe DAD0 fcmovu DAD8 fcmovnb DBC0 fcmovne DBC8 fcmovnbe DBD0 fcmovnu DBD8");
  add(X87_TWO, "fadd D8C0 DCC0 fmul D8C8 DCC8 fsub D8E0 DCE0 fsubr D8E8 DCE8 fdiv D8F0 DCF0 fdivr D8F8 DCF8");
  add(FIXED, "fchs D9E0 fabs D9E1 ftst D9E4 fxam D9E5 fld1 D9E8 fldl2t D9E9 fldl2e D9EA fldpi D9EB fldlg2 D9EC fldln2 D9ED fldz D9EE fsqrt D9FA fnop D9D0 fcompp DED9 fucompp DAE9");
  add(FIXED, "f2xm1 D9F0 fyl2x D9F1 fptan D9F2 fpatan D9F3 fxtract D9F4 fprem1 D9F5 fdecstp D9F6 fincstp D9F7 fprem D9F8 fyl2xp1 D9F9 fsincos D9FB frndint D9FC fscale D9FD fsin D9FE fcos D9FF");
  add(FIXED, "fnclex DBE2 fninit DBE3 fwait 9B");
  add(X87_STATUS, "fnstsw 0 fstsw 9B");
  add(WAITS, "fstcw D9 7 fstenv D9 6 fsave DD 6 fclex DBE2 finit DBE3");
  vectors_start();
}

// ---- bytes

inline void byte(int v) { put(v, 1); }
inline void bytes_of(u32 code) { for (int s = 24; s >= 0; s -= 8) if (code >> s || !s) byte(code >> s & 255); }

// The register field, and an operand that may be memory, before `after` more bytes.
// each is what a small distance is counted in
inline void place(int r, const Operand &m, int after, int each = 1, int got = R_GOTPCREL) {
  r = (r & 7) << 3;
  if (m.kind == Operand::REGISTER) return byte(0xC0 | r | m.number & 7);
  if (m.kind == Operand::IMMEDIATE) wrong("not a number here");
  i64 v = m.v.add;
  if (m.number == -2) {
    byte(r | 5);
    int type = m.v.ref ? m.v.ref == R_GOTPCREL ? got : m.v.ref : R_PC32;
    if (m.plain()) return put(v, 4);
    Value t = m.v;
    t.add = v - 4 - after;
    return fix(type, t, 4);
  }
  auto far = [&] {
    if (m.plain()) return put(v, 4);
    fix(m.v.ref ? m.v.ref : R_32S, m.v, 4);
  };
  if (m.number == -1) {
    byte(r | 4);
    byte(m.index >= 0 ? m.scale << 6 | (m.index & 7) << 3 | 5 : 0x25);
    return far();
  }
  int mod = !m.plain() ? 2 : v == 0 && (m.number & 7) != 5 ? 0 : v % each == 0 && v / each >= -128 && v / each < 128 ? 1 : 2;
  if (m.index >= 0 || (m.number & 7) == 4) {
    byte(mod << 6 | r | 4);
    byte(m.scale << 6 | (m.index >= 0 ? m.index & 7 : 4) << 3 | m.number & 7);
  } else byte(mod << 6 | r | m.number & 7);
  if (mod == 1) byte(v / each & 255);
  if (mod == 2) far();
}

inline void prefixes(const Operand *m, int size, int prefix) {
  if (m && m->kind == Operand::MEMORY) {
    if (m->segment) byte(m->segment);
    if (m->narrow) byte(0x67);
  }
  if (size == WORD || prefix == 0x66) byte(0x66);
  for (u8 p : pending) byte(p);
  if (prefix && prefix != 0x66) byte(prefix);
}

inline void encode(int prefix, int size, int code, int r, const Operand &m, int after = 0, int r_size = 0) {
  prefixes(&m, size, prefix);
  bool memory = m.kind == Operand::MEMORY;
  int rex = (size == QUAD ? 0x48 : 0) | (r > 7 ? 0x44 : 0) | (m.number > 7 ? 0x41 : 0) | (memory && m.index > 7 ? 0x42 : 0)
    | (r_size == BYTE && r > 3 ? 0x40 : 0) | (m.is(BYTE) && m.number > 3 ? 0x40 : 0);
  if (rex && (r_size == HIGH || m.is(HIGH))) wrong("ah cannot go there");
  if (rex) byte(rex);
  bytes_of(code);
  bool relax = code == 0x8B || code == 0x85 || code == 0xFF && (r == 2 || r == 4) || code < 0x40 && (code & 7) == 3;
  place(r, m, after, 1, relax ? rex ? R_REX_GOTPCRELX : R_GOTPCRELX : R_GOTPCREL);
}
inline void encode(int prefix, int size, int code, const Operand &r, const Operand &m, int after = 0) { encode(prefix, size, code, r.number, m, after, r.size); }

inline int map_of(int &code) {  // which list of codes it is in
  int map = code >> 8 == 0x0F ? 1 : code >> 8 == 0x0F38 ? 2 : 3;
  code &= 255;
  return map;
}
inline int short_prefix(int p) { return p == 0x66 ? 1 : p == 0xF3 ? 2 : p == 0xF2 ? 3 : 0; }

inline void vex(int prefix, bool wide, int length, int code, int r, int extra, const Operand &m, int after) {
  if (m.kind == Operand::MEMORY) { if (m.segment) byte(m.segment); if (m.narrow) byte(0x67); }
  int map = map_of(code);
  bool x = m.kind == Operand::MEMORY && m.index > 7, b = m.number > 7;
  int rest = (~extra & 15) << 3 | length << 2 | short_prefix(prefix);
  if (map == 1 && !wide && !x && !b) { byte(0xC5); byte((r < 8) << 7 | rest); }
  else { byte(0xC4); byte((r < 8) << 7 | !x << 6 | !b << 5 | map); byte(wide << 7 | rest); }
  byte(code);
  place(r, m, after);
}

inline void evex(int prefix, bool wide, int length, int code, int r, int extra, const Operand &m, int mask, bool zero, int each, int after) {
  if (m.kind == Operand::MEMORY) { if (m.segment) byte(m.segment); if (m.narrow) byte(0x67); }
  int map = map_of(code);
  bool memory = m.kind == Operand::MEMORY;
  bool x = memory ? m.index >= 0 && m.index & 8 : m.number & 16;
  bool b = m.number >= 0 && m.number & 8;
  byte(0x62);
  byte(!(r & 8) << 7 | !x << 6 | !b << 5 | !(r & 16) << 4 | map);
  byte(wide << 7 | (~extra & 15) << 3 | 4 | short_prefix(prefix));
  byte(zero << 7 | length << 5 | m.spread << 4 | !(extra & 16) << 3 | mask);
  byte(code);
  place(r, m, after, each);
}

inline bool small(const Operand &i) { return i.plain() && i.v.add >= -128 && i.v.add < 128; }
inline void immediate(const Operand &i, int n, bool is_signed = true) {
  if (i.kind != Operand::IMMEDIATE) wrong("a number was expected");
  if (i.plain()) return put(i.v.add, n);
  fix(i.v.ref ? i.v.ref : n == 8 ? R_64 : n == 4 ? is_signed ? R_32S : R_32 : n == 2 ? R_16 : R_8, i.v, n);
}
inline void needs(int n) { if (count != n) wrong("not that many operands"); }

// ---- each kind

inline void vector(const Vector &v, bool avx, Text name) {
  Operand *a = o;
  int n = count, first = 0;
  if (v.flags & I) { first = 1; a++; n--; }
  if (n < 1) wrong("not that many operands");
  int wide = 0, high = 0;
  bool masks = false;
  int mask = 0;
  bool zero = false, spread = false;
  for (int i = 0; i < n; i++) {
    if (a[i].vector()) {
      if (a[i].size > wide) wide = a[i].size;
      if (a[i].number > high) high = a[i].number;
    }
    if (a[i].is(MASK)) masks = true;
    if (a[i].mask) mask = a[i].mask;
    zero |= a[i].zero;
    spread |= a[i].spread;
  }
  if (v.flags & S && a[0].kind == Operand::MEMORY && name.ends("y")) wide = YMM;
  Operand &to = a[n - 1];
  int after = (v.flags & (I | R4) || v.flags >= P);
  auto rest = [&] {
    if (v.flags & I) put(o[0].v.add, 1);
    else if (v.flags >= P) byte((v.flags >> 20) - 1);
  };
  if (!avx) {
    if (v.flags & (V | F)) wrong("no such instruction");
    if (n == 3 && a[0].is(XMM)) { a++; n--; }   // blendv: it says %xmm0 for nothing
    needs(first + 2);
    bool store = !v.code || (a[1].kind == Operand::MEMORY && v.store);
    if (!store && a[1].kind == Operand::MEMORY) wrong("it does not store");
    encode(v.prefix, v.flags & W ? QUAD : 0, store ? v.store : v.code, store ? a[0].number : a[1].number, store ? a[1] : a[0], after);
    return rest();
  }
  bool store = !v.code || (to.kind == Operand::MEMORY && v.store);
  int r = store ? a[n - 2].number : to.number, extra = 0;
  Operand *m = store ? &to : &a[n > 2 ? n - 3 : 0];
  if (n == 3) extra = a[1].number;
  int code = store ? v.store : v.code;
  bool new_style = v.flags & F || wide == ZMM || high > 15 || mask || spread || (masks && a[0].size != MASK && a[0].size > QUAD && a[0].size != HIGH) || (masks && wide);
  if (new_style) {
    int length = v.flags & M * 255 && v.flags & N ? 0 : wide == ZMM ? 2 : wide == YMM ? 1 : 0;
    if (a[0].general() && (code & 0xFFFF00) == 0x0F3800) code = code == 0x0F3878 ? 0x0F387A : code == 0x0F3879 ? 0x0F387B : 0x0F387C;
    int each = v.flags / M & 255 ? v.flags / M & 255 : wide;
    if (spread) each = v.flags & (EW | W) ? 8 : 4;
    evex(v.prefix, v.flags & (EW | W), length, code, r, extra, *m, mask, zero, each, after);
    return rest();
  }
  int length = v.flags & N && v.flags & M * 255 ? 0 : wide == YMM ? 1 : masks && v.flags & N ? 1 : 0;
  if (v.flags & R4) {           // the last register it reads is in the top of one more byte
    needs(4);
    bool fused = v.code >> 4 != 0x0F3A4;
    bool other = fused && a[1].kind != Operand::MEMORY;
    vex(v.prefix, other, length, code, to.number, a[2].number, other ? a[0] : a[1], 1);
    return byte((other ? a[1] : a[0]).number << 4);
  }
  if (n == 3 && !(v.flags & N)) wrong("too many operands");
  if (!store && v.store && m->kind == Operand::REGISTER && m->number > 7 && r < 8) {     // storing says the same, and is shorter
    vex(v.prefix, false, length, v.store, m->number, extra, to, after);
    return rest();
  }
  vex(v.prefix, v.flags & W, length, code, r, extra, *m, after);
  rest();
}

// Those between vector registers and the others: true if this was one
inline bool between(Text name) {
  bool avx = name[0] == 'v';
  Text s = avx ? name.from(1) : name;
  auto either = [&](int prefix, bool wide, int code, int r, const Operand &m, int extra = 0, int each = 1) {
    if (!avx) return encode(prefix, wide ? QUAD : 0, code, r, m);
    if (r > 15 || (m.vector() && m.number > 15) || extra > 15) return evex(prefix, wide, 0, code, r, extra, m, 0, false, each, 0);
    vex(prefix, wide, 0, code, r, extra, m, 0);
  };
  if (s == "movd" || s == "movq") {
    needs(2);
    bool q = s == "movq";
    if (!o[0].vector() && !o[1].vector()) return false;
    if (o[1].vector() && !o[0].vector() && !(q && o[0].kind == Operand::MEMORY)) either(0x66, q || o[0].is(QUAD), 0x0F6E, o[1].number, o[0], 0, q ? 8 : 4);
    else if (!o[1].vector() && !(q && o[1].kind == Operand::MEMORY)) either(0x66, q || o[1].is(QUAD), 0x0F7E, o[0].number, o[1], 0, q ? 8 : 4);
    else if (o[1].vector()) {
      if (avx && o[0].is(XMM) && o[0].number > 7 && o[0].number < 16 && o[1].number < 8) either(0x66, false, 0x0FD6, o[0].number, o[1]);
      else either(0xF3, avx && (o[1].number > 15 || o[0].number > 15), 0x0F7E, o[1].number, o[0], 0, 8);
    }
    else if (o[0].number > 15) either(0x66, true, 0x0F7E, o[0].number, o[1], 0, 8);
    else either(0x66, false, 0x0FD6, o[0].number, o[1]);
    return true;
  }
  bool single = s.starts("cvtsi2ss");
  if (single || s.starts("cvtsi2sd")) {
    int size = s[8] == 'q' ? QUAD : s[8] == 'l' ? LONG : o[0].kind == Operand::REGISTER ? o[0].size : LONG;
    either(single ? 0xF3 : 0xF2, size == QUAD, 0x0F2A, o[count - 1].number, o[0], count == 3 ? o[1].number : 0);
    return true;
  }
  constexpr Text back[] = {"cvttss2si", "cvttsd2si", "cvtss2si", "cvtsd2si"};
  for (Text t : back)
    if (s.starts(t)) {
      needs(2);
      either(t.ends("ss2si") ? 0xF3 : 0xF2, o[1].size == QUAD, t[3] == 't' ? 0x0F2C : 0x0F2D, o[1].number, o[0]);
      return true;
    }
  if (s == "ldmxcsr" || s == "stmxcsr") {
    if (!avx) return false;
    vex(0, false, 0, 0x0FAE, s[0] == 'l' ? 2 : 3, 0, o[0], 0);
    return true;
  }
  if (name.starts("kmov") && name.size == 5) {
    needs(2);
    char c = name[4];
    bool general = o[0].general() || o[1].general();
    int prefix = c == 'b' ? 0x66 : c == 'w' ? 0 : c == 'd' ? general ? 0xF2 : 0x66 : general ? 0xF2 : 0;
    bool wide = general ? c == 'q' : c == 'q' || c == 'd';
    if (o[1].general()) vex(prefix, wide, 0, 0x0F93, o[1].number, 0, o[0], 0);
    else if (o[0].general()) vex(prefix, wide, 0, 0x0F92, o[1].number, 0, o[0], 0);
    else if (o[1].is(MASK)) vex(prefix, wide, 0, 0x0F90, o[1].number, 0, o[0], 0);
    else vex(prefix, wide, 0, 0x0F91, o[0].number, 0, o[1], 0);
    return true;
  }
  constexpr struct { const char *name; int code, which, by; } shifts[] = {
    {"psrldq", 0x0F73, 3}, {"pslldq", 0x0F73, 7}, {"psrlq", 0x0F73, 2, 0x0FD3}, {"psllq", 0x0F73, 6, 0x0FF3}, {"psrld", 0x0F72, 2, 0x0FD2}, {"psrad", 0x0F72, 4, 0x0FE2},
    {"pslld", 0x0F72, 6, 0x0FF2}, {"psrlw", 0x0F71, 2, 0x0FD1}, {"psraw", 0x0F71, 4, 0x0FE1}, {"psllw", 0x0F71, 6, 0x0FF1}};
  for (auto &t : shifts) {
    if (!(s == t.name)) continue;
    Operand &to = o[count - 1];
    int length = to.size == YMM;
    if (o[0].kind != Operand::IMMEDIATE) {
      if (avx) vex(0x66, false, length, t.by, to.number, o[1].number, o[0], 0);
      else encode(0x66, 0, t.by, to.number, o[0]);
      return true;
    }
    if (avx) vex(0x66, false, length, t.code, t.which, to.number, o[1], 1);
    else encode(0x66, 0, t.code, t.which, to, 1);
    put(o[0].v.add, 1);
    return true;
  }
  return false;
}

inline void scalar(const Row &i, int size) {
  Operand &from = o[0], &to = o[count ? count - 1 : 0];
  if (!size && count) {         // as large as its registers
    if (to.general()) size = to.size;
    else if (count > 1 && o[count - 2].general()) size = o[count - 2].size;
    if (size == HIGH) size = BYTE;
  }
  bool full = size > BYTE;
  int most = size > LONG ? LONG : size;
  if (from.kind == Operand::IMMEDIATE && from.plain() && count) {      // the same number, as it is once it is in
    if (size == BYTE) from.v.add = (signed char)from.v.add;
    if (size == WORD) from.v.add = (short)from.v.add;
    if (size == LONG) from.v.add = (int)from.v.add;
  }
  bool number = count && from.kind == Operand::IMMEDIATE;
  auto rax = [&](Operand &x) { return x.general() && x.number == 0; };
  auto alone = [&](int code) {   // with nothing but a register in its last bits, or none
    prefixes(nullptr, size, 0);
    if (int rex = (size == QUAD ? 0x48 : 0) | (to.number > 7 ? 0x41 : 0) | (to.is(BYTE) && to.number > 3 ? 0x40 : 0)) byte(rex);
    bytes_of(code | to.number & 7);
  };
  auto exact = [&](int s) { if (from.general() && (from.size == HIGH ? BYTE : from.size) != s) wrong("not that register"); };
  switch (i.kind) {
  case FIXED:
    if (count) wrong("no operands here");
    for (u8 p : pending) byte(p);
    return bytes_of(i.a);
  case PREFIX: return byte(i.a);
  case ALU:
    needs(2);
    if (number) {
      if (size == BYTE && rax(to)) { prefixes(nullptr, 0, 0); byte(i.a * 8 + 4); return immediate(from, 1); }
      if (size == BYTE) { encode(0, 0, 0x80, i.a, to, 1); return immediate(from, 1); }
      if (small(from)) { encode(0, size, 0x83, i.a, to, 1); return immediate(from, 1); }
      if (rax(to)) { prefixes(nullptr, size, 0); if (size == QUAD) byte(0x48); byte(i.a * 8 + 5); return immediate(from, most, size == QUAD); }
      encode(0, size, 0x81, i.a, to, most);
      return immediate(from, most, size == QUAD);
    }
    if (from.general()) return encode(0, size, i.a * 8 + full, from, to);
    return encode(0, size, i.a * 8 + 2 + full, to, from);
  case TEST:
    needs(2);
    if (number) {
      if (rax(to) && size) { prefixes(nullptr, size, 0); if (size == QUAD) byte(0x48); byte(0xA8 + full); }
      else encode(0, size, 0xF6 + full, 0, to, most);
      return immediate(from, most, size == QUAD);
    }
    if (from.general()) return encode(0, size, 0x84 + full, from, to);
    return encode(0, size, 0x84 + full, to, from);
  case MOVABS: size = QUAD; [[fallthrough]];
  case MOV:
    needs(2);
    if (from.is(SEGMENT)) return encode(0, to.kind == Operand::MEMORY ? 0 : size, 0x8C, from.number, to);
    if (to.is(SEGMENT)) return encode(0, 0, 0x8E, to.number, from);
    if (number) {
      bool fits = from.plain() ? from.v.add == (int)from.v.add : i.kind == MOV;
      if (to.general() && size == QUAD && (!fits || i.kind == MOVABS)) { alone(0xB8); return immediate(from, 8); }
      if (to.general() && size != QUAD) { alone(full ? 0xB8 : 0xB0); return immediate(from, size, false); }
      encode(0, size, 0xC6 + full, 0, to, most);
      return immediate(from, most, size == QUAD);
    }
    if (from.general()) return encode(0, size, 0x88 + full, from, to);
    return encode(0, size, 0x8A + full, to, from);
  case ONE: if (count == 2) needs(rax(to) ? 2 : 1); return encode(0, size, 0xF6 + full, i.a, from);
  case STEP: needs(1); return encode(0, size, 0xFE + full, i.a, to);
  case SHIFT:
    if (count == 1) return encode(0, size, 0xD0 + full, i.a, to);
    if (!number) return encode(0, size, 0xD2 + full, i.a, to);
    if (from.v.add == 1) return encode(0, size, 0xD0 + full, i.a, to);
    encode(0, size, 0xC0 + full, i.a, to, 1);
    return immediate(from, 1);
  case WIDEN: needs(2); exact(i.b); return encode(0, i.c, i.a, to, from);
  case LOAD: needs(2); return encode(i.a, size, i.b, to.number, from);
  case LEA: needs(2); return encode(0, size, 0x8D, to, from);
  case STORE_TOO: needs(2); return from.general() ? encode(i.a, size, i.c, from, to) : encode(i.a, size, i.b, to, from);
  case SETS: needs(1); return encode(0, 0, i.b, 0, to);
  case MEMORY: needs(1); return encode(i.a, i.d ? QUAD : i.b == 0x0FC7 && i.c > 5 || to.kind == Operand::REGISTER && size == QUAD ? size : 0, i.b, i.c, to);
  case IMUL:
    if (count == 1) return encode(0, size, 0xF6 + full, 5, to);
    if (!number) return encode(0, size, 0x0FAF, to, from);
    if (small(from)) { encode(0, size, 0x6B, to, o[1], 1); return immediate(from, 1); }
    encode(0, size, 0x69, to, o[1], most);
    return immediate(from, most, size == QUAD);
  case PUSH: case POP: {
    needs(1);
    bool push = i.kind == PUSH;
    if (number) { bool s = small(from); byte(s ? 0x6A : 0x68); return immediate(from, s ? 1 : 4); }
    if (to.is(SEGMENT)) return bytes_of(0x0FA0 + (to.number - 4) * 8 + !push);
    if (to.general()) { if (to.number > 7) byte(0x41); return byte((push ? 0x50 : 0x58) | to.number & 7); }
    return encode(0, 0, push ? 0xFF : 0x8F, push ? 6 : 0, to);
  }
  case CALL:
    if (i.a == 0xC3) {
      for (u8 p : pending) byte(p);
      if (!count) return byte(0xC3);
      byte(0xC2);
      return immediate(from, 2);
    }
    needs(1);
    if (from.v.ref == R_TLSDESC_CALL) { fix(R_TLSDESC_CALL, from.v, 0); from.v = {}; }     // only a mark: nothing is filled in
    if (from.star) return encode(0, 0, 0xFF, i.b, from);
    for (u8 p : pending) byte(p);
    if (i.a == 0xE9) return jump(-1, from.v);
    bytes_of(i.a);
    from.v.add -= 4;
    return fix(from.v.ref ? from.v.ref : R_PLT32, from.v, 4);
  case JUMP: needs(1); for (u8 p : pending) byte(p); return jump(i.b, from.v);
  case SHORT: needs(1); bytes_of(i.a); from.v.add -= 1; return fix(R_PC8, from.v, 1);
  case XCHG:
    needs(2);
    if (full && from.general() && to.general() && (rax(from) || rax(to))) { if (rax(to)) { Operand t = from; from = to; to = t; } return alone(0x90); }
    if (from.general()) return encode(0, size, 0x86 + full, from, to);
    return encode(0, size, 0x86 + full, to, from);
  case STORE: needs(2); return encode(0, size, i.a + full, from, to);
  case BIT:
    needs(2);
    if (!number) return encode(0, size, 0x0F83 + i.a * 8, from.number, to);
    encode(0, size, 0x0FBA, i.a, to, 1);
    return immediate(from, 1);
  case DOUBLE:
    if (count == 2) return encode(0, size, i.a + 1, from.number, to);
    needs(3);
    if (!number) return encode(0, size, i.a + 1, o[1].number, to);
    encode(0, size, i.a, o[1].number, to, 1);
    return immediate(from, 1);
  case SWAP: needs(1); return alone(0x0FC8);
  case NOP: if (!count) { for (u8 p : pending) byte(p); return byte(0x90); } return encode(0, size, 0x0F1F, 0, to);
  case CRC: { int s = from.general() ? from.size : size; return encode(0xF2, to.size == QUAD ? QUAD : s, 0x0F38F0 + (s > BYTE), to.number, from); }
  case WAITS:
    byte(0x9B);
    if (!count) return bytes_of(i.a);
    return encode(0, 0, i.a, i.b, to);
  case VEX_LOAD: needs(3); return vex(i.a, size == QUAD, 0, i.b, to.number, o[1].number, from, 0);
  case VEX_FIRST: needs(3); return vex(i.a, size == QUAD, 0, i.b, to.number, from.number, o[1], 0);
  case VEX_STEP: needs(2); return vex(0, size == QUAD, 0, 0x0F38F3, i.a, to.number, from, 0);
  case X87_MEMORY: needs(1); return encode(0, 0, i.a, i.b, to);
  case X87: case X87_TWO: {
    int code = i.a, st = 1;     // st(1), if nothing is said
    if (count) st = from.number;
    if (count == 2 && !st && to.number) { st = to.number; if (i.kind == X87_TWO) code = i.b; }
    return bytes_of(code + st);
  }
  case X87_STATUS:
    if (i.a) byte(0x9B);
    if (count && to.kind == Operand::MEMORY) return encode(0, 0, 0xDD, 7, to);
    return bytes_of(0xDFE0);
  default: wrong("no such kind");
  }
}

inline void instruction(Text name) {
  if (between(name)) return;
  auto as_vector = [&](Text n, bool avx) {
    Row *r = rows.find(n);
    if (!r || r->kind != VECTOR) return false;
    vector(more[r->a], avx, name);
    return true;
  };
  if (Row *r = rows.find(name)) {
    if (r->kind != VECTOR) return scalar(*r, 0);
    return vector(more[r->a], name[0] == 'v' || name[0] == 'k', name);
  }
  Text less = name.upto(name.size - 1);
  if (name[0] == 'v' && (as_vector(name.from(1), true) || as_vector(less.from(1), true))) return;
  char c = name[name.size - 1];
  int size = c == 'b' ? BYTE : c == 'w' ? WORD : c == 'l' ? LONG : c == 'q' ? QUAD : 0;
  Row *r = rows.find(less);
  if (!r || !size || r->kind == VECTOR) wrong("no such instruction");
  scalar(*r, r->kind == FIXED ? 0 : size);
}
