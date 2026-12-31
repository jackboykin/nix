// Source text to words, with macros and directives dealt with on the way.
//
// lex    the next word of the file
// pull   the next word of the innermost macro still being read, else of the file
// expand the next word once macros are replaced
// next   that, for the parser: in tok and val

// A sign is its own letter; those of more letters, and all else, are from 256.
enum {
  END = 0, LINE = 10,
  INC = 256, DEC, ARROW, SHL, SHR, LE, GE, EQ, NE, AND, OR, DOTS, PASTE,
  NAME = 300, FIXED, NUMBER, LETTER, STRING, PARAMETER, NOTHING,
  KEYWORD = 400,
  SET = 1024        // added to an operator: +=
};

// A name
enum { N_MACRO = N_MORE, N_KEY, N_SYMBOL, N_TAG, N_LABEL };

// A macro. Its body, like any list of words, has 24 bytes for each: kind, value, space
enum { M_BODY, M_END, M_COUNT, M_BUSY, M_REST, M_SPECIAL, M_SIZE = 48 };

char class[256];                // 1 a letter, 2 a digit, 3 blank

char *src;                      // the file, from here on
long line;
char *file;
long fresh;                     // nothing but blanks on this line so far
long directive;                 // inside one, where a line's end is a word
long evaluating;                // inside #if

long tk;                        // the word: kind, value, whether there was space before it
long tv;
long ts;

long tok;
long val;
long held;                      // a word given back to next
long held_val;

long f_depth;                   // files that include this one
long f_src[100];
long f_line[100];
long f_name[100];

long paths[50];
long path_count;

long if_depth;
char if_state[1000];            // 1 reading it, 2 not yet, 3 no more

enum { STOP = 1 };
long depth;                     // macros being read
long c_at[5000];
long c_end[5000];
long c_macro[5000];

enum { POOL = 4000000 };
long pool[POOL];                // lists of words, until the file is read again
long pool_top;
long pool_start;                // its address, as a number
long pool_keep;
long stack[POOL];               // lists of words still growing
long stack_top;
long stack_start;

long id_defined; long id_rest;
long id_define; long id_undef; long id_include; long id_if; long id_ifdef; long id_ifndef;
long id_elif; long id_else; long id_endif; long id_error;

long expand();
long evaluate();

long named_macro(long *id) { return id[N_MACRO] != 0; }

long show_number(long n) {
  char *d;
  if (n >= 10) show_number(n / 10);
  d = "0123456789";
  sys(WRITE, 2, d + n % 10, 1);
  return 0;
}

long wrong(char *what) {
  long *id = tv;
  complain(file); complain(":"); show_number(line); complain(": ");
  if (tk == NAME || tk == FIXED) { complain("at "); sys(WRITE, 2, id[N_TEXT], id[N_LENGTH]); complain(": "); }
  if (tk == NUMBER || tk == STRING) { complain("at "); sys(WRITE, 2, tv & 0xFFFFFFFF, tv >> 32); complain(": "); }
  fail(what);
  return 0;
}

// ---- the file

// Joins the lines that end in a backslash; the lines so lost follow the joined one.
long join(char *s) {
  char *from = s;
  char *to = s;
  long lost = 0;
  long c;
  while (1) {
    c = from[0];
    if (c == 0) break;
    if (c == '\\') {
      if (from[1] == '\n') { from = from + 2; lost = lost + 1; continue; }
      if (from[1] == 13) if (from[2] == '\n') { from = from + 3; lost = lost + 1; continue; }
    }
    to[0] = c;
    to = to + 1;
    from = from + 1;
    if (c == '\n') while (lost) {
      to[0] = c;
      to = to + 1;
      lost = lost - 1;
    }
  }
  to[0] = 0;
  return s;
}

long enter(char *name) {
  char *s = read_file(name);
  if (!s) return 0;
  f_src[f_depth] = src;
  f_line[f_depth] = line;
  f_name[f_depth] = file;
  f_depth = f_depth + 1;
  if (f_depth == 100) wrong("too many files inside each other");
  src = join(s);
  line = 1;
  file = name;
  fresh = 1;
  return 1;
}

long leave() {
  f_depth = f_depth - 1;
  src = f_src[f_depth];
  line = f_line[f_depth];
  file = f_name[f_depth];
  fresh = 1;
  return 0;
}

long quoted(long quote) {       // to the end of a string or letter
  long c;
  src = src + 1;
  while (1) {
    c = src[0];
    if (c == quote) break;
    if (c == 0 || c == '\n') wrong("a quote is not closed");
    if (c == '\\') src = src + 1;
    src = src + 1;
  }
  src = src + 1;
  return 0;
}

long skip_remark() {            // from its slash, if it is one
  if (src[1] == '/') {
    while (src[0] != '\n' && src[0]) src = src + 1;
    return 1;
  }
  if (src[1] != '*') return 0;
  src = src + 2;
  while (src[0] != '*' || src[1] != '/') {
    if (src[0] == '\n') line = line + 1;
    if (src[0] == 0) wrong("a remark is not closed");
    src = src + 1;
  }
  src = src + 2;
  return 1;
}

long sign(long kind, long n) { src = src + n; tk = kind; return kind; }

long lex_sign(long c) {
  long d = src[1];
  if (d == '=') {
    if (c == '=') return sign(EQ, 2);
    if (c == '!') return sign(NE, 2);
    if (c == '<') return sign(LE, 2);
    if (c == '>') return sign(GE, 2);
    if (c == '+' || c == '-' || c == '*' || c == '/' || c == '%') return sign(SET + c, 2);
    if (c == '&' || c == '|' || c == '^') return sign(SET + c, 2);
  }
  if (c == d) {
    if (c == '+') return sign(INC, 2);
    if (c == '-') return sign(DEC, 2);
    if (c == '&') return sign(AND, 2);
    if (c == '|') return sign(OR, 2);
    if (c == '#') return sign(PASTE, 2);
    if (c == '<') { if (src[2] == '=') return sign(SET + SHL, 3); return sign(SHL, 2); }
    if (c == '>') { if (src[2] == '=') return sign(SET + SHR, 3); return sign(SHR, 2); }
    if (c == '.') if (src[2] == '.') return sign(DOTS, 3);
  }
  if (c == '-') if (d == '>') return sign(ARROW, 2);
  return sign(c, 1);
}

long run_directive();

long lex() {
  long c;
  long d;
  char *start;
  ts = 0;
  while (1) {
    c = src[0];
    if (class[c] == 3) { src = src + 1; ts = 1; continue; }
    if (c == '\n') {
      if (directive) { tk = LINE; return tk; }
      src = src + 1;
      line = line + 1;
      fresh = 1;
      ts = 1;
      continue;
    }
    if (c == '/') if (skip_remark()) { ts = 1; continue; }
    if (c == 0) {
      if (directive) { tk = LINE; return tk; }
      if (f_depth < 2) { tk = END; return tk; }
      leave();
      continue;
    }
    if (c == '#' && fresh && !directive) {
      src = src + 1;
      run_directive();
      ts = 1;
      continue;
    }
    break;
  }
  fresh = 0;
  start = src;
  d = src[1];
  if (class[c] == 1) {
    while (class[src[0]] == 1 || class[src[0]] == 2) src = src + 1;
    if (c == 'L' && src - start == 1 && (src[0] == 39 || src[0] == '"')) return lex();
    tk = NAME;
    tv = intern(start, src - start);
    return tk;
  }
  if (class[c] == 2 || c == '.' && class[d] == 2) {
    while (1) {
      d = src[0];
      if ((d == '+' || d == '-') && class[src[1]] == 2) {
        d = src[0 - 1] | 32;
        if (d != 'p' && (d != 'e' || (start[1] | 32) == 'x')) break;
      } else if (class[d] != 1 && class[d] != 2 && d != '.') break;
      src = src + 1;
    }
    tk = NUMBER;
    tv = text(start, src - start);
    return tk;
  }
  if (c == '"' || c == 39) {
    quoted(c);
    tk = LETTER;
    if (c == '"') tk = STRING;
    tv = text(start, src - start);
    return tk;
  }
  return lex_sign(c);
}

// ---- lists of words

long push_list(long at, long end, long macro) {
  depth = depth + 1;
  if (depth == 5000) wrong("macros too deep");
  c_at[depth] = at;
  c_end[depth] = end;
  c_macro[depth] = macro;
  return 0;
}

long pull() {
  long *t;
  long *m;
  while (depth) {
    t = c_at[depth];
    if (c_at[depth] < c_end[depth]) {
      c_at[depth] = c_at[depth] + 24;
      tk = t[0];
      tv = t[1];
      ts = t[2];
      return tk;
    }
    if (c_macro[depth] == STOP) { tk = END; return tk; }
    m = c_macro[depth];
    if (m) m[M_BUSY] = 0;
    depth = depth - 1;
  }
  return lex();
}

long grow(long kind, long value, long space) {
  if (stack_top + 3 > POOL) wrong("a list is too long");
  stack[stack_top] = kind;
  stack[stack_top + 1] = value;
  stack[stack_top + 2] = space;
  stack_top = stack_top + 3;
  return 0;
}

// Moves what grew since base into the pool: its start. Its end is then pool_end().
long pool_end() { return pool_start + pool_top * 8; }

long settle(long base) {
  long i = base;
  long at = pool_end();
  if (pool_top + stack_top - base > POOL) wrong("macros too long");
  while (i < stack_top) {
    pool[pool_top] = stack[i];
    pool_top = pool_top + 1;
    i = i + 1;
  }
  stack_top = base;
  return at;
}

// ---- how a word is written

char spelled[100000];
long spelled_top;

long spell_letter(long c) {
  if (spelled_top == 99999) wrong("a word is too long");
  spelled[spelled_top] = c;
  spelled_top = spelled_top + 1;
  return 0;
}

long spell_text(char *s, long n) {
  long i = 0;
  while (i < n) {
    spell_letter(s[i]);
    i = i + 1;
  }
  return 0;
}

long spell(long kind, long value) {
  long *id;
  char *pairs;
  if (kind == NAME || kind == FIXED) {
    id = value;
    return spell_text(id[N_TEXT], id[N_LENGTH]);
  }
  if (kind == NUMBER || kind == LETTER || kind == STRING) return spell_text(value & 0xFFFFFFFF, value >> 32);
  if (kind == NOTHING) return 0;
  if (kind >= SET) {
    spell(kind - SET, 0);
    return spell_letter('=');
  }
  if (kind < 256) return spell_letter(kind);
  if (kind == INC) return spell_text("++", 2);
  if (kind == DEC) return spell_text("--", 2);
  if (kind == ARROW) return spell_text("->", 2);
  if (kind == SHL) return spell_text("<<", 2);
  if (kind == SHR) return spell_text(">>", 2);
  if (kind == LE) return spell_text("<=", 2);
  if (kind == GE) return spell_text(">=", 2);
  if (kind == EQ) return spell_text("==", 2);
  if (kind == NE) return spell_text("!=", 2);
  if (kind == AND) return spell_text("&&", 2);
  if (kind == OR) return spell_text("||", 2);
  if (kind == DOTS) return spell_text("...", 3);
  if (kind == PASTE) return spell_text("##", 2);
  wrong("a word that cannot be written");
  return 0;
}

long spelled_text() {           // what was spelled, as text that stays
  char *s = alloc(spelled_top + 1);
  copy(s, spelled, spelled_top);
  return text(s, spelled_top);
}

// ---- macros

// The words between two addresses, with their macros replaced
long expand_list(long at, long end) {
  long base = stack_top;
  push_list(at, end, STOP);
  while (expand() != END) grow(tk, tv, ts);
  depth = depth - 1;
  return settle(base);
}

long quote_list(long at, long end) {
  long *t;
  char *s;
  long i;
  long n;
  long first = 1;
  spelled_top = 0;
  spell_letter('"');
  while (at < end) {
    t = at;
    if (t[2] && !first) spell_letter(' ');
    first = 0;
    if (t[0] == STRING || t[0] == LETTER) {
      s = t[1] & 0xFFFFFFFF;
      n = t[1] >> 32;
      i = 0;
      while (i < n) {
        if (s[i] == '"' || s[i] == '\\') spell_letter('\\');
        spell_letter(s[i]);
        i = i + 1;
      }
    } else spell(t[0], t[1]);
    at = at + 24;
  }
  spell_letter('"');
  return spelled_text();
}

// Joins a word to the last one grown
long paste(long kind, long value) {
  long was_src = src;
  long was_fresh = fresh;
  long space;
  long s;
  stack_top = stack_top - 3;
  spelled_top = 0;
  spell(stack[stack_top], stack[stack_top + 1]);
  spell(kind, value);
  space = stack[stack_top + 2];
  if (spelled_top == 0) return grow(NOTHING, 0, space);
  s = spelled_text();
  src = s & 0xFFFFFFFF;
  fresh = 0;
  lex();
  if (src[0]) wrong("## makes no word");
  src = was_src;
  fresh = was_fresh;
  return grow(tk, tv, space);
}

// The arguments of a call, once past its '(': for each, its words; then, if asked
// for, the same with macros replaced
long collect(long *m) {
  long *args = alloc(m[M_COUNT] * 32 + 32);
  long base = stack_top;
  long i = 0;
  long nested = 0;
  while (1) {
    pull();
    if (tk == END || tk == LINE) wrong("a macro call is not closed");
    if (tk == '(') nested = nested + 1;
    if (tk == ')') {
      if (nested == 0) break;
      nested = nested - 1;
    }
    if (tk == ',' && nested == 0 && !(m[M_REST] && i == m[M_COUNT] - 1)) {
      if (i < m[M_COUNT]) { args[i * 4] = settle(base); args[i * 4 + 1] = pool_end(); }
      i = i + 1;
      continue;
    }
    grow(tk, tv, ts);
  }
  if (i < m[M_COUNT]) {
    args[i * 4] = settle(base);
    args[i * 4 + 1] = pool_end();
    i = i + 1;
  } else if (stack_top != base || i) wrong("too many arguments for a macro");
  if (i < m[M_COUNT] && !(m[M_REST] && i == m[M_COUNT] - 1)) wrong("too few arguments for a macro");
  return args;
}

long substitute(long *m, long *args) {
  long at = m[M_BODY];
  long end = m[M_END];
  long base = stack_top;
  long gluing = 0;
  long a;
  long *t;
  long *u;
  while (at < end) {
    t = at;
    at = at + 24;
    u = at;
    if (t[0] == PASTE && stack_top > base && at < end) { gluing = 1; continue; }
    if (t[0] == '#' && args && at < end) if (u[0] == PARAMETER) {
      a = quote_list(args[u[1] * 4], args[u[1] * 4 + 1]);
      if (gluing) paste(STRING, a); else grow(STRING, a, t[2]);
      gluing = 0;
      at = at + 24;
      continue;
    }
    if (t[0] != PARAMETER) {
      if (gluing) paste(t[0], t[1]); else grow(t[0], t[1], t[2]);
      gluing = 0;
      continue;
    }
    a = t[1] * 4;
    if (gluing || at < end && u[0] == PASTE) {
      if (gluing && m[M_REST] && t[1] == m[M_COUNT] - 1 && stack[stack_top - 3] == ',') {
        if (args[a] == args[a + 1]) stack_top = stack_top - 3;       // , ## and nothing
        gluing = 0;
      }
      u = args[a];
      if (args[a] == args[a + 1]) {
        if (gluing) paste(NOTHING, 0); else grow(NOTHING, 0, t[2]);
      } else {
        if (gluing) paste(u[0], u[1]); else grow(u[0], u[1], t[2]);
        a = args[a] + 24;
        while (a < args[t[1] * 4 + 1]) { u = a; grow(u[0], u[1], u[2]); a = a + 24; }
      }
      gluing = 0;
      continue;
    }
    if (!args[a + 2]) {
      args[a + 2] = expand_list(args[a], args[a + 1]);
      args[a + 3] = pool_end();
    }
    u = args[a + 2];
    if (args[a + 2] < args[a + 3]) grow(u[0], u[1], t[2]);
    a = args[a + 2] + 24;
    while (a < args[t[1] * 4 + 3]) { u = a; grow(u[0], u[1], u[2]); a = a + 24; }
  }
  return settle(base);
}

long number_word(long n) {
  long i = 20;
  char *d = alloc(24);
  tk = NUMBER;
  while (1) {
    i = i - 1;
    d[i] = '0' + n % 10;
    n = n / 10;
    if (n == 0) break;
  }
  tv = text(d + i, 20 - i);
  return tk;
}

long expand() {
  long *id;
  long *m;
  long space;
  long at;
  long *args;
  while (1) {
    pull();
    if (tk == NOTHING) continue;
    if (tk != NAME) return tk;
    id = tv;
    space = ts;
    if (evaluating) if (id == id_defined) {
      at = 0;
      if (pull() == '(') { pull(); at = 1; }
      if (tk != NAME) wrong("defined what?");
      id = tv;
      if (at) if (pull() != ')') wrong("no ) after defined");
      return number_word(id[N_MACRO] != 0);
    }
    m = id[N_MACRO];
    if (!m) return tk;
    if (m[M_BUSY]) { tk = FIXED; return tk; }
    if (m[M_SPECIAL] == 1) return number_word(line);
    if (m[M_SPECIAL] == 2) {
      spelled_top = 0;
      spell_letter('"'); spell_text(file, length(file)); spell_letter('"');
      tk = STRING;
      tv = spelled_text();
      return tk;
    }
    args = 0;
    if (m[M_COUNT] >= 0) {
      if (pull() != '(') {
        if (tk != END) {
          at = stack_top;
          grow(tk, tv, ts);
          at = settle(at);
          push_list(at, pool_end(), 0);
        }
        tk = NAME;
        tv = id;
        ts = space;
        return tk;
      }
      args = collect(m);
    }
    at = substitute(m, args);
    if (at < pool_end()) { id = at; id[2] = space; }
    push_list(at, pool_end(), m);
    m[M_BUSY] = 1;
  }
}

long special(char *name, long which) {
  long *id = named(name);
  long *m = alloc(M_SIZE);
  m[M_COUNT] = -1;
  m[M_SPECIAL] = which;
  id[N_MACRO] = m;
  return 0;
}

long params[300];
long define() {                 // from its name to the end of the line
  long *id;
  long *m = alloc(M_SIZE);
  long base = stack_top;
  long count = -1;
  long i;
  char *body;
  if (lex() != NAME) wrong("define what?");
  id = tv;
  if (src[0] == '(') {
    count = 0;
    src = src + 1;
    lex();
    while (tk != ')') {
      if (tk == DOTS) {
        m[M_REST] = 1;
        params[count] = id_rest;
      } else {
        if (tk != NAME) wrong("a parameter has no name");
        params[count] = tv;
      }
      count = count + 1;
      if (count == 300) wrong("too many parameters");
      lex();
      if (tk == DOTS) { m[M_REST] = 1; lex(); }
      if (tk == ',') lex(); else if (tk != ')') wrong("the parameters are not closed");
    }
  }
  while (lex() != LINE) {
    if (tk == NAME) {
      i = 0;
      while (i < count) {
        if (params[i] == tv) { tk = PARAMETER; tv = i; break; }
        i = i + 1;
      }
    }
    if (stack_top == base) ts = 0;
    grow(tk, tv, ts);
  }
  body = alloc((stack_top - base) * 8);
  i = stack_start + base * 8;
  copy(body, i, (stack_top - base) * 8);
  m[M_BODY] = body;
  m[M_END] = body + (stack_top - base) * 8;
  m[M_COUNT] = count;
  stack_top = base;
  id[N_MACRO] = m;
  return 0;
}

// ---- directives

long include() {
  long quote;
  char *name;
  long n;
  char *path;
  long i;
  char *dir;
  while (class[src[0]] == 3) src = src + 1;
  quote = src[0];
  if (quote != '"' && quote != '<') {
    expand();
    if (tk != STRING) wrong("include what?");
    name = tv & 0xFFFFFFFF;
    quote = '"';
  } else name = src + 0;
  name = name + 1;
  if (quote == '<') quote = '>';
  n = 0;
  while (name[n] != quote) {
    if (name[n] == '\n' || name[n] == 0) wrong("a file name is not closed");
    n = n + 1;
  }
  while (src[0] && src[0] != '\n') src = src + 1;
  path = alloc(length(file) + n + 2);
  if (name[0] == '/') {
    copy(path, name, n);
    if (enter(path)) return 0;
  }
  if (quote == '"') {
    i = length(file);
    dir = file;
    while (i > 0) { if (dir[i - 1] == '/') break; i = i - 1; }
    copy(path, file, i);
    copy(path + i, name, n);
    path[i + n] = 0;
    if (enter(path)) return 0;
  }
  i = 0;
  while (i < path_count) {
    path = alloc(length(paths[i]) + n + 2);
    dir = path + copy(path, paths[i], length(paths[i]));
    dir[0] = '/';
    copy(dir + 1, name, n);
    if (enter(path)) return 0;
    i = i + 1;
  }
  tk = STRING;
  tv = text(name, n);
  wrong("no such file");
  return 0;
}

long condition() {              // of an #if: 1 to read it, 2 not to
  long yes;
  evaluating = 1;
  pool_keep = pool_keep + 1;
  yes = evaluate();
  pool_keep = pool_keep - 1;
  evaluating = 0;
  if (yes) return 1;
  return 2;
}

long turn(long *id) {           // at #elif, #else, #endif
  long state = if_state[if_depth];
  if (if_depth == 0) wrong("no #if before this");
  if (id == id_endif) { if_depth = if_depth - 1; return 0; }
  if_state[if_depth] = 3;
  if (state == 2) {
    if_state[if_depth] = 1;
    if (id == id_elif) if_state[if_depth] = condition();
  }
  return 0;
}

long end_line() {               // drops what is left of it
  long c;
  while (1) {
    c = src[0];
    if (c == '\n' || c == 0) return 0;
    if (c == '/') if (skip_remark()) continue;
    if (c == '"') {             // not always one: this text may be anything
      src = src + 1;
      while (src[0] != '"' && src[0] != '\n' && src[0]) {
        if (src[0] == '\\') src = src + 1;
        src = src + 1;
      }
      if (src[0] != '"') continue;
    }
    src = src + 1;
  }
}

long skip() {                   // to where reading goes on
  while (if_depth && if_state[if_depth] != 1) {
    end_line();
    if (src[0] == 0) wrong("an #if is not closed");
    src = src + 1;
    line = line + 1;
    while (class[src[0]] == 3 || src[0] == '/' && skip_remark()) if (class[src[0]] == 3) src = src + 1;
    if (src[0] != '#') continue;
    src = src + 1;
    if (lex() != NAME) continue;
    if (tv == id_if || tv == id_ifdef || tv == id_ifndef) {
      if_depth = if_depth + 1;
      if_state[if_depth] = 3;
    } else if (tv == id_elif || tv == id_else || tv == id_endif) turn(tv);
  }
  return 0;
}

long run_directive() {
  long *id;
  long state;
  directive = 1;
  lex();
  if (tk == NAME) {
    id = tv;
    if (id == id_define) define();
    else if (id == id_undef) { lex(); id = tv; id[N_MACRO] = 0; }
    else if (id == id_include) {
      include();
      directive = 0;
      return 0;
    }
    else if (id == id_if || id == id_ifdef || id == id_ifndef) {
      if (id == id_if) state = condition();
      else {
        if (lex() != NAME) wrong("no name to look for");
        state = 2;
        if (named_macro(tv) == (id == id_ifdef)) state = 1;
      }
      if_depth = if_depth + 1;
      if (if_depth == 1000) wrong("too many #if inside each other");
      if_state[if_depth] = state;
      skip();
    }
    else if (id == id_elif || id == id_else || id == id_endif) { turn(id); skip(); }
    else if (id == id_error) wrong("#error");
  }
  end_line();
  directive = 0;
  return 0;
}

// ---- for the parser

long next() {
  long *id;
  if (held) {
    tok = held;
    val = held_val;
    held = 0;
    return tok;
  }
  if (depth == 0 && pool_keep == 0) pool_top = 0;
  expand();
  tok = tk;
  val = tv;
  if (tok == FIXED) tok = NAME;
  if (tok == NAME) {
    id = val;
    if (evaluating) { tok = NUMBER; val = text("0", 1); }
    else if (id[N_KEY]) tok = id[N_KEY];
  }
  return tok;
}

long give_back(long kind, long value) {        // the word before this one
  held = tok;
  held_val = val;
  tok = kind;
  val = value;
  return 0;
}

long classes(char *s, long which) {
  while (s[0]) { class[s[0]] = which; s = s + 1; }
  return 0;
}

long read_start() {
  pool_start = pool;
  stack_start = stack;
  classes("ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz$", 1);
  classes("0123456789", 2);
  classes(" \t", 3);
  class[11] = 3; class[12] = 3; class[13] = 3;
  id_defined = named("defined"); id_rest = named("__VA_ARGS__");
  id_define = named("define"); id_undef = named("undef"); id_include = named("include");
  id_if = named("if"); id_ifdef = named("ifdef"); id_ifndef = named("ifndef");
  id_elif = named("elif"); id_else = named("else"); id_endif = named("endif");
  id_error = named("error");
  special("__LINE__", 1);
  special("__FILE__", 2);
  file = "";
  return 0;
}

