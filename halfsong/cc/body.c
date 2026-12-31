// First values, statements, and whole declarations

long is_struct(long *t) { return t[T_KIND] == STRUCT; }

// ---- first values
// Something static is filled in here, byte by byte; a local is given a list of
// assignments, as its size may not be known before the end.

enum { IMAGE = 60000000 };
char image[IMAGE];
long i_base;                    // where the one at hand starts: one may need another
long i_extent;                  // how far it was filled
long filled;                    // symbols whose address goes in: next, offset, symbol, how far on

long i_static;
long i_node;                    // an expression read already
long i_list;                    // the assignments: next, offset, type, member, value
long i_last;

long static_value(long type, long offset, long *f, long *n) {
  long *t = type;
  long v;
  long i = 0;
  long *r;
  long mask;
  n = convert(n, t);
  while (is_op(n, CAST)) {      // the address of something, as a number of the same size
    t = n[E_TYPE];
    if (t[T_SIZE] != 8) break;
    n = n[E_LEFT];
  }
  t = type;
  if (offset + t[T_SIZE] > i_extent) i_extent = offset + t[T_SIZE];
  if (i_base + i_extent > IMAGE) wrong("too much data");
  if (is_op(n, GLOBAL) && t[T_SIZE] == 8) {
    r = alloc(32);
    r[0] = filled;
    r[1] = offset;
    r[2] = n[E_MORE];
    r[3] = n[E_VALUE];
    filled = r;
    return 0;
  }
  offset = offset + i_base;
  if (!is_value(n) && !is_op(n, REAL)) wrong("this must be a constant");
  v = n[E_VALUE];
  if (t[T_KIND] == FLOAT) v = single_from_real(v);
  if (f) if (f[F_WIDTH]) {
    mask = shift_down(-1L, 64 - f[F_WIDTH]);
    v = (v & mask) << f[F_BIT];
    while (i < t[T_SIZE]) {
      image[offset + i] = image[offset + i] | shift_down(v, i * 8) & 255;
      i = i + 1;
    }
    return 0;
  }
  while (i < t[T_SIZE]) {
    image[offset + i] = shift_down(v, i * 8) & 255;
    i = i + 1;
  }
  return 0;
}

long first_value(long type, long offset, long f, long n) {
  long *r;
  long *l;
  if (i_static) return static_value(type, offset, f, n);
  r = alloc(40);
  r[1] = offset;
  r[2] = type;
  r[3] = f;
  r[4] = n;
  l = i_last;
  if (l) l[0] = r; else i_list = r;
  i_last = r;
  return 0;
}

long first_values(long *t, long offset, long f);

long first_string(long *t, long offset) {       // into an array of char
  long i = 0;
  long n;
  read_string();
  n = letters_count + 1;
  if (t[T_COUNT] >= 0) if (n > t[T_COUNT]) n = t[T_COUNT];
  while (i < n) {
    if (letters[i]) first_value(t[T_BASE], offset + i, 0, number(letters[i], t_int));
    i = i + 1;
  }
  return letters_count + 1;
}

// The elements of an array, or members of a struct; without braces they are only as
// many as there are places. Returns how many elements an array needs.
long first_list(long *t, long offset, long braces) {
  long *f = t[T_FIELDS];
  long *base = t[T_BASE];
  long i = 0;
  long most = 0;
  long name;
  while (1) {
    if (braces && tok == '}') break;
    if (tok == '.' || tok == '[') {
      if (t[T_KIND] == ARRAY) {
        expect('[');
        i = constant();
        expect(']');
      } else {
        expect('.');
        f = find_member(t, val);
        if (!f) wrong("no such member");
        next();
      }
      if (tok != '.' && tok != '[') expect('=');
    }
    if (t[T_KIND] == ARRAY) {
      if (t[T_COUNT] >= 0 && i >= t[T_COUNT]) wrong("too many first values");
      if (tok == '.' || tok == '[') first_list(base, offset + i * base[T_SIZE], 0);
      else first_values(base, offset + i * base[T_SIZE], 0);
      i = i + 1;
      if (i > most) most = i;
    } else {
      while (f) { if (f[F_NAME]) break; name = f[F_TYPE]; if (is_struct(name)) break; f = f[F_NEXT]; }
      if (!f) wrong("too many first values");
      first_values(f[F_TYPE], offset + f[F_OFFSET], f);
      f = f[F_NEXT];
      if (t[T_UNION]) f = 0;
    }
    if (tok != ',') break;
    if (!braces) if (t[T_KIND] == ARRAY && i == t[T_COUNT] || t[T_KIND] == STRUCT && !f) break;
    next();
    if (!braces && (tok == '}' || tok == '.' || tok == '[')) { give_back(',', 0); break; }
  }
  if (braces) expect('}');
  return most;
}

long first_values(long *t, long offset, long f) {
  long *n;
  long *u;
  long kind = t[T_KIND];
  if (tok == '{' && !i_node) {
    next();
    if (kind == ARRAY || kind == STRUCT) {
      if (kind == ARRAY && tok == STRING) {
        u = t[T_BASE];
        if (u[T_SIZE] == 1) { n = first_string(t, offset); accept(','); expect('}'); return n; }
      }
      return first_list(t, offset, 1);
    }
    first_values(t, offset, f);
    accept(',');
    return expect('}');
  }
  if (kind == ARRAY) {
    if (tok == STRING && !i_node) {
      u = t[T_BASE];
      if (u[T_SIZE] == 1) return first_string(t, offset);
    }
    return first_list(t, offset, 0);
  }
  if (!i_node) i_node = assignment();
  if (kind == STRUCT) {
    n = i_node;
    u = n[E_TYPE];
    if (u[T_KIND] != STRUCT) return first_list(t, offset, 0);
  }
  n = i_node;
  i_node = 0;
  return first_value(t, offset, f, n);
}

long first_type(long *t, long count) {  // the type, now that its size is known
  if (t[T_KIND] == ARRAY && t[T_COUNT] < 0) return array_of(t[T_BASE], count);
  return t;
}

// The rest of a definition of something static, from after its '='
long static_values(long *s) {
  long *t = s[S_TYPE];
  long kept_filled = filled;
  long kept_extent = i_extent;
  long kept_static = i_static;
  char *image_at;
  long kept_user = user;
  long kept = into_data;
  long i = 0;
  long n;
  long *r;
  long v;
  long *u;
  user = s;
  filled = 0;
  i_static = 1;
  i_extent = 0;
  n = first_values(t, 0, 0);
  t = first_type(t, n);
  s[S_TYPE] = t;
  n = t[T_SIZE];
  if (i_extent > n) n = i_extent;       // its last member had no size
  image_at = image + i_base;
  into_data = 1;
  s[S_BUFFER] = 1;
  s[S_START] = data_top;
  emit(".data", 0, 0);
  if (!s[S_STATIC]) emit(".globl %y", s, 0);
  emit(".balign %d", t[T_ALIGN], 0);
  emit_symbol(s);
  emit(":", 0, 0);
  // the addresses came in order, most of the time: turn the list around
  v = 0;
  while (filled) { r = filled; filled = r[0]; r[0] = v; v = r; }
  filled = v;
  while (i < n) {
    r = filled;
    if (r) if (r[1] < i) wrong("an address was set twice");
    if (r) if (r[1] == i) {
      emit_text(".quad ", 6);
      emit_symbol(use(r[2]));
      if (r[3] > 0) emit_letter('+');
      if (r[3]) emit_number(r[3]);
      emit_letter('\n');
      filled = r[0];
      i = i + 8;
      continue;
    }
    v = i;
    while (i < n && !image_at[i]) { if (r) if (r[1] == i) break; i = i + 1; }
    if (i > v) { emit(".zero %d", i - v, 0); continue; }
    emit_text(".byte ", 6);
    while (1) {
      emit_number(image_at[i]);
      image_at[i] = 0;
      i = i + 1;
      if (i == n) break;
      if (!image_at[i] || i - v == 32) break;
      if (r) if (r[1] == i) break;
      emit_letter(',');
    }
    emit_letter('\n');
  }
  if (n == 0) emit(".zero 0", 0, 0);
  s[S_END] = data_top;
  s[S_DEFINED] = 1;
  into_data = kept;
  user = kept_user;
  filled = kept_filled;
  i_extent = kept_extent;
  i_static = kept_static;
  return 0;
}

long clear(long offset, long size) {    // a local
  long i = 0;
  if (size > 128) {
    emit("leaq %d(%rbp),%rdi", offset, 0);
    emit("movl $%d,%ecx", size, 0);
    emit("xorl %eax,%eax", 0, 0);
    return emit("rep stosb", 0, 0);
  }
  emit("xorl %eax,%eax", 0, 0);
  while (size - i >= 8) { emit("movq %rax,%d(%rbp)", offset + i, 0); i = i + 8; }
  while (size > i) { emit("movb %al,%d(%rbp)", offset + i, 0); i = i + 1; }
  return 0;
}

// Reads what a local starts as; gives its place on the frame
long local_values(long *t, long s_wanted) {
  long *s = s_wanted;
  long *r;
  long *f;
  long n;
  long kept_list = i_list;
  long kept_last = i_last;
  long listed = tok == '{' || t[T_KIND] == ARRAY;
  long place;
  long *to;
  if (t[T_SIZE] && s) s[S_VALUE] = new_local(t[T_SIZE], t[T_ALIGN]);
  i_list = 0;
  i_last = 0;
  i_static = 0;
  n = first_values(t, 0, 0);
  t = first_type(t, n);
  if (s) s[S_TYPE] = t;
  if (s && s[S_VALUE]) place = s[S_VALUE]; else place = new_local(t[T_SIZE], t[T_ALIGN]);
  if (listed) clear(place, t[T_SIZE]);
  r = i_list;
  while (r) {
    f = r[3];
    to = 0;
    if (f) if (f[F_WIDTH]) to = node(BITS, r[2], node(FRAME, pointer_to(r[2]), 0, 0, place + r[1]), 0, f);
    if (!to) to = at(node(FRAME, pointer_to(r[2]), 0, 0, place + r[1]), r[2]);
    value(assign(to, r[4]));
    r = r[0];
  }
  i_list = kept_list;
  i_last = kept_last;
  if (s) s[S_VALUE] = place;
  return at(node(FRAME, pointer_to(t), 0, 0, place), t);
}

long literal(long t) {          // (type){ ... }
  long *s;
  if (user && !i_static) return local_values(t, 0);
  s = new_object(0, t);
  i_base = i_base + 2000000;
  static_values(s);
  i_base = i_base - 2000000;
  return symbol_node(s);
}

// ---- statements

long f_result;                  // the type the function returns
long f_place;                   // where the caller wants it, if it is a struct
long s_break;
long s_continue;

enum { CASES = 200000 };
long case_low[CASES];           // of the switches we are in
long case_high[CASES];
long case_label[CASES];
long case_top;
long s_switch;                  // the type it is over; 0 outside of any
long s_default;

long statement();
long declaration();

long f_labels;                  // of the function, whatever block they are in

long label_of(long *id) {
  long *s = id[N_LABEL];
  if (!s) {
    s = alloc(S_BYTES);
    s[S_NAME] = id;
    s[S_NUMBER] = new_number();
    s[S_NEXT] = f_labels;
    f_labels = s;
    id[N_LABEL] = s;
  }
  return s[S_NUMBER];
}

long forget_labels() {
  long *s;
  long *id;
  while (f_labels) {
    s = f_labels;
    id = s[S_NAME];
    id[N_LABEL] = 0;
    f_labels = s[S_NEXT];
  }
  return 0;
}

long swap_cases(long a, long b) {
  long v = case_low[a]; case_low[a] = case_low[b]; case_low[b] = v;
  v = case_high[a]; case_high[a] = case_high[b]; case_high[b] = v;
  v = case_label[a]; case_label[a] = case_label[b]; case_label[b] = v;
  return 0;
}

long sort_cases(long from, long to) {   // from first to last, not past it
  long i = from;
  long j = to;
  long middle = case_low[(from + to) / 2];
  if (from >= to) return 0;
  while (i <= j) {
    while (case_low[i] < middle) i = i + 1;
    while (case_low[j] > middle) j = j - 1;
    if (i <= j) { swap_cases(i, j); i = i + 1; j = j - 1; }
  }
  sort_cases(from, j);
  return sort_cases(i, to);
}

long compare_case(long v) {
  if (is_near(v)) return emit("cmpq $%d,%rax", v, 0);
  emit("movabsq $%d,%rcx", v, 0);
  return emit("cmpq %rcx,%rax", 0, 0);
}

long find_case(long from, long to, long otherwise) {    // among the sorted, by halves
  long i;
  long k;
  if (to - from > 4) {
    i = (from + to) / 2;
    k = new_number();
    compare_case(case_low[i]);
    emit("jge .L%d", k, 0);
    find_case(from, i, otherwise);
    emit_label(k);
    return find_case(i, to, otherwise);
  }
  while (from < to) {
    compare_case(case_low[from]);
    if (case_low[from] == case_high[from]) emit("je .L%d", case_label[from], 0);
    else {
      k = new_number();
      emit("jl .L%d", k, 0);
      compare_case(case_high[from]);
      emit("jle .L%d", case_label[from], 0);
      emit_label(k);
    }
    from = from + 1;
  }
  return emit("jmp .L%d", otherwise, 0);
}

long switch_statement() {
  long kept = s_switch;
  long kept_default = s_default;
  long kept_break = s_break;
  long base = case_top;
  long find = new_number();
  long *n;
  expect('(');
  n = promote(expression());
  expect(')');
  value(n);
  s_switch = n[E_TYPE];
  s_default = 0;
  s_break = new_number();
  emit("jmp .L%d", find, 0);
  statement();
  emit("jmp .L%d", s_break, 0);
  emit_label(find);
  sort_cases(base, case_top - 1);
  if (!s_default) s_default = s_break;
  find_case(base, case_top, s_default);
  emit_label(s_break);
  case_top = base;
  s_switch = kept;
  s_default = kept_default;
  s_break = kept_break;
  return 0;
}

long case_statement() {
  long v = wrap(constant(), s_switch);
  long w = v;
  if (!s_switch) wrong("a case without a switch");
  if (accept(DOTS)) w = wrap(constant(), s_switch);
  expect(':');
  if (case_top == CASES) wrong("too many cases");
  case_low[case_top] = v;
  case_high[case_top] = w;
  case_label[case_top] = new_number();
  emit_label(case_label[case_top]);
  case_top = case_top + 1;
  return statement();
}

long loop_body(long out, long again) {
  long kept_break = s_break;
  long kept_continue = s_continue;
  s_break = out;
  s_continue = again;
  statement();
  s_break = kept_break;
  s_continue = kept_continue;
  return 0;
}

long while_statement() {
  long out = new_number();
  long top = new_number();
  expect('(');
  emit_label(top);
  branch(expression(), 0, out);
  expect(')');
  loop_body(out, top);
  emit("jmp .L%d", top, 0);
  return emit_label(out);
}

long do_statement() {
  long out = new_number();
  long top = new_number();
  long again = new_number();
  emit_label(top);
  loop_body(out, again);
  expect(K_WHILE);
  expect('(');
  emit_label(again);
  branch(expression(), 1, top);
  emit_label(out);
  expect(')');
  return expect(';');
}

long for_statement() {
  long out = new_number();
  long top = new_number();
  long again = new_number();
  long kept = scope;
  long after = 0;
  expect('(');
  level = level + 1;
  if (is_type()) declaration();
  else {
    if (tok != ';') value(expression());
    expect(';');
  }
  emit_label(top);
  if (tok != ';') branch(expression(), 0, out);
  expect(';');
  if (tok != ')') after = expression();
  expect(')');
  loop_body(out, again);
  emit_label(again);
  if (after) value(after);
  emit("jmp .L%d", top, 0);
  emit_label(out);
  level = level - 1;
  return end_scope(kept);
}

long if_statement() {
  long otherwise = new_number();
  long out;
  expect('(');
  branch(expression(), 0, otherwise);
  expect(')');
  statement();
  if (accept(K_ELSE)) {
    out = new_number();
    emit("jmp .L%d", out, 0);
    emit_label(otherwise);
    statement();
    return emit_label(out);
  }
  return emit_label(otherwise);
}

long return_statement() {
  long *t = f_result;
  long *n;
  if (tok != ';') {
    n = expression();
    if (t[T_KIND] != VOID) n = convert(n, t);
    value(n);
    if (t[T_KIND] == STRUCT) {
      emit("movq %d(%rbp),%rcx", f_place, 0);
      copy_struct(t[T_SIZE]);
      emit("movq %d(%rbp),%rax", f_place, 0);
    }
  }
  emit("leave", 0, 0);
  emit("ret", 0, 0);
  return expect(';');
}

long block() {                  // after its '{'
  long kept = scope;
  level = level + 1;
  while (tok != '}') {
    if (tok == END) wrong("a block is not closed");
    statement();
  }
  level = level - 1;
  end_scope(kept);
  return next();
}

long statement() {
  long kept = trees_top;
  long id;
  if (tok == '{') { next(); block(); }
  else if (is_type()) declaration();
  else if (accept(K_IF)) if_statement();
  else if (accept(K_WHILE)) while_statement();
  else if (accept(K_DO)) do_statement();
  else if (accept(K_FOR)) for_statement();
  else if (accept(K_SWITCH)) switch_statement();
  else if (accept(K_CASE)) case_statement();
  else if (accept(K_DEFAULT)) {
    expect(':');
    s_default = new_number();
    emit_label(s_default);
    statement();
  }
  else if (accept(K_RETURN)) return_statement();
  else if (accept(K_BREAK)) { emit("jmp .L%d", s_break, 0); expect(';'); }
  else if (accept(K_CONTINUE)) { emit("jmp .L%d", s_continue, 0); expect(';'); }
  else if (accept(K_GOTO)) {
    if (tok != NAME) wrong("goto where?");
    emit("jmp .L%d", label_of(val), 0);
    next();
    expect(';');
  }
  else if (accept(';')) id = 0;
  else {
    if (tok == NAME) {
      id = val;
      if (next() == ':') {
        next();
        emit_label(label_of(id));
        extras();
        if (tok != '}') statement();
        trees_top = kept;
        return 0;
      }
      give_back(NAME, id);
    }
    value(expression());
    expect(';');
  }
  trees_top = kept;
  return 0;
}

// ---- declarations

long function_body(long *s) {
  long *t = s[S_TYPE];
  long *f = t[T_FIELDS];
  long *p;
  long *u;
  long kept = scope;
  long place = 16;
  long number_at;
  long n;
  level = 1;
  f_result = t[T_BASE];
  u = f_result;
  if (u[T_KIND] == STRUCT) { f_place = place; place = place + 8; }
  // the types of an old definition's parameters
  while (tok != '{') {
    u = specifiers();
    while (tok != ';') {
      d_name = 0;
      p = declarator(u);
      if (p[T_KIND] == ARRAY) p = pointer_to(p[T_BASE]);
      if (p[T_KIND] == FUNCTION) p = pointer_to(p);
      if (p[T_KIND] == FLOAT) p = t_double;
      f = t[T_FIELDS];
      while (f) { if (f[F_NAME] == d_name) break; f = f[F_NEXT]; }
      if (!f) wrong("no such parameter");
      f[F_TYPE] = p;
      if (!accept(',')) break;
    }
    expect(';');
  }
  f = t[T_FIELDS];
  while (f) {
    u = f[F_TYPE];
    if (f[F_NAME]) { p = declare(f[F_NAME], LOCAL, u); p[S_VALUE] = place; }
    place = place + (u[T_SIZE] + 7 & -8);
    f = f[F_NEXT];
  }
  s[S_START] = code_top;
  s[S_DEFINED] = 1;
  user = s;
  function_name = s[S_NAME];
  frame = 0;
  emit(".text", 0, 0);
  if (!s[S_STATIC]) emit(".globl %y", s, 0);
  emit_symbol(s);
  emit(":", 0, 0);
  emit("pushq %rbp", 0, 0);
  emit("movq %rsp,%rbp", 0, 0);
  emit_text("subq $", 6);
  number_at = code_top;
  emit("         ,%rsp", 0, 0);
  next();
  block();
  emit("leave", 0, 0);
  emit("ret", 0, 0);
  n = frame + 15 & -16;
  number_at = number_at + 8;
  while (n) {
    code[number_at] = '0' + n % 10;
    number_at = number_at - 1;
    n = n / 10;
  }
  if (!frame) code[number_at] = '0';
  s[S_END] = code_top;
  level = 0;
  end_scope(kept);
  forget_labels();
  user = 0;
  return 0;
}

long declare_local(long *id, long *t) {
  long *s;
  if (storage == K_TYPEDEF) return declare(id, TYPENAME, t);
  if (storage == K_EXTERN || t[T_KIND] == FUNCTION) {
    s = declare(id, KEPT, t);
    s[S_VALUE] = global(id, t);
    return s;
  }
  if (storage == K_STATIC) {
    s = declare(id, KEPT, t);
    s[S_VALUE] = new_object(id, t);
    if (accept('=')) static_values(s[S_VALUE]);
    return s;
  }
  s = declare(id, LOCAL, t);
  if (accept('=')) { local_values(t, s); return s; }
  if (t[T_KIND] == ARRAY && t[T_COUNT] < 0) wrong("how large?");
  if (t[T_KIND] == VOID) wrong("nothing cannot be kept");
  s[S_VALUE] = new_local(t[T_SIZE], t[T_ALIGN]);
  return s;
}

long declare_global(long *id, long *t) {
  long *s;
  long *old;
  if (storage == K_TYPEDEF) {
    s = id[N_SYMBOL];
    if (s) if (s[S_KIND] == TYPENAME) { s[S_TYPE] = t; return s; }
    return declare(id, TYPENAME, t);
  }
  s = global(id, t);
  old = s[S_TYPE];
  // the newest type, but for what only the older one knew
  if (old[T_KIND] == ARRAY && t[T_KIND] == ARRAY && t[T_COUNT] < 0) t = old;
  if (old[T_KIND] == FUNCTION && t[T_KIND] == FUNCTION && t[T_OLD] && !old[T_OLD] && tok != '{' && !is_type()) t = old;
  s[S_TYPE] = t;
  if (storage == K_STATIC) s[S_STATIC] = 1;
  if (t[T_KIND] == FUNCTION) return s;
  if (accept('=')) { static_values(s); return s; }
  if (storage != K_EXTERN) s[S_WANTED] = 1;     // wanted: zeros, unless a first value comes
  return s;
}

long declaration() {
  long *base = specifiers();
  long *t;
  long *s;
  if (accept(';')) return 0;
  while (1) {
    d_name = 0;
    t = declarator(base);
    if (!d_name) wrong("a declaration has no name");
    if (level) declare_local(d_name, t);
    else {
      s = declare_global(d_name, t);
      if (t[T_KIND] == FUNCTION && (tok == '{' || is_type() || tok == NAME && t[T_OLD])) return function_body(s);
    }
    if (!accept(',')) break;
  }
  return expect(';');
}

// ---- the result: what is seen from outside, and all it uses

long out_text(char *s, long n) {
  long i = 0;
  while (i < n) { put(s[i]); i = i + 1; }
  return 0;
}

long reach(long *s) {           // marks what it uses, without calling itself too deep
  long *todo = 0;
  long *u;
  long *n;
  while (1) {
    u = s[S_USES];
    while (u) {
      n = u[1];
      if (!n[S_SEEN]) {
        n[S_SEEN] = 1;
        n[S_BEFORE] = todo;
        todo = n;
      }
      u = u[0];
    }
    if (!todo) return 0;
    s = todo;
    todo = s[S_BEFORE];
  }
}

long write_out() {
  long *s = all_objects;
  long kept;
  long *t;
  while (s) {
    if (!s[S_STATIC]) if (s[S_DEFINED] || s[S_WANTED]) if (!s[S_SEEN]) { s[S_SEEN] = 1; reach(s); }
    s = s[S_NEXT];
  }
  s = all_objects;
  while (s) {
    if (s[S_SEEN]) {
      t = s[S_TYPE];
      if (s[S_DEFINED]) {
        if (s[S_BUFFER]) out_text(data + s[S_START], s[S_END] - s[S_START]);
        else out_text(code + s[S_START], s[S_END] - s[S_START]);
      }
      else if (t[T_KIND] != FUNCTION && (s[S_WANTED] || s[S_NUMBER])) {
        kept = code_top;
        user = 0;
        if (s[S_STATIC]) emit(".local %y", s, 0);
        emit_text(".comm ", 6);
        emit_symbol(s);
        emit(",%d,%d", t[T_SIZE], t[T_ALIGN]);
        out_text(code + kept, code_top - kept);
        code_top = kept;
      }
    }
    s = s[S_NEXT];
  }
  return 0;
}

long define_text(char *s) {     // from the command line: NAME or NAME=TEXT
  long n = 0;
  char *d;
  while (s[n] && s[n] != '=') n = n + 1;
  d = alloc(length(s) + 4);
  copy(d, s, length(s));
  if (s[n]) d[n] = ' '; else { d[n] = ' '; d[n + 1] = '1'; }
  src = d;
  directive = 1;
  define();
  directive = 0;
  return 0;
}

long main(long argc, char **argv) {     // cc OUT [-IDIR] [-DNAME=TEXT] IN
  long i = 2;
  char *a;
  if (argc < 3) fail("cc OUT [-IDIR] [-DNAME=TEXT] IN");
  read_start();
  types_start();
  keys_start();
  trees_start = trees;
  id_attribute = named("__attribute__");
  id_extension = named("__extension__");
  id_func = named("__func__");
  id_function = named("__FUNCTION__");
  id_packed = named("packed");
  id_aligned = named("aligned");
  id_mode = named("mode");
  id_vector = named("vector_size");
  define_text("__STDC__");
  define_text("__x86_64__");
  define_text("__linux__");
  define_text("__unix__");
  define_text("__LP64__");
  while (i < argc) {
    a = argv[i];
    if (a[0] == '-' && a[1] == 'I') { paths[path_count] = a + 2; path_count = path_count + 1; }
    else if (a[0] == '-' && a[1] == 'D') define_text(a + 2);
    else if (a[0] == '-') fail("cc: what does this mean?");
    else break;
    i = i + 1;
  }
  if (i != argc - 1) fail("cc: one file at a time");
  src = "";
  if (!enter(argv[i])) fail("cc: no such file");
  next();
  while (tok != END) {
    if (accept(';')) continue;
    declaration();
    trees_top = 0;
  }
  create(argv[1]);
  write_out();
  return flush();
}
