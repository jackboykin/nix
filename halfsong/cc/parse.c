// The grammar of C: declarations, expressions, statements

enum {
  K_AUTO = 400, K_BREAK, K_CASE, K_CHAR, K_CONST, K_CONTINUE, K_DEFAULT, K_DO, K_DOUBLE,
  K_ELSE, K_ENUM, K_EXTERN, K_FLOAT, K_FOR, K_GOTO, K_IF, K_INLINE, K_INT, K_LONG,
  K_REGISTER, K_RESTRICT, K_RETURN, K_SHORT, K_SIGNED, K_SIZEOF, K_STATIC, K_STRUCT,
  K_SWITCH, K_TYPEDEF, K_UNION, K_UNSIGNED, K_VOID, K_VOLATILE, K_WHILE, K_BOOL
};

long key(char *s, long k) { long *id = named(s); id[N_KEY] = k; return 0; }

long keys_start() {
  key("auto", K_AUTO); key("break", K_BREAK); key("case", K_CASE); key("char", K_CHAR);
  key("const", K_CONST); key("continue", K_CONTINUE); key("default", K_DEFAULT); key("do", K_DO);
  key("double", K_DOUBLE); key("else", K_ELSE); key("enum", K_ENUM); key("extern", K_EXTERN);
  key("float", K_FLOAT); key("for", K_FOR); key("goto", K_GOTO); key("if", K_IF);
  key("inline", K_INLINE); key("__inline", K_INLINE); key("__inline__", K_INLINE);
  key("int", K_INT); key("long", K_LONG); key("register", K_REGISTER); key("restrict", K_RESTRICT);
  key("return", K_RETURN); key("short", K_SHORT); key("signed", K_SIGNED); key("sizeof", K_SIZEOF);
  key("static", K_STATIC); key("struct", K_STRUCT); key("switch", K_SWITCH); key("typedef", K_TYPEDEF);
  key("union", K_UNION); key("unsigned", K_UNSIGNED); key("void", K_VOID); key("volatile", K_VOLATILE);
  key("while", K_WHILE); key("_Bool", K_BOOL);
  key("__const", K_CONST); key("__const__", K_CONST); key("__signed__", K_SIGNED); key("__signed", K_SIGNED);
  key("__volatile__", K_VOLATILE); key("__volatile", K_VOLATILE);
  key("__restrict", K_RESTRICT); key("__restrict__", K_RESTRICT);
  return 0;
}

long expression();
long assignment();
long conditional();
long declarator(long base);

long expect(long kind) {
  if (tok != kind) {
    spelled_top = 0;
    spell(kind, 0);
    spell_text(" was expected", 14);
    wrong(spelled);
  }
  return next();
}

long accept(long kind) {
  if (tok != kind) return 0;
  next();
  return 1;
}

long constant() {
  long *n = conditional();
  if (!is_value(n)) wrong("this must be a constant");
  return n[E_VALUE];
}

long evaluate() {               // the line of an #if
  long *n;
  next();
  n = conditional();
  if (tok != LINE) wrong("this #if goes on too long");
  if (!is_value(n)) wrong("this #if is no constant");
  return n[E_VALUE] != 0;
}

// ---- types

long is_type() {
  long *id;
  long *s;
  if (tok == NAME) {
    id = val;
    s = id[N_SYMBOL];
    if (s) return s[S_KIND] == TYPENAME;
    return 0;
  }
  if (tok < KEYWORD) return 0;
  return tok == K_CHAR || tok == K_INT || tok == K_LONG || tok == K_STRUCT || tok == K_UNSIGNED
    || tok == K_CONST || tok == K_VOID || tok == K_STATIC || tok == K_EXTERN || tok == K_REGISTER
    || tok == K_UNION || tok == K_ENUM || tok == K_DOUBLE || tok == K_FLOAT || tok == K_SHORT
    || tok == K_SIGNED || tok == K_VOLATILE || tok == K_TYPEDEF || tok == K_INLINE || tok == K_AUTO
    || tok == K_BOOL || tok == K_RESTRICT;
}

long d_name;                    // what a declarator declared

long storage;                   // of the last specifiers: a keyword or 0
long specifiers();

long new_member(long *t, long type, long name) {
  long *f = alloc(F_BYTES);
  f[F_TYPE] = type;
  f[F_NAME] = name;
  return f;
}

long members(long *t) {         // of a struct, from its '{'
  long *type;
  long *base;
  long *f;
  long last = 0;
  long *l;
  long bits = 0;                // where the next one may go
  long most = 0;
  long align = 1;
  long a;
  long width;
  long size;
  next();
  while (tok != '}') {
    base = specifiers();
    while (1) {
      d_name = 0;
      type = base;
      width = -1;
      if (tok != ':') if (tok != ';') type = declarator(base);
      if (accept(':')) width = constant();
      if (width >= 0 || d_name || type[T_KIND] == STRUCT) {
        f = new_member(t, type, d_name);
        a = type[T_ALIGN];
        size = type[T_SIZE] * 8;
        if (t[T_UNION]) bits = 0;
        if (width >= 0) {
          if (width == 0) bits = bits + size - 1 & -size;
          else {
            if (bits / size != (bits + width - 1) / size) bits = bits + size - 1 & -size;
            f[F_OFFSET] = bits / size * type[T_SIZE];
            f[F_BIT] = bits % size;
            f[F_WIDTH] = width;
            bits = bits + width;
          }
          if (!d_name) a = 1;
        } else {
          bits = bits + 7 & -8;
          bits = bits + a * 8 - 1 & -(a * 8);
          f[F_OFFSET] = bits / 8;
          bits = bits + size;
        }
        if (a > align) align = a;
        if (bits > most) most = bits;
        if (d_name || width < 0) {
          l = last;
          if (l) l[F_NEXT] = f; else t[T_FIELDS] = f;
          last = f;
        }
      }
      if (!accept(',')) break;
    }
    expect(';');
  }
  next();
  t[T_ALIGN] = align;
  t[T_SIZE] = (most + 7) / 8 + align - 1 & -align;
  t[T_COUNT] = 1;               // it is complete
  return 0;
}

long struct_type() {
  long is_union = tok == K_UNION;
  long *id = 0;
  long *s = 0;
  long *t;
  if (next() == NAME) { id = val; next(); }
  if (id) s = id[N_TAG];
  if (s) if (s[S_LEVEL] != level && (tok == '{' || tok == ';')) s = 0;
  if (s) t = s[S_TYPE];
  else {
    t = new_type(STRUCT, 0, 1);
    t[T_UNION] = is_union;
    if (id) declare(id, TAG, t);
  }
  if (tok == '{') {
    if (t[T_COUNT]) wrong("this struct is there already");
    members(t);
  }
  return t;
}

long enum_type() {
  long *id;
  long *s;
  long tag = 0;
  long v = 0;
  long t = t_uint;              // t_int if one is below zero
  if (next() == NAME) { tag = val; next(); }
  if (tok != '{') {
    if (tag) { id = tag; s = id[N_TAG]; if (s) return s[S_TYPE]; }
    return t;
  }
  next();
  while (tok != '}') {
    if (tok != NAME) wrong("a constant has no name");
    id = val;
    next();
    if (accept('=')) v = constant();
    s = declare(id, CONSTANT, t_int);
    if (wrap(v, t_int) != v) s[S_TYPE] = t_long;
    s[S_VALUE] = v;
    if (v < 0) t = t_int;
    v = v + 1;
    if (!accept(',')) break;
  }
  expect('}');
  if (tag) declare(tag, TAG, t);
  return t;
}

long id_packed; long id_aligned; long id_mode; long id_vector;

long skip_attribute() {         // ((...)) after __attribute__; most are only advice
  long n = 0;
  next();
  while (1) {
    if (tok == NAME) if (val == id_packed || val == id_aligned || val == id_mode || val == id_vector) wrong("this attribute is no mere advice");
    if (tok == '(') n = n + 1;
    if (tok == ')') { n = n - 1; if (n == 0) break; }
    next();
  }
  return next();
}

long id_attribute; long id_extension;

long extras() {
  while (tok == NAME) {
    if (val == id_attribute) skip_attribute();
    else if (val == id_extension) next();
    else break;
  }
  return 0;
}

long specifiers() {
  long *t = 0;
  long *id;
  long *s;
  long longs = 0;
  long is_short = 0;
  long is_unsigned = 0;
  long any = 0;
  long stored = 0;
  while (1) {
    extras();
    if (tok == NAME) {
      if (t || any) break;
      id = val;
      s = id[N_SYMBOL];
      if (!s) break;
      if (s[S_KIND] != TYPENAME) break;
      t = s[S_TYPE];
    }
    else if (tok == K_CONST || tok == K_VOLATILE || tok == K_REGISTER || tok == K_AUTO || tok == K_RESTRICT) any = any;
    else if (tok == K_INLINE) any = any;
    else if (tok == K_STATIC || tok == K_EXTERN || tok == K_TYPEDEF) stored = tok;
    else if (tok == K_STRUCT || tok == K_UNION) { t = struct_type(); any = 1; continue; }
    else if (tok == K_ENUM) { t = enum_type(); any = 1; continue; }
    else if (tok == K_VOID) t = t_void;
    else if (tok == K_CHAR) { t = t_char; any = 1; }
    else if (tok == K_BOOL) t = t_bool;
    else if (tok == K_FLOAT) t = t_float;
    else if (tok == K_DOUBLE) { t = t_double; any = 1; }
    else if (tok == K_INT) any = 1;
    else if (tok == K_LONG) { longs = 1; any = 1; }
    else if (tok == K_SHORT) { is_short = 1; any = 1; }
    else if (tok == K_SIGNED) any = 1;
    else if (tok == K_UNSIGNED) { is_unsigned = 1; any = 1; }
    else break;
    next();
  }
  storage = stored;
  if (t == t_char && is_unsigned) return t_uchar;
  if (t) return t;
  if (longs) { if (is_unsigned) return t_ulong; return t_long; }
  if (is_short) { if (is_unsigned) return t_ushort; return t_short; }
  if (is_unsigned) return t_uint;
  return t_int;
}

long parameters(long *t) {      // of a function type, from after its '('
  long *f;
  long *l;
  long last = 0;
  long *type;
  long kept = scope;
  long kept_storage = storage;
  if (tok == ')') { t[T_OLD] = 1; next(); return 0; }
  level = level + 1;
  if (tok == NAME && !is_type()) {      // only names; their types come before the body
    t[T_OLD] = 1;
    while (1) {
      if (tok != NAME) wrong("a parameter has no name");
      f = new_member(t, t_int, val);
      next();
      l = last;
      if (l) l[F_NEXT] = f; else t[T_FIELDS] = f;
      last = f;
      if (!accept(',')) break;
    }
  } else while (1) {
    if (accept(DOTS)) { t[T_REST] = 1; break; }
    type = specifiers();
    d_name = 0;
    type = declarator(type);
    if (type[T_KIND] == VOID) break;
    if (type[T_KIND] == ARRAY) type = pointer_to(type[T_BASE]);
    if (type[T_KIND] == FUNCTION) type = pointer_to(type);
    f = new_member(t, type, d_name);
    l = last;
    if (l) l[F_NEXT] = f; else t[T_FIELDS] = f;
    last = f;
    if (!accept(',')) break;
  }
  expect(')');
  level = level - 1;
  end_scope(kept);
  storage = kept_storage;
  return 0;
}

long suffix(long base) {        // [ ] and ( ) after a name
  long n = -1;
  long *t;
  long name = d_name;
  if (accept('[')) {
    if (tok != ']') n = constant();
    expect(']');
    return array_of(suffix(base), n);
  }
  if (accept('(')) {
    t = function_of(0);
    parameters(t);
    d_name = name;
    t[T_BASE] = suffix(base);
    return t;
  }
  return base;
}

long fit(long *t, long hole) {  // arrays around what was a hole learn their size
  long *base = t[T_BASE];
  if (t == hole || !base || t[T_KIND] == FUNCTION || t[T_KIND] == POINTER) return 0;
  fit(base, hole);
  if (t[T_KIND] == ARRAY) {
    t[T_ALIGN] = base[T_ALIGN];
    if (t[T_COUNT] > 0) t[T_SIZE] = t[T_COUNT] * base[T_SIZE];
  }
  return 0;
}

long declarator(long base) {
  long *hole;
  long *t;
  long inner;
  extras();
  while (tok == '*') {
    base = pointer_to(base);
    next();
    while (tok == K_CONST || tok == K_VOLATILE || tok == K_RESTRICT) next();
    extras();
  }
  if (tok == '(') {
    next();
    if (tok != ')' && !is_type()) {     // around a declarator: its base is only known later
      hole = new_type(VOID, 0, 1);
      inner = declarator(hole);
      expect(')');
      t = suffix(base);
      if (inner == hole) return t;
      copy(hole, t, T_BYTES);
      fit(inner, hole);
      return inner;
    }
    t = function_of(0);                 // no name, and parameters
    parameters(t);
    d_name = 0;
    t[T_BASE] = suffix(base);
    return t;
  }
  if (tok == NAME) { d_name = val; next(); }
  t = suffix(base);
  extras();
  return t;
}

long type_name() {
  long kept = d_name;
  long kept_storage = storage;
  long t = declarator(specifiers());
  d_name = kept;
  storage = kept_storage;
  return t;
}

// ---- expressions

long escape_length;
long escape(char *s) {
  long c = s[0];
  long v = 0;
  long n = 0;
  if (c != '\\') { escape_length = 1; return c; }
  c = s[1];
  escape_length = 2;
  if (c == 'n') return 10;
  if (c == 't') return 9;
  if (c == 'r') return 13;
  if (c == 'a') return 7;
  if (c == 'b') return 8;
  if (c == 'f') return 12;
  if (c == 'v') return 11;
  if (c == 'e') return 27;
  if (c == 'x') {
    while (1) {
      c = s[2 + n];
      if (class[c] == 2) c = c - '0';
      else {
        c = (c | 32) - 'a' + 10;
        if (c < 10 || c > 15) break;
      }
      v = v * 16 + c;
      n = n + 1;
    }
    escape_length = 2 + n;
    return v & 255;
  }
  if (c < '0' || c > '7') return c;
  while (n < 3 && s[1 + n] >= '0' && s[1 + n] <= '7') { v = v * 8 + s[1 + n] - '0'; n = n + 1; }
  escape_length = 1 + n;
  return v & 255;
}

char letters[4000000];          // the string at hand
long letters_count;

long read_string() {            // with those that follow it
  char *s;
  long i;
  long n;
  letters_count = 0;
  while (tok == STRING) {
    s = val & 0xFFFFFFFF;
    n = (val >> 32) - 1;
    i = 1;
    while (i < n) {
      if (letters_count > 3999990) wrong("a string is too long");
      letters[letters_count] = escape(s + i);
      letters_count = letters_count + 1;
      i = i + escape_length;
    }
    next();
  }
  letters[letters_count] = 0;
  return 0;
}

long string_object() {          // a symbol that holds it
  long *s = new_object(0, array_of(t_char, letters_count + 1));
  long i = 0;
  long kept = into_data;
  s[S_BUFFER] = 1;
  into_data = 1;
  s[S_START] = data_top;
  emit(".data", 0, 0);
  emit(".L%d:", s[S_NUMBER], 0);
  while (i <= letters_count) {
    if (i % 32 == 0) { if (i) emit_letter('\n'); emit_text(".byte ", 6); } else emit_letter(',');
    emit_number(letters[i]);
    i = i + 1;
  }
  emit_letter('\n');
  s[S_END] = data_top;
  s[S_DEFINED] = 1;
  into_data = kept;
  return s;
}

long read_number() {
  char *s = val & 0xFFFFFFFF;
  long n = val >> 32;
  long i = 0;
  long base = 10;
  long v = 0;
  long c;
  long is_long = 0;
  long is_unsigned = 0;
  long *t;
  char *d = alloc(n + 1);
  copy(d, s, n);
  if (d[0] == '0' && (d[1] | 32) == 'x') { base = 16; i = 2; }
  else {
    while (i < n) {
      c = d[i];
      if (c == '.' || (c | 32) == 'e') {
        t = t_double;
        if ((d[n - 1] | 32) == 'f') t = t_float;
        return convert(node(REAL, t_double, 0, 0, real_from_text(d)), t);
      }
      i = i + 1;
    }
    i = 0;
    if (d[0] == '0') base = 8;
  }
  while (i < n) {
    c = d[i];
    if (class[c] == 2) c = c - '0';
    else {
      c = (c | 32) - 'a' + 10;
      if (base != 16 || c < 10 || c > 15) break;
    }
    if (c >= base) wrong("not a digit here");
    v = v * base + c;
    i = i + 1;
  }
  while (i < n) {
    c = d[i] | 32;
    if (c == 'l') is_long = 1; else if (c == 'u') is_unsigned = 1; else wrong("not a number");
    i = i + 1;
  }
  if (evaluating) is_long = 1;
  t = t_int;
  if (v < 0) t = t_ulong;
  else if (v > 0xFFFFFFFFL) t = t_long;
  else if (v > 0x7FFFFFFF) { t = t_uint; if (base == 10 && !is_unsigned) t = t_long; }
  if (is_long) { if (t == t_int) t = t_long; if (t == t_uint) t = t_long; }
  if (is_unsigned) { if (t == t_int) t = t_uint; if (t == t_long) t = t_ulong; }
  return number(v, t);
}

long symbol_node(long *s) {
  long *t = s[S_TYPE];
  long *n;
  long kind = s[S_KIND];
  if (kind == KEPT) return symbol_node(s[S_VALUE]);
  if (kind == CONSTANT) return number(s[S_VALUE], t);
  if (kind == LOCAL) return at(node(FRAME, pointer_to(t), 0, 0, s[S_VALUE]), t);
  if (kind != OBJECT) wrong("a type is not a value");
  n = node(GLOBAL, pointer_to(t), 0, 0, 0);
  n[E_MORE] = s;
  return at(n, t);
}

long global(long *id, long type) {      // one the whole file knows, whatever block we are in
  long *s = id[N_SYMBOL];
  long kept = level;
  while (s) {
    if (s[S_KIND] == OBJECT && !s[S_NUMBER]) return s;
    s = s[S_BEFORE];
  }
  s = alloc(S_BYTES);
  s[S_KIND] = OBJECT;
  s[S_TYPE] = type;
  s[S_NAME] = id;
  s[S_NEXT] = all_objects;
  all_objects = s;
  // under the names of the blocks around us
  if (level) {
    kept = id[N_SYMBOL];
    if (kept) {
      id = kept;
      while (id[S_BEFORE]) id = id[S_BEFORE];
      id[S_BEFORE] = s;
      return s;
    }
  }
  id[N_SYMBOL] = s;
  return s;
}

long id_func; long id_function;
long function_name;

long primary() {
  long *n;
  long *id;
  long *s;
  long *t;
  if (tok == NUMBER) { n = read_number(); next(); return n; }
  if (tok == NAME) {
    id = val;
    next();
    s = id[N_SYMBOL];
    if (!s && (id == id_func || id == id_function)) {
      s = function_name;
      letters_count = copy(letters, s[N_TEXT], s[N_LENGTH]);
      letters[letters_count] = 0;
      return symbol_node(string_object());
    }
    if (!s) {
      if (tok != '(') { tk = NAME; tv = id; wrong("no such name"); }
      t = function_of(t_int);
      t[T_OLD] = 1;
      s = global(id, t);
    }
    return symbol_node(s);
  }
  if (tok == STRING) {
    read_string();
    return symbol_node(string_object());
  }
  if (tok == LETTER) {
    s = (val & 0xFFFFFFFF) + 1;
    n = number(wrap(escape(s), t_char), t_int);
    next();
    return n;
  }
  if (accept('(')) {
    n = expression();
    expect(')');
    return n;
  }
  wrong("an expression was expected");
  return 0;
}

long find_member(long *t, long name) {  // also inside those without a name; offset in found_at
  long *f = t[T_FIELDS];
  long *u;
  long r;
  while (f) {
    if (f[F_NAME] == name) return f;
    if (!f[F_NAME]) {
      u = f[F_TYPE];
      if (u[T_KIND] == STRUCT) {
        r = find_member(u, name);
        if (r) {
          u = new_member(0, 0, 0);
          copy(u, r, F_BYTES);
          u[F_OFFSET] = u[F_OFFSET] + f[F_OFFSET];
          return u;
        }
      }
    }
    f = f[F_NEXT];
  }
  return 0;
}

long member_at(long *address, long *f) {
  long *t = f[F_TYPE];
  address = further(address, f[F_OFFSET]);
  address = retyped(address, pointer_to(t));
  if (f[F_WIDTH]) return node(BITS, t, address, 0, f);
  return at(address, t);
}

long member(long *address) {    // the name after . or ->
  long *t = address[E_TYPE];
  long *f;
  if (!is_pointer(t)) wrong("not a struct");
  t = t[T_BASE];
  if (t[T_KIND] != STRUCT) wrong("not a struct");
  if (tok != NAME) wrong("a member was expected");
  f = find_member(t, val);
  if (!f) { tk = NAME; tv = val; wrong("no such member"); }
  next();
  return member_at(address, f);
}

long call_with(long *f) {       // from after the '('
  long *t = f[E_TYPE];
  long *p;
  long last = 0;
  long *e;
  long *u;
  long *result;
  long place = 0;
  if (is_pointer(t)) t = t[T_BASE];
  if (t[T_KIND] != FUNCTION) wrong("not a function");
  p = t[T_FIELDS];
  if (t[T_OLD]) p = 0;
  while (tok != ')') {
    e = decay(assignment());
    if (p) { e = convert(e, p[F_TYPE]); p = p[F_NEXT]; }
    else {
      if (!t[T_OLD] && !t[T_REST]) wrong("too many arguments");
      e = promote(e);
      u = e[E_TYPE];
      if (u[T_KIND] == FLOAT) e = convert(e, t_double);
    }
    last = node(ARGUMENT, t_void, e, last, 0);
    if (!accept(',')) break;
  }
  if (p) wrong("too few arguments");
  expect(')');
  result = t[T_BASE];
  if (result[T_KIND] == STRUCT) place = new_local(result[T_SIZE], 8);
  return node(CALL, result, f, last, place);
}

long step(long *n, long op, long after) {       // ++ and --
  long *one = number(1, t_int);
  long *r = update(op, n, one);
  long *f = n[E_VALUE];
  if (!after) return r;
  if (op == '+') op = '-'; else op = '+';
  r = convert(binary(op, r, one), n[E_TYPE]);
  if (is_op(n, BITS)) {         // it goes round sooner
    one = r[E_TYPE];
    one = number(one[T_SIZE] * 8 - f[F_WIDTH], t_int);
    r = binary(SHR, binary(SHL, r, one), one);
  }
  return r;
}

long postfix(long *n) {
  long *i;
  while (1) {
    if (accept('[')) {
      i = expression();
      expect(']');
      n = binary('+', n, i);
      i = n[E_TYPE];
      if (!is_pointer(i)) wrong("this has no elements");
      n = at(n, i[T_BASE]);
    }
    else if (accept('(')) n = call_with(decay(n));
    else if (accept('.')) n = member(address_of(n));
    else if (accept(ARROW)) n = member(decay(n));
    else if (accept(INC)) n = step(n, '+', 1);
    else if (accept(DEC)) n = step(n, '-', 1);
    else return n;
  }
}

long prefix();
long literal(long t);

long size_of() {
  long *n;
  long *t;
  if (tok == '(') {
    next();
    if (is_type()) {
      t = type_name();
      expect(')');
      if (tok == '{') { n = literal(t); t = n[E_TYPE]; }
    } else {
      n = expression();
      expect(')');
      n = postfix(n);
      t = n[E_TYPE];
    }
  } else {
    n = prefix();
    t = n[E_TYPE];
  }
  return number(t[T_SIZE], t_ulong);
}

long prefix() {
  long *n;
  long *t;
  if (tok == '(') {
    next();
    if (is_type()) {
      t = type_name();
      expect(')');
      if (tok == '{') return postfix(literal(t));
      n = convert(prefix(), t);
      if (is_op(n, BITS)) return node(CAST, t, n, 0, 0);
      return n;
    }
    n = expression();
    expect(')');
    return postfix(n);
  }
  if (accept('&')) {
    n = prefix();
    if (!is_op(n, AT)) wrong("this has no address");
    return address_of(n);
  }
  if (accept('*')) {
    n = decay(prefix());
    t = n[E_TYPE];
    if (!is_pointer(t)) wrong("not a pointer");
    return at(n, t[T_BASE]);
  }
  if (accept('-')) return unary(NEGATE, prefix());
  if (accept('!')) return unary(NOT, prefix());
  if (accept('~')) return unary(FLIP, prefix());
  if (accept('+')) return promote(decay(prefix()));
  if (accept(INC)) return step(prefix(), '+', 0);
  if (accept(DEC)) return step(prefix(), '-', 0);
  if (accept(K_SIZEOF)) return size_of();
  if (tok == NAME) if (val == id_extension) { next(); return prefix(); }
  return postfix(primary());
}

long strength(long op) {        // of an operator; 0 if it is none
  if (op == '*' || op == '/' || op == '%') return 10;
  if (op == '+' || op == '-') return 9;
  if (op == SHL || op == SHR) return 8;
  if (op == '<' || op == '>' || op == LE || op == GE) return 7;
  if (op == EQ || op == NE) return 6;
  if (op == '&') return 5;
  if (op == '^') return 4;
  if (op == '|') return 3;
  if (op == AND) return 2;
  if (op == OR) return 1;
  return 0;
}

long operators(long least) {
  long n = prefix();
  long op;
  long s;
  while (1) {
    op = tok;
    s = strength(op);
    if (s < least) return n;
    next();
    n = binary(op, n, operators(s + 1));
  }
}

long conditional() {
  long n = operators(1);
  long a;
  if (!accept('?')) return n;
  if (tok == ':') a = n; else a = expression();
  expect(':');
  return choose(n, a, conditional());
}

long assignment() {
  long n = conditional();
  long op;
  if (accept('=')) return assign(n, assignment());
  if (tok < SET) return n;
  op = tok - SET;
  next();
  return update(op, n, assignment());
}

long expression() {
  long n = assignment();
  while (accept(',')) n = binary(',', n, assignment());
  return n;
}
