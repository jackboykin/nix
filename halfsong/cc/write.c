// Expressions to instructions, as text for as. A value ends up in rax, whole and
// extended to 64 bits as its type says; a real one in xmm0; a struct is its address.
// Every argument is on the stack, the first one lowest, 8 bytes or more for each.

// What is written goes to a buffer first: a static function is only kept if used.
enum { CODE = 90000000 };
char code[CODE];
long code_top;
char data[CODE];
long data_top;
long into_data;
long user;                      // the symbol being written, which uses others

long emit_letter(long c) {
  if (into_data) {
    if (data_top == CODE) wrong("too much data");
    data[data_top] = c;
    data_top = data_top + 1;
  } else {
    if (code_top == CODE) wrong("too much code");
    code[code_top] = c;
    code_top = code_top + 1;
  }
  return 0;
}

long emit_text(char *s, long n) {
  long i = 0;
  while (i < n) { emit_letter(s[i]); i = i + 1; }
  return 0;
}

long emit_number(long n) {
  char *d = "0123456789";
  if (n < 0) {
    emit_letter('-');
    if (n < -9) emit_number(-(n / 10));
    emit_letter(d[-(n % 10)]);
    return 0;
  }
  if (n > 9) emit_number(n / 10);
  return emit_letter(d[n % 10]);
}

long emit_symbol(long *s) {
  long *id = s[S_NAME];
  if (s[S_NUMBER]) {
    emit_text(".L", 2);
    return emit_number(s[S_NUMBER]);
  }
  return emit_text(id[N_TEXT], id[N_LENGTH]);
}

long use(long *s) {             // and remember who does
  long *u;
  long *by = user;
  if (by) {
    u = alloc(16);
    u[0] = by[S_USES];
    u[1] = s;
    by[S_USES] = u;
  } else s[S_SEEN] = 1;
  return s;
}

// %d a number, %s a text, %y a symbol
long emit(char *f, long a, long b) {
  while (f[0]) {
    if (f[0] == '%' && (f[1] == 'd' && f[2] != 'l' || f[1] == 's' || f[1] == 'y')) {
      if (f[1] == 'd') emit_number(a);
      else if (f[1] == 's') emit_text(a, length(a));
      else emit_symbol(use(a));
      a = b;
      f = f + 1;
    } else emit_letter(f[0]);
    f = f + 1;
  }
  return emit_letter('\n');
}

long emit_label(long n) { return emit(".L%d:", n, 0); }

// ---- places in memory

enum { IN_SYMBOL = 1, IN_FRAME, IN_RAX, IN_RCX };
long p_kind;
long p_symbol;
long p_offset;

long is_near(long v) { return v >= -0x80000000L && v < 0x80000000L; }

long value(long *n);

long is_place(long *n) {        // can it be reached without any work?
  if (is_op(n, GLOBAL)) { p_kind = IN_SYMBOL; p_symbol = n[E_MORE]; }
  else if (is_op(n, FRAME)) p_kind = IN_FRAME;
  else return 0;
  p_offset = n[E_VALUE];
  return 1;
}

long find_place(long *n) {      // may use rax
  long *r;
  if (is_place(n)) return 0;
  if (is_op(n, '+')) {
    r = n[E_RIGHT];
    if (is_value(r)) if (is_near(r[E_VALUE])) {
      value(n[E_LEFT]);
      p_kind = IN_RAX;
      p_offset = r[E_VALUE];
      return 0;
    }
  }
  value(n);
  p_kind = IN_RAX;
  p_offset = 0;
  return 0;
}

long emit_place(char *before, char *after) {
  emit_text(before, length(before));
  if (p_kind == IN_SYMBOL) {
    emit_symbol(use(p_symbol));
    if (p_offset > 0) emit_letter('+');
  }
  if (p_offset) emit_number(p_offset);
  if (p_kind == IN_FRAME) emit_text("(%rbp)", 6);
  if (p_kind == IN_RAX) emit_text("(%rax)", 6);
  if (p_kind == IN_RCX) emit_text("(%rcx)", 6);
  return emit(after, 0, 0);
}

long load(long *t, char *whole_to, char *half_to) {     // from the place, to a register
  long size = t[T_SIZE];
  if (t[T_KIND] == FLOAT) return emit_place("movss ", ",%xmm0");
  if (t[T_KIND] == DOUBLE) return emit_place("movsd ", ",%xmm0");
  if (size == 8) return emit_place("movq ", whole_to);
  if (t[T_UNSIGNED]) {
    if (size == 1) return emit_place("movzbl ", half_to);
    if (size == 2) return emit_place("movzwl ", half_to);
    return emit_place("movl ", half_to);
  }
  if (size == 1) return emit_place("movsbq ", whole_to);
  if (size == 2) return emit_place("movswq ", whole_to);
  return emit_place("movslq ", whole_to);
}

long store(long *t) {           // rax or xmm0 to the place
  if (t[T_KIND] == FLOAT) return emit_place("movss %xmm0,", "");
  if (t[T_KIND] == DOUBLE) return emit_place("movsd %xmm0,", "");
  if (t[T_SIZE] == 1) return emit_place("movb %al,", "");
  if (t[T_SIZE] == 2) return emit_place("movw %ax,", "");
  if (t[T_SIZE] == 4) return emit_place("movl %eax,", "");
  return emit_place("movq %rax,", "");
}

long copy_struct(long size) {   // from rax to the address in rcx; keeps neither
  long i = 0;
  if (size > 128) {
    emit("movq %rax,%rsi", 0, 0);
    emit("movq %rcx,%rdi", 0, 0);
    emit("movl $%d,%ecx", size, 0);
    return emit("rep movsb", 0, 0);
  }
  while (size - i >= 8) {
    emit("movq %d(%rax),%rdx", i, 0);
    emit("movq %rdx,%d(%rcx)", i, 0);
    i = i + 8;
  }
  if (size - i >= 4) {
    emit("movl %d(%rax),%edx", i, 0);
    emit("movl %edx,%d(%rcx)", i, 0);
    i = i + 4;
  }
  while (size > i) {
    emit("movb %d(%rax),%dl", i, 0);
    emit("movb %dl,%d(%rcx)", i, 0);
    i = i + 1;
  }
  return 0;
}

// ---- values

long extend(long *t) {          // eax to all of rax
  if (t[T_SIZE] == 4 && !t[T_UNSIGNED]) emit("cltq", 0, 0);
  return 0;
}

long is_simple(long *n) {       // can it go to rcx without touching rax?
  long *t = n[E_TYPE];
  if (is_real(t)) return 0;
  if (is_value(n)) return 1;
  if (is_op(n, AT)) if (t[T_KIND] != STRUCT) return is_place(n[E_LEFT]);
  return 0;
}

long simple(long *n) {
  if (is_value(n)) {
    if (is_near(n[E_VALUE])) return emit("movq $%d,%rcx", n[E_VALUE], 0);
    return emit("movabsq $%d,%rcx", n[E_VALUE], 0);
  }
  is_place(n[E_LEFT]);
  return load(n[E_TYPE], ",%rcx", ",%ecx");
}

long push() { return emit("pushq %rax", 0, 0); }

long push_real() {
  emit("subq $8,%rsp", 0, 0);
  return emit("movsd %xmm0,(%rsp)", 0, 0);
}

long pop_real() {
  emit("movsd (%rsp),%xmm1", 0, 0);
  return emit("addq $8,%rsp", 0, 0);
}

long both(long a, long b) {     // a to rax, b to rcx
  if (is_simple(b)) { value(a); return simple(b); }
  value(b);
  push();
  value(a);
  return emit("popq %rcx", 0, 0);
}

long both_real(long a, long b) {
  value(b);
  push_real();
  value(a);
  return pop_real();
}

long operate(long *n) {         // two whole numbers
  long op = n[E_OP];
  long *t = n[E_TYPE];
  char *q = "l %ecx,%eax";
  if (t[T_SIZE] == 8) q = "q %rcx,%rax";
  both(n[E_LEFT], n[E_RIGHT]);
  if (op == '+') emit("add%s", q, 0);
  else if (op == '-') emit("sub%s", q, 0);
  else if (op == '*') emit("imul%s", q, 0);
  else if (op == '&') emit("and%s", q, 0);
  else if (op == '|') emit("or%s", q, 0);
  else if (op == '^') emit("xor%s", q, 0);
  else if (op == SHL || op == SHR) {
    q = "l %cl,%eax";
    if (t[T_SIZE] == 8) q = "q %cl,%rax";
    if (op == SHL) emit("sal%s", q, 0);
    else if (t[T_UNSIGNED]) emit("shr%s", q, 0);
    else emit("sar%s", q, 0);
  }
  else {
    if (t[T_UNSIGNED]) {
      emit("xorl %edx,%edx", 0, 0);
      if (t[T_SIZE] == 8) emit("divq %rcx", 0, 0); else emit("divl %ecx", 0, 0);
    }
    else if (t[T_SIZE] == 8) { emit("cqto", 0, 0); emit("idivq %rcx", 0, 0); }
    else { emit("cltd", 0, 0); emit("idivl %ecx", 0, 0); }
    if (op == '%') emit("movq %rdx,%rax", 0, 0);
  }
  return extend(t);
}

long operate_real(long *n) {
  long op = n[E_OP];
  long *t = n[E_TYPE];
  char *d = "d %xmm1,%xmm0";
  if (t[T_KIND] == FLOAT) d = "s %xmm1,%xmm0";
  both_real(n[E_LEFT], n[E_RIGHT]);
  if (op == '+') return emit("adds%s", d, 0);
  if (op == '-') return emit("subs%s", d, 0);
  if (op == '*') return emit("muls%s", d, 0);
  return emit("divs%s", d, 0);
}

// Compares; the answer is the condition to jump or set on
long compare(long *n) {
  long op = n[E_OP];
  long *a = n[E_LEFT];
  long *t = a[E_TYPE];
  both(a, n[E_RIGHT]);
  if (t[T_SIZE] == 8) emit("cmpq %rcx,%rax", 0, 0); else emit("cmpl %ecx,%eax", 0, 0);
  if (op == EQ) return "e";
  if (op == NE) return "ne";
  if (t[T_UNSIGNED]) {
    if (op == '<') return "b";
    if (op == LE) return "be";
    if (op == '>') return "a";
    return "ae";
  }
  if (op == '<') return "l";
  if (op == LE) return "le";
  if (op == '>') return "g";
  return "ge";
}

long compare_real(long *n) {    // to rax: false whenever one is not a number, but for !=
  long op = n[E_OP];
  long *a = n[E_LEFT];
  long *t = a[E_TYPE];
  if (op == '<' || op == LE) both_real(n[E_RIGHT], a); else both_real(a, n[E_RIGHT]);
  if (t[T_KIND] == FLOAT) emit("ucomiss %xmm1,%xmm0", 0, 0); else emit("ucomisd %xmm1,%xmm0", 0, 0);
  if (op == EQ) {
    emit("setnp %cl", 0, 0);
    emit("sete %al", 0, 0);
    emit("andb %cl,%al", 0, 0);
  } else if (op == NE) {
    emit("setp %cl", 0, 0);
    emit("setne %al", 0, 0);
    emit("orb %cl,%al", 0, 0);
  } else if (op == '<' || op == '>') emit("seta %al", 0, 0);
  else emit("setae %al", 0, 0);
  return emit("movzbl %al,%eax", 0, 0);
}

long opposite(char *c) {
  if (c[0] == 'n') return c + 1;
  if (c[0] == 'e') return "ne";
  if (c[1] == 'e') {
    if (c[0] == 'b') return "a";
    if (c[0] == 'a') return "b";
    if (c[0] == 'l') return "g";
    return "l";
  }
  if (c[0] == 'b') return "ae";
  if (c[0] == 'a') return "be";
  if (c[0] == 'l') return "ge";
  return "le";
}

long branch(long *n, long yes, long to) {       // jumps if it is true, or if it is not
  long op;
  long *a;
  char *c;
  long k;
  n = decay(n);
  op = n[E_OP];
  k = truth(n);
  if (k < 2) {
    if (k == yes) emit("jmp .L%d", to, 0);
    return 0;
  }
  if (op == NOT) return branch(n[E_LEFT], !yes, to);
  if (op == AND || op == OR) {
    if ((op == OR) == yes) {
      branch(n[E_LEFT], yes, to);
      return branch(n[E_RIGHT], yes, to);
    }
    k = new_number();
    branch(n[E_LEFT], !yes, k);
    branch(n[E_RIGHT], yes, to);
    return emit_label(k);
  }
  if (is_compare(op)) {
    a = n[E_LEFT];
    if (!is_real(a[E_TYPE])) {
      c = compare(n);
      if (!yes) c = opposite(c);
      return emit("j%s .L%d", c, to);
    }
  }
  if (is_real(n[E_TYPE])) n = binary(NE, n, convert(number(0, t_int), n[E_TYPE]));
  value(n);
  emit("testq %rax,%rax", 0, 0);
  if (yes) return emit("jne .L%d", to, 0);
  return emit("je .L%d", to, 0);
}

long cast(long *n) {
  long *a = n[E_LEFT];
  long *t = n[E_TYPE];
  long *from = a[E_TYPE];
  long k;
  value(a);
  if (t[T_KIND] == VOID) return 0;
  if (is_real(from)) {
    if (t[T_KIND] == from[T_KIND]) return 0;
    if (t[T_KIND] == DOUBLE) return emit("cvtss2sd %xmm0,%xmm0", 0, 0);
    if (t[T_KIND] == FLOAT) return emit("cvtsd2ss %xmm0,%xmm0", 0, 0);
    if (from[T_KIND] == FLOAT) emit("cvtss2sd %xmm0,%xmm0", 0, 0);
    if (t[T_SIZE] == 8 && t[T_UNSIGNED]) {      // over half of the range: less 2^63, and back
      k = new_number();
      emit("cvttsd2siq %xmm0,%rax", 0, 0);
      emit("testq %rax,%rax", 0, 0);
      emit("jns .L%d", k, 0);
      emit("movabsq $%d,%rcx", 0x43EL << 52, 0);
      emit("movq %rcx,%xmm1", 0, 0);
      emit("subsd %xmm1,%xmm0", 0, 0);
      emit("cvttsd2siq %xmm0,%rax", 0, 0);
      emit("btcq $63,%rax", 0, 0);
      return emit_label(k);
    }
    emit("cvttsd2siq %xmm0,%rax", 0, 0);
  }
  else if (is_real(t)) {
    if (from[T_SIZE] == 8 && from[T_UNSIGNED]) {        // halved, its last bit kept, and doubled
      k = new_number();
      emit("xorl %ecx,%ecx", 0, 0);
      emit("testq %rax,%rax", 0, 0);
      emit("jns .L%d", k, 0);
      emit("movq %rax,%rdx", 0, 0);
      emit("andl $1,%edx", 0, 0);
      emit("shrq $1,%rax", 0, 0);
      emit("orq %rdx,%rax", 0, 0);
      emit("movl $1,%ecx", 0, 0);
      emit_label(k);
      if (t[T_KIND] == FLOAT) emit("cvtsi2ssq %rax,%xmm0", 0, 0); else emit("cvtsi2sdq %rax,%xmm0", 0, 0);
      k = new_number();
      emit("testl %ecx,%ecx", 0, 0);
      emit("je .L%d", k, 0);
      if (t[T_KIND] == FLOAT) emit("addss %xmm0,%xmm0", 0, 0); else emit("addsd %xmm0,%xmm0", 0, 0);
      return emit_label(k);
    }
    if (t[T_KIND] == FLOAT) return emit("cvtsi2ssq %rax,%xmm0", 0, 0);
    return emit("cvtsi2sdq %rax,%xmm0", 0, 0);
  }
  else if (t[T_SIZE] > from[T_SIZE] || t[T_SIZE] == from[T_SIZE] && t[T_UNSIGNED] == from[T_UNSIGNED]) {
    if (t[T_SIZE] == 8 || !t[T_UNSIGNED] || from[T_UNSIGNED]) return 0;
  }
  if (t[T_SIZE] == 8) return 0;
  if (t[T_UNSIGNED]) {
    if (t[T_SIZE] == 1) return emit("movzbl %al,%eax", 0, 0);
    if (t[T_SIZE] == 2) return emit("movzwl %ax,%eax", 0, 0);
    return emit("movl %eax,%eax", 0, 0);
  }
  if (t[T_SIZE] == 1) return emit("movsbq %al,%rax", 0, 0);
  if (t[T_SIZE] == 2) return emit("movswq %ax,%rax", 0, 0);
  return emit("cltq", 0, 0);
}

long cut(long *f, long *t) {    // the bits of a member, out of rax
  long up = 64 - f[F_WIDTH] - f[F_BIT];
  if (up) emit("salq $%d,%rax", up, 0);
  up = 64 - f[F_WIDTH];
  if (up == 0) return 0;
  if (t[T_UNSIGNED]) return emit("shrq $%d,%rax", up, 0);
  return emit("sarq $%d,%rax", up, 0);
}

long assignment_code(long *n) {
  long *to = n[E_LEFT];
  long *from = n[E_RIGHT];
  long *t = to[E_TYPE];
  long *place = to[E_LEFT];
  long *f = to[E_VALUE];
  long mask;
  if (is_op(to, BITS)) {
    value(from);
    push();
    find_place(place);
    if (p_kind == IN_RAX) { emit("movq %rax,%rcx", 0, 0); p_kind = IN_RCX; }
    load(t, ",%rax", ",%eax");
    mask = shift_down(-1L, 64 - f[F_WIDTH]);
    emit("movabsq $%d,%rdx", ~(mask << f[F_BIT]), 0);
    emit("andq %rdx,%rax", 0, 0);
    emit("movq (%rsp),%rdx", 0, 0);
    emit("movabsq $%d,%rsi", mask, 0);
    emit("andq %rsi,%rdx", 0, 0);
    if (f[F_BIT]) emit("salq $%d,%rdx", f[F_BIT], 0);
    emit("orq %rdx,%rax", 0, 0);
    store(t);
    emit("popq %rax", 0, 0);
    if (f[F_WIDTH] == 64) return 0;
    emit("salq $%d,%rax", 64 - f[F_WIDTH], 0);
    if (t[T_UNSIGNED]) return emit("shrq $%d,%rax", 64 - f[F_WIDTH], 0);
    return emit("sarq $%d,%rax", 64 - f[F_WIDTH], 0);
  }
  if (t[T_KIND] == STRUCT) {
    value(from);
    push();
    value(place);
    emit("movq %rax,%rcx", 0, 0);
    emit("popq %rax", 0, 0);
    push();
    copy_struct(t[T_SIZE]);
    return emit("popq %rax", 0, 0);
  }
  if (is_place(place)) {
    value(from);
    is_place(place);
    return store(t);
  }
  if (is_real(t)) {
    value(from);
    push_real();
    value(place);
    emit("movq %rax,%rcx", 0, 0);
    pop_real();
    emit("movapd %xmm1,%xmm0", 0, 0);
    p_offset = 0;
  } else {
    value(from);
    push();
    find_place(place);
    emit("movq %rax,%rcx", 0, 0);
    emit("popq %rax", 0, 0);
  }
  p_kind = IN_RCX;
  return store(t);
}

long call(long *n) {
  long *f = n[E_LEFT];
  long *a = n[E_RIGHT];
  long *t = n[E_TYPE];
  long *e;
  long *u;
  long bytes = 0;
  long size;
  while (a) {
    e = a[E_LEFT];
    u = e[E_TYPE];
    if (u[T_KIND] == STRUCT) {
      size = u[T_SIZE] + 7 & -8;
      value(e);
      emit("subq $%d,%rsp", size, 0);
      emit("movq %rsp,%rcx", 0, 0);
      copy_struct(u[T_SIZE]);
      bytes = bytes + size;
    } else {
      value(e);
      if (is_real(u)) push_real(); else push();
      bytes = bytes + 8;
    }
    a = a[E_RIGHT];
  }
  if (t[T_KIND] == STRUCT) {    // where to leave it is one more argument
    emit("leaq %d(%rbp),%rax", n[E_VALUE], 0);
    push();
    bytes = bytes + 8;
  }
  if (is_op(f, GLOBAL)) emit("call %y", f[E_MORE], 0);
  else {
    value(f);
    emit("call *%rax", 0, 0);
  }
  if (bytes) emit("addq $%d,%rsp", bytes, 0);
  return 0;
}

long value(long *n) {
  long op = n[E_OP];
  long *t = n[E_TYPE];
  long k;
  long l;
  long *a;
  if (op == VALUE) {
    k = n[E_VALUE];
    if (k == 0) return emit("xorl %eax,%eax", 0, 0);
    if (is_near(k)) return emit("movq $%d,%rax", k, 0);
    return emit("movabsq $%d,%rax", k, 0);
  }
  if (op == REAL) {
    k = n[E_VALUE];
    if (t[T_KIND] == FLOAT) k = single_from_real(k);
    emit("movabsq $%d,%rax", k, 0);
    return emit("movq %rax,%xmm0", 0, 0);
  }
  if (op == GLOBAL) { is_place(n); return emit_place("movq $", ",%rax"); }
  if (op == FRAME) { is_place(n); return emit_place("leaq ", ",%rax"); }
  if (op == AT) {
    if (t[T_KIND] == STRUCT || t[T_KIND] == ARRAY || t[T_KIND] == FUNCTION) return value(n[E_LEFT]);
    if (t[T_KIND] == VOID) return value(n[E_LEFT]);
    find_place(n[E_LEFT]);
    return load(t, ",%rax", ",%eax");
  }
  if (op == BITS) {
    find_place(n[E_LEFT]);
    load(t, ",%rax", ",%eax");
    return cut(n[E_VALUE], t);
  }
  if (op == CAST) return cast(n);
  if (op == ASSIGN) return assignment_code(n);
  if (op == CALL) return call(n);
  if (op == ',') { value(n[E_LEFT]); return value(n[E_RIGHT]); }
  if (op == NEGATE) {
    value(n[E_LEFT]);
    if (is_real(t)) {
      emit("movq %xmm0,%rax", 0, 0);
      if (t[T_KIND] == FLOAT) emit("btcq $31,%rax", 0, 0); else emit("btcq $63,%rax", 0, 0);
      return emit("movq %rax,%xmm0", 0, 0);
    }
    if (t[T_SIZE] == 8) return emit("negq %rax", 0, 0);
    emit("negl %eax", 0, 0);
    return extend(t);
  }
  if (op == FLIP) {
    value(n[E_LEFT]);
    if (t[T_SIZE] == 8) return emit("notq %rax", 0, 0);
    emit("notl %eax", 0, 0);
    return extend(t);
  }
  if (op == CHOOSE) {
    k = new_number();
    l = new_number();
    branch(n[E_LEFT], 0, k);
    value(n[E_RIGHT]);
    emit("jmp .L%d", l, 0);
    emit_label(k);
    value(n[E_MORE]);
    return emit_label(l);
  }
  if (op == NOT || op == AND || op == OR) {
    k = new_number();
    l = new_number();
    branch(n, 0, k);
    emit("movl $1,%eax", 0, 0);
    emit("jmp .L%d", l, 0);
    emit_label(k);
    emit("xorl %eax,%eax", 0, 0);
    return emit_label(l);
  }
  if (is_compare(op)) {
    a = n[E_LEFT];
    if (is_real(a[E_TYPE])) return compare_real(n);
    emit("set%s %al", compare(n), 0);
    return emit("movzbl %al,%eax", 0, 0);
  }
  if (is_real(t)) return operate_real(n);
  return operate(n);
}
