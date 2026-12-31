/* awk [-v NAME=VALUE] -f SCRIPT... FILE...: awk, as far as GCC's scripts go. No getline,
   no pipes, output only to stdout and stderr. What it allocates it keeps. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>

static void fail(const char *what, const char *at) { fprintf(stderr, "awk: %s: %.40s\n", what, at); exit(2); }

static void *room(size_t n) {
  static char *at;
  static size_t left;
  void *p;
  n = n + 7 & ~7UL;
  if (n > left) { left = n > 1 << 20 ? n : 1 << 20; at = calloc(1, left); if (!at) fail("no memory", ""); }
  p = at;
  at += n;
  left -= n;
  return p;
}

static char *part(const char *s, size_t n) { return memcpy(room(n + 1), s, n); }

/* ---- values and arrays */

enum { NONE, NUMBER, STRING, INPUT };   /* INPUT: a string that is a number if it looks like one */
struct value { int kind; double n; char *s; };
struct cell { struct value v; struct array *a; struct cell *same; };
struct item { char *key; struct cell c; struct item *next, *later; };
struct array { struct item *table[256], *first, *last; int count; };

static struct value number(double n) { struct value v; v.kind = NUMBER; v.n = n; v.s = 0; return v; }
static struct value string(char *s) { struct value v; v.kind = STRING; v.n = 0; v.s = s; return v; }

static int looks_number(const char *s) {
  char *end;
  while (isspace(*s)) s++;
  if (!*s) return 0;
  strtod(s, &end);
  while (isspace(*end)) end++;
  return !*end;
}
static struct value input(char *s) { struct value v; v.kind = INPUT; v.n = strtod(s, 0); v.s = s; return v; }

static double to_number(struct value v) { return v.kind == NUMBER ? v.n : v.kind == NONE ? 0 : strtod(v.s, 0); }
static char *to_string(struct value v) {
  char s[64];
  if (v.kind == NONE) return "";
  if (v.kind != NUMBER) return v.s;
  sprintf(s, v.n == (long)v.n ? "%.0f" : "%.6g", v.n);
  return part(s, strlen(s));
}
static int truth(struct value v) {
  if (v.kind == NUMBER) return v.n != 0;
  if (v.kind == NONE) return 0;
  if (v.kind == INPUT && looks_number(v.s)) return v.n != 0;
  return *v.s != 0;
}

static struct item *find(struct array *a, char *key, int make) {
  unsigned h = 0;
  char *s;
  struct item **p;
  for (s = key; *s; s++) h = h * 31 + *(unsigned char *)s;
  for (p = &a->table[h & 255]; *p; p = &(*p)->next) if (!strcmp((*p)->key, key)) return *p;
  if (!make) return 0;
  *p = room(sizeof **p);
  (*p)->key = key;
  if (a->last) a->last->later = *p; else a->first = *p;
  a->last = *p;
  a->count++;
  return *p;
}
static void forget(struct array *a, char *key) {
  int i;
  struct item **p, *was = 0;
  for (i = 0; i < 256; i++) for (p = &a->table[i]; *p;) if (!key || !strcmp((*p)->key, key)) { was = *p; *p = was->next; a->count--; } else p = &(*p)->next;
  if (!key) { a->first = a->last = 0; return; }
  if (!was) return;
  for (a->last = 0, p = &a->first; *p;) if (*p == was) *p = was->later; else { a->last = *p; p = &(*p)->later; }
}
static struct array *array_of(struct cell *c) {
  while (c->same) c = c->same;
  if (!c->a) c->a = room(sizeof *c->a);
  return c->a;
}

/* ---- regular expressions: all ways at once, the longest wins */

enum { R_LETTER, R_SET, R_ANY, R_SPLIT, R_JUMP, R_START, R_END, R_DONE };
struct step { int op, x, y; unsigned char *set; };
struct pattern { char *text; struct step *steps; int count; struct pattern *next; };
static struct pattern *patterns, *making;
static const char *r;

static int step(int op, int x, int y) {
  struct step *s = &making->steps[making->count];
  s->op = op; s->x = x; s->y = y;
  return making->count++;
}
static void r_choice(void);
static int escaped(int c) { return c == 'n' ? '\n' : c == 't' ? '\t' : c == 'r' ? '\r' : c; }

static void r_set(void) {
  static const char *names[] = {"alpha", "digit", "alnum", "space", "upper", "lower", "blank", 0};
  unsigned char *set = room(256);
  int not = 0, i, c, d, first = 1;
  if (*r == '^') { not = 1; r++; }
  for (; *r && (*r != ']' || first); first = 0) {
    if (*r == '[' && r[1] == ':') {
      for (i = 0; names[i] && strncmp(r + 2, names[i], 5); i++) ;
      if (!names[i]) fail("no such class", r);
      for (c = 0; c < 128; c++) if (i == 0 ? isalpha(c) : i == 1 ? isdigit(c) : i == 2 ? isalnum(c) : i == 3 ? isspace(c) : i == 4 ? isupper(c) : i == 5 ? islower(c) : c == ' ' || c == '\t') set[c] = 1;
      r += 9;
      continue;
    }
    c = *(unsigned char *)r++;
    if (c == '\\' && *r) c = escaped(*r++);
    d = c;
    if (*r == '-' && r[1] != ']') { r++; d = *(unsigned char *)r++; if (d == '\\') d = escaped(*r++); }
    for (; c <= d; c++) set[c] = 1;
  }
  if (*r++ != ']') fail("a [ is not closed", making->text);
  if (not) for (c = 1; c < 256; c++) set[c] = !set[c];
  making->steps[step(R_SET, 0, 0)].set = set;
}
static void r_one(void) {
  int from = making->count, i;
  switch (*r) {
  case '(': r++; r_choice(); if (*r++ != ')') fail("a ( is not closed", making->text); break;
  case '[': r++; r_set(); break;
  case '.': r++; step(R_ANY, 0, 0); break;
  case '^': r++; step(R_START, 0, 0); return;
  case '$': r++; step(R_END, 0, 0); return;
  case '\\': r++; step(R_LETTER, escaped(*(unsigned char *)r), 0); r++; break;
  default: step(R_LETTER, *(unsigned char *)r++, 0);
  }
  while (*r == '*' || *r == '+' || *r == '?') {
    char c = *r++;
    if (c == '+') { step(R_SPLIT, from, making->count + 1); continue; }
    for (i = making->count++; i > from; i--) {
      making->steps[i] = making->steps[i - 1];
      if (making->steps[i].op == R_SPLIT || making->steps[i].op == R_JUMP) { making->steps[i].x++; making->steps[i].y++; }
    }
    making->steps[from].op = R_SPLIT;
    making->steps[from].x = from + 1;
    if (c == '*') step(R_JUMP, from, 0);
    making->steps[from].y = making->count;
  }
}
static void r_choice(void) {
  int from = making->count, i, jump;
  while (*r && *r != '|' && *r != ')') r_one();
  if (*r != '|') return;
  r++;
  for (i = making->count++; i > from; i--) {
    making->steps[i] = making->steps[i - 1];
    if (making->steps[i].op == R_SPLIT || making->steps[i].op == R_JUMP) { making->steps[i].x++; making->steps[i].y++; }
  }
  jump = step(R_JUMP, 0, 0);
  making->steps[from].op = R_SPLIT;
  making->steps[from].x = from + 1;
  making->steps[from].y = making->count;
  r_choice();
  making->steps[jump].x = making->count;
}
static struct pattern *pattern(char *text) {
  struct pattern *p;
  const char *was = r;
  for (p = patterns; p; p = p->next) if (!strcmp(p->text, text)) return p;
  p = room(sizeof *p);
  p->text = text;
  p->steps = room((strlen(text) * 3 + 2) * sizeof *p->steps);
  p->next = patterns;
  patterns = making = p;
  r = text;
  r_choice();
  if (*r) fail("a ) too many", text);
  step(R_DONE, 0, 0);
  r = was;
  return p;
}

static int on[2][4000], on_count[2], seen[4000], round_number;
static void follow(struct pattern *p, int which, int i, const char *s, const char *start) {
  struct step *t = &p->steps[i];
  if (seen[i] == round_number) return;
  seen[i] = round_number;
  if (t->op == R_JUMP) follow(p, which, t->x, s, start);
  else if (t->op == R_SPLIT) { follow(p, which, t->x, s, start); follow(p, which, t->y, s, start); }
  else if (t->op == R_START) { if (s == start) follow(p, which, i + 1, s, start); }
  else if (t->op == R_END) { if (!*s) follow(p, which, i + 1, s, start); }
  else on[which][on_count[which]++] = i;
}
static int match_here(struct pattern *p, const char *s, const char *start) {    /* its length, or -1 */
  int now = 0, i, longest = -1;
  const char *from = s;
  if (p->count > 4000) fail("too long a pattern", p->text);
  on_count[0] = 0;
  round_number++;
  follow(p, 0, 0, s, start);
  for (;; s++) {
    int c = *(unsigned char *)s;
    on_count[!now] = 0;
    round_number++;
    for (i = 0; i < on_count[now]; i++) {
      int k = on[now][i];
      struct step *t = &p->steps[k];
      if (t->op == R_DONE) longest = s - from;
      else if (c && (t->op == R_ANY || t->op == R_LETTER && t->x == c || t->op == R_SET && t->set[c])) follow(p, !now, k + 1, s + 1, start);
    }
    if (!c || !on_count[!now]) return longest;
    now = !now;
  }
}
static int match_length;
static int match(char *text, const char *s) {   /* where, from 0, or -1 */
  struct pattern *p = pattern(text);
  int i;
  for (i = 0;; i++) {
    match_length = match_here(p, s + i, s);
    if (match_length >= 0) return i;
    if (!s[i]) return -1;
  }
}

/* ---- the script, read into a tree */

enum {
  END = 0, LINE = 256, NAME, CALL, NUM, STR, REGEX, INC, DEC, ADDS, SUBS, MULS, DIVS, MODS, EQ, NE, LE, GE, AND, OR, NOMATCH,
  K_BEGIN, K_END, K_FUNCTION, K_IF, K_ELSE, K_WHILE, K_FOR, K_DO, K_BREAK, K_CONTINUE, K_NEXT, K_EXIT, K_RETURN, K_DELETE,
  K_IN, K_PRINT, K_PRINTF, BUILTIN,
  VARIABLE, LOCAL, INDEX, FIELD, CONCAT, ASSIGN, UPDATE, BEFORE, AFTER, NEGATE, PLUS, CHOOSE, USER, GROUP, BLOCK, EXPRESSION, FOR_IN
};
struct node { int op, k; struct node *a, *b, *c, *d, *next; struct value v; struct cell *cell; struct function *f; };
struct function { char *name; struct node *body; int params; char *names[50]; struct function *next; };
struct rule { int when; struct node *test, *body; struct rule *next; };
static struct function *functions, *inside;
static struct rule *rules, **rules_end = &rules;
static struct array variables;

static const char *p;
static int tok, before_tok;
static char *tok_text;
static double tok_number;

static const char *words[] = {"BEGIN", "END", "function", "if", "else", "while", "for", "do", "break", "continue", "next", "exit", "return", "delete", "in", "print", "printf", 0};
static const char *builtins[] = {"length", "substr", "index", "split", "sub", "gsub", "match", "sprintf", "tolower", "toupper", "int", "close", 0};
enum { B_LENGTH, B_SUBSTR, B_INDEX, B_SPLIT, B_SUB, B_GSUB, B_MATCH, B_SPRINTF, B_TOLOWER, B_TOUPPER, B_INT, B_CLOSE };

static char *read_quoted(int quote) {   /* a pattern keeps its backslashes */
  char *s = room(strlen(p) < 4000 ? strlen(p) + 1 : 4000), *t = s;
  int set = 0;
  for (; *p && (*p != quote || set); p++) {
    if (quote == '/') { if (*p == '[') set = 1; else if (*p == ']') set = 0; }
    if (*p == '\n') fail("a string is not closed", s);
    if (*p != '\\') { *t++ = *p; continue; }
    p++;
    if (quote == '/') { if (*p != '/') *t++ = '\\'; *t++ = *p; continue; }
    if (*p >= '0' && *p <= '7') {
      int v = 0, n;
      for (n = 0; n < 3 && *p >= '0' && *p <= '7'; n++) v = v * 8 + *p++ - '0';
      p--;
      *t++ = v;
    } else if (*p == '"' || *p == '\\' || *p == '/') *t++ = *p;
    else if (*p == '\n') ;
    else if (strchr("ntr", *p)) *t++ = escaped(*p);
    else { *t++ = '\\'; *t++ = *p; }
  }
  p++;
  return s;
}

static int sign(int kind, int n) { p += n; return tok = kind; }

static int next(void) {
  const char *s;
  int i;
  before_tok = tok;
  for (;;) {
    while (*p == ' ' || *p == '\t' || *p == '\r') p++;
    if (*p == '\\' && p[1] == '\n') { p += 2; continue; }
    if (*p == '#') { while (*p && *p != '\n') p++; continue; }
    break;
  }
  if (!*p) return tok = END;
  if (*p == '\n') return sign(LINE, 1);
  if (isdigit(*p) || *p == '.' && isdigit(p[1])) { char *end; tok_number = strtod(p, &end); p = end; return tok = NUM; }
  if (isalpha(*p) || *p == '_') {
    for (s = p; isalnum(*p) || *p == '_'; p++) ;
    tok_text = part(s, p - s);
    for (i = 0; words[i]; i++) if (!strcmp(words[i], tok_text)) return tok = K_BEGIN + i;
    for (i = 0; builtins[i]; i++) if (!strcmp(builtins[i], tok_text)) { tok_number = i; return tok = BUILTIN; }
    return tok = *p == '(' ? CALL : NAME;
  }
  if (*p == '"') { p++; tok_text = read_quoted('"'); return tok = STR; }
  switch (*p) {
  case '+': return p[1] == '+' ? sign(INC, 2) : p[1] == '=' ? sign(ADDS, 2) : sign('+', 1);
  case '-': return p[1] == '-' ? sign(DEC, 2) : p[1] == '=' ? sign(SUBS, 2) : sign('-', 1);
  case '*': return p[1] == '=' ? sign(MULS, 2) : sign('*', 1);
  case '%': return p[1] == '=' ? sign(MODS, 2) : sign('%', 1);
  case '=': return p[1] == '=' ? sign(EQ, 2) : sign('=', 1);
  case '!': return p[1] == '=' ? sign(NE, 2) : p[1] == '~' ? sign(NOMATCH, 2) : sign('!', 1);
  case '<': return p[1] == '=' ? sign(LE, 2) : sign('<', 1);
  case '>': return p[1] == '=' ? sign(GE, 2) : sign('>', 1);
  case '&': if (p[1] == '&') return sign(AND, 2);
  case '|': if (p[1] == '|') return sign(OR, 2);
  }
  return sign(*(unsigned char *)p, 1);
}

static void expect(int t) { if (tok != t) fail("not expected", p - 1); next(); }
static void lines(void) { while (tok == LINE || tok == ';') next(); }
static void line_break(void) { while (tok == LINE) next(); }

static struct node *node(int op, struct node *a, struct node *b) {
  struct node *n = room(sizeof *n);
  n->op = op; n->a = a; n->b = b;
  return n;
}
static struct node *constant(struct value v) { struct node *n = node(NUM, 0, 0); n->v = v; return n; }

static int no_greater, no_in;
static struct node *expression(void);
static struct node *unary(void);

static struct function *function(char *name) {
  struct function *f;
  for (f = functions; f; f = f->next) if (!strcmp(f->name, name)) return f;
  f = room(sizeof *f);
  f->name = name;
  f->next = functions;
  return functions = f;
}
static struct node *variable(char *name) {
  struct node *n;
  int i;
  if (inside) for (i = 0; i < inside->params; i++) if (!strcmp(inside->names[i], name)) { n = node(LOCAL, 0, 0); n->k = i; return n; }
  n = node(VARIABLE, 0, 0);
  n->cell = &find(&variables, name, 1)->c;
  return n;
}
static struct node *list(int end) {     /* linked by next */
  struct node *first = 0, **last = &first;
  int was = no_greater, was_in = no_in;
  no_greater = no_in = 0;
  line_break();
  while (tok != end) {
    *last = expression();
    last = &(*last)->next;
    line_break();
    if (tok != ',') break;
    next();
    line_break();
  }
  no_greater = was;
  no_in = was_in;
  expect(end);
  return first;
}
static struct node *primary(void) {
  struct node *n;
  char *s;
  int k;
  switch (tok) {
  case NUM: n = constant(number(tok_number)); next(); return n;
  case STR: n = constant(string(tok_text)); next(); return n;
  case '/': case DIVS:
    s = 0;
    if (tok == DIVS) p--;
    s = read_quoted('/');
    n = node(REGEX, 0, 0);
    n->v = string(s);
    next();
    return n;
  case '$': next(); return node(FIELD, tok == INC || tok == DEC ? unary() : primary(), 0);
  case '(':
    next();
    n = list(')');
    return node(GROUP, n, 0);
  case CALL:
    n = node(USER, 0, 0);
    n->f = function(tok_text);
    next(); next();
    n->a = list(')');
    return n;
  case BUILTIN:
    k = tok_number;
    n = node(BUILTIN, 0, 0);
    n->k = k;
    if (next() == '(') { next(); n->a = list(')'); }
    return n;
  case NAME:
    n = variable(tok_text);
    if (next() == '[') { next(); n = node(INDEX, n, list(']')); }
    return n;
  }
  fail("a value was expected", p - 1);
  return 0;
}
static int is_place(struct node *n) { return n->op == VARIABLE || n->op == LOCAL || n->op == INDEX || n->op == FIELD; }
static struct node *after(void) {
  struct node *n = primary();
  if (is_place(n) && (tok == INC || tok == DEC)) { n = node(AFTER, n, 0); n->k = tok == INC ? 1 : -1; next(); }
  return n;
}
static struct node *power(void) {
  struct node *n = after();
  if (tok == '^') { next(); return node('^', n, unary()); }
  return n;
}
static struct node *unary(void) {
  struct node *n;
  int t = tok;
  if (t == '!' || t == '-' || t == '+') { next(); return node(t == '!' ? '!' : t == '-' ? NEGATE : PLUS, unary(), 0); }
  if (t == INC || t == DEC) { next(); n = node(BEFORE, unary(), 0); n->k = t == INC ? 1 : -1; return n; }
  return power();
}
static struct node *times(void) {
  struct node *n = unary();
  while (tok == '*' || tok == '/' || tok == '%') { int t = tok; next(); n = node(t, n, unary()); }
  return n;
}
static struct node *plus(void) {
  struct node *n = times();
  while (tok == '+' || tok == '-') { int t = tok; next(); n = node(t, n, times()); }
  return n;
}
static struct node *concat(void) {
  struct node *n = plus();
  while (tok == NUM || tok == STR || tok == NAME || tok == CALL || tok == BUILTIN || tok == '$' || tok == '!' || tok == '(' || tok == INC || tok == DEC)
    n = node(CONCAT, n, plus());
  return n;
}
static struct node *compared(void) {
  struct node *n = concat();
  if (tok == '<' || tok == LE || tok == EQ || tok == NE || tok == GE || tok == '>' && !no_greater) { int t = tok; next(); n = node(t, n, concat()); }
  return n;
}
static struct node *matched(void) {
  struct node *n = compared();
  while (tok == '~' || tok == NOMATCH) { int t = tok; next(); n = node(t, n, compared()); }
  return n;
}
static struct node *member(void) {
  struct node *n = matched();
  while (tok == K_IN && !no_in) { next(); n = node(K_IN, n->op == GROUP ? n->a : n, variable(tok_text)); next(); }
  return n;
}
static struct node *both(void) { struct node *n = member(); while (tok == AND) { next(); line_break(); n = node(AND, n, member()); } return n; }
static struct node *either(void) { struct node *n = both(); while (tok == OR) { next(); line_break(); n = node(OR, n, both()); } return n; }
static struct node *expression(void) {
  struct node *n = either(), *m;
  int t = tok;
  if (t == '?') {
    next(); line_break();
    m = expression();
    line_break(); expect(':'); line_break();
    n = node(CHOOSE, n, m);
    n->c = expression();
    return n;
  }
  if (t == '=' || t >= ADDS && t <= MODS) {
    if (!is_place(n)) fail("cannot assign to this", p);
    next(); line_break();
    m = expression();
    if (t == '=') return node(ASSIGN, n, m);
    n = node(UPDATE, n, m);
    n->k = "+-*/%"[t - ADDS];
  }
  return n;
}

static struct node *statement(void);
static struct node *block(void) {
  struct node *first = 0, **last = &first;
  expect('{');
  for (lines(); tok != '}'; lines()) { if (tok == END) fail("a { is not closed", ""); *last = statement(); if (*last) last = &(*last)->next; }
  next();
  return node(BLOCK, first, 0);
}
static void end_statement(void) { if (tok == ';' || tok == LINE) next(); else if (tok != '}' && tok != END) fail("the statement goes on", p - 1); }
static struct node *simple(void) {
  struct node *n, **last;
  int t = tok;
  if (t == K_PRINT || t == K_PRINTF) {
    n = node(t, 0, 0);
    next();
    no_greater = 1;
    last = &n->a;
    while (tok != ';' && tok != LINE && tok != '}' && tok != '>' && tok != END) {
      *last = expression();
      if ((*last)->op == GROUP && !n->a->next && tok != ',') { struct node *in = (*last)->a; if (in && in->next) *last = in; }
      while (*last) last = &(*last)->next;
      if (tok != ',') break;
      next(); line_break();
    }
    no_greater = 0;
    if (tok == '>') { next(); n->b = concat(); }
    return n;
  }
  if (t == K_DELETE) {
    next();
    n = primary();
    return n->op == INDEX ? node(K_DELETE, n->a, n->b) : node(K_DELETE, n, 0);
  }
  return node(EXPRESSION, expression(), 0);
}
static struct node *body(void) { line_break(); if (tok == ';') { next(); return 0; } return statement(); }
static struct node *statement(void) {
  struct node *n, *m;
  int t = tok;
  const char *was;
  switch (t) {
  case '{': return block();
  case K_IF:
    next(); expect('(');
    n = node(K_IF, expression(), 0);
    expect(')');
    n->b = body();
    was = p;
    { int was_tok = tok; char *was_text = tok_text; double was_number = tok_number;
      lines();
      if (tok == K_ELSE) { next(); n->c = body(); } else { p = was; tok = was_tok; tok_text = was_text; tok_number = was_number; } }
    return n;
  case K_WHILE: next(); expect('('); n = node(K_WHILE, expression(), 0); expect(')'); n->b = body(); return n;
  case K_DO:
    next();
    m = body();
    lines(); expect(K_WHILE); expect('(');
    n = node(K_DO, expression(), m);
    expect(')'); end_statement();
    return n;
  case K_FOR:
    next(); expect('(');
    m = 0;
    if (tok != ';') { no_in = 1; m = simple(); no_in = 0; }
    if (tok == K_IN) {
      next();
      n = node(FOR_IN, m->a, variable(tok_text));
      next(); expect(')');
      n->c = body();
      return n;
    }
    expect(';'); line_break();
    n = node(K_FOR, m, 0);
    if (tok != ';') n->b = expression();
    expect(';'); line_break();
    if (tok != ')') n->c = simple();
    expect(')');
    n->d = body();
    return n;
  case K_BREAK: case K_CONTINUE: case K_NEXT: next(); n = node(t, 0, 0); break;
  case K_EXIT: case K_RETURN:
    next();
    n = node(t, tok == ';' || tok == LINE || tok == '}' ? 0 : expression(), 0);
    break;
  default: n = simple();
  }
  end_statement();
  return n;
}
static void read_script(const char *text) {
  p = text;
  tok = LINE;
  next();
  for (lines(); tok != END; lines()) {
    struct rule *u;
    if (tok == K_FUNCTION) {
      next();
      inside = function(tok_text);
      next(); expect('(');
      while (tok != ')') { inside->names[inside->params++] = tok_text; next(); if (tok == ',') next(); line_break(); }
      next(); line_break();
      inside->body = block();
      inside = 0;
      continue;
    }
    u = room(sizeof *u);
    if (tok == K_BEGIN || tok == K_END) { u->when = tok; next(); }
    else if (tok != '{') u->test = expression();
    if (tok == '{') u->body = block(); else { u->body = node(K_PRINT, 0, 0); }
    *rules_end = u;
    rules_end = &u->next;
  }
}

/* ---- running it */

static struct cell *locals;
static struct value fields[1000], result;
static int field_count, stale;         /* $0 is to be put together again */
static struct cell *v_fs, *v_nf, *v_nr, *v_fnr, *v_ofs, *v_ors, *v_subsep, *v_rstart, *v_rlength, *v_filename;
enum { GO, BREAK, AGAIN, NEXT, EXIT, RETURN };
static int status;

static struct value run(struct node *n);
static char *text_of(struct node *n) { return to_string(run(n)); }

static char *join(const char *a, const char *b) {
  size_t n = strlen(a), m = strlen(b);
  char *s = room(n + m + 1);
  memcpy(s, a, n);
  memcpy(s + n, b, m);
  return s;
}

static int split(char *s, char *by, struct array *a) {  /* into it, or into the fields */
  int n = 0, at;
  char key[20];
  if (a) forget(a, 0);
  if (!strcmp(by, " ")) while (isspace(*s)) s++;
  while (*s || n && strcmp(by, " ")) {
    char *end;
    if (!strcmp(by, " ")) { for (end = s; *end && !isspace(*end); end++) ; at = end - s; for (; isspace(*end); end++) ; match_length = end - s - at; }
    else if (by[0] && !by[1]) { end = strchr(s, by[0]); at = end ? end - s : -1; match_length = 1; }
    else { at = match(by, s); if (at >= 0 && !match_length) at = -1; }
    if (at < 0) at = strlen(s), match_length = 0;
    n++;
    if (a) { sprintf(key, "%d", n); find(a, part(key, strlen(key)), 1)->c.v = input(part(s, at)); }
    else { if (n == 1000) fail("too many fields", s); fields[n] = input(part(s, at)); }
    s += at;
    if (!*s) break;
    s += match_length;
  }
  return n;
}
static void new_record(char *s) {
  fields[0] = input(s);
  field_count = split(s, to_string(v_fs->v), 0);
  v_nf->v = number(field_count);
  stale = 0;
}
static struct value *field(int i) {
  int k;
  if (i < 0 || i >= 1000) fail("no such field", "");
  if (i == 0 && stale) {
    char *s = "";
    for (k = 1; k <= field_count; k++) s = join(k > 1 ? join(s, to_string(v_ofs->v)) : s, to_string(fields[k]));
    fields[0] = input(s);
    stale = 0;
  }
  for (; field_count < i; v_nf->v = number(field_count)) fields[++field_count] = input("");
  return &fields[i];
}

static char *key_of(struct node *n) {   /* a list is one key */
  char *s = text_of(n);
  for (n = n->next; n; n = n->next) s = join(join(s, to_string(v_subsep->v)), text_of(n));
  return s;
}
static struct cell *cell_of(struct node *n) { struct cell *c = n->op == LOCAL ? &locals[n->k] : n->cell; if (n->op != LOCAL && n->op != VARIABLE) fail("not an array", ""); return c; }
static struct value *place(struct node *n) {
  if (n->op == INDEX) { char *k = key_of(n->b); return &find(array_of(cell_of(n->a)), k, 1)->c.v; }
  if (n->op == FIELD) return field(to_number(run(n->a)));
  return &cell_of(n)->v;
}
static struct value set(struct node *n, struct value v) {
  if (n->op == FIELD) {
    int i = to_number(run(n->a));
    if (i == 0) new_record(to_string(v)); else { *field(i) = v; stale = 1; }
  } else *place(n) = v;
  return v;
}

static double divided(double a, double b) { if (b == 0) fail("division by zero", ""); return a / b; }
static double operate(int op, double a, double b) {
  double k = 1;
  switch (op) {
  case '+': return a + b;
  case '-': return a - b;
  case '*': return a * b;
  case '/': return divided(a, b);
  case '%': return a - (long)divided(a, b) * b;
  }
  for (; b > 0; b--) k *= a;
  return k;
}
static int is_numeric(struct value v) { return v.kind == NUMBER || v.kind == NONE || v.kind == INPUT && looks_number(v.s); }
static int compare(struct value a, struct value b) {
  if (is_numeric(a) && is_numeric(b)) { double x = to_number(a), y = to_number(b); return x < y ? -1 : x > y; }
  return strcmp(to_string(a), to_string(b));
}

static char *format(struct node *n) {   /* the first says how */
  char *f = text_of(n), *out = "", *s;
  char how[40], text[600];
  while (*f) {
    int k = 0, c;
    for (s = f; *f && *f != '%'; f++) ;
    out = join(out, part(s, f - s));
    if (!*f) break;
    if (f[1] == '%') { out = join(out, "%"); f += 2; continue; }
    how[k++] = *f++;
    while (*f && strchr("-+ #0123456789.", *f) && k < 30) how[k++] = *f++;
    c = *f++;
    n = n ? n->next : 0;
    if (c == 'd' || c == 'i' || c == 'u' || c == 'x' || c == 'o' || c == 'X') { how[k++] = 'l'; how[k++] = c; how[k] = 0; sprintf(text, how, (long)(n ? to_number(run(n)) : 0)); }
    else if (c == 'c') {
      struct value v;
      if (n) v = run(n); else v = string("");
      text[0] = v.kind == NUMBER ? (int)v.n : *to_string(v);
      text[1] = 0;
    } else if (c == 's') {
      s = n ? text_of(n) : "";
      if (k == 1) { out = join(out, s); continue; }
      how[k++] = 's'; how[k] = 0;
      if (strlen(s) > 500) fail("too long for a width", s);
      sprintf(text, how, s);
    } else { how[k++] = c; how[k] = 0; sprintf(text, how, n ? to_number(run(n)) : 0.0); }
    out = join(out, part(text, strlen(text)));
  }
  return out;
}

static char *pattern_of(struct node *n) { return n->op == REGEX ? n->v.s : text_of(n); }

static struct value substitute(struct node *a, int all) {
  char *re = pattern_of(a), *with = text_of(a->next), *s, *out = "", *w;
  struct node *in = a->next->next, whole, zero;
  int at, count = 0, start = 1;
  const char *from;
  if (!in) { memset(&whole, 0, sizeof whole); memset(&zero, 0, sizeof zero); zero.op = NUM; zero.v = number(0); whole.op = FIELD; whole.a = &zero; in = &whole; }
  s = text_of(in);
  from = s;
  for (;;) {
    struct pattern *q = pattern(re);
    for (at = 0;; at++) { match_length = match_here(q, s + at, from); if (match_length >= 0 || !s[at]) break; }
    if (match_length < 0 || !start && !all) break;
    start = 0;
    count++;
    out = join(out, part(s, at));
    for (w = with; *w;) {
      char *v = w;
      while (*w && *w != '&' && *w != '\\') w++;
      out = join(out, part(v, w - v));
      if (*w == '&') { out = join(out, part(s + at, match_length)); w++; }
      else if (*w == '\\') { if (w[1] == '&' || w[1] == '\\') w++; out = join(out, part(w, 1)); if (*w) w++; }
    }
    s += at + match_length;
    if (!match_length) { if (!*s) break; out = join(out, part(s++, 1)); }
    if (!all || !*s) break;
  }
  if (count) set(in, string(join(out, s)));
  return number(count);
}

static struct value builtin(struct node *n) {
  struct node *a = n->a, *b = a ? a->next : 0;
  char *s;
  double from, to;
  int i;
  switch (n->k) {
  case B_LENGTH:
    if (a && (a->op == LOCAL || a->op == VARIABLE)) { struct cell *c = cell_of(a); while (c->same) c = c->same; if (c->a) return number(c->a->count); }
    return number(strlen(a ? text_of(a) : to_string(*field(0))));
  case B_SUBSTR:
    s = text_of(a);
    from = to_number(run(b));
    to = b->next ? from + to_number(run(b->next)) : 1e9;
    if (from < 1) from = 1;
    if (to > strlen(s) + 1) to = strlen(s) + 1;
    return string(to <= from ? "" : part(s + (int)from - 1, (int)to - (int)from));
  case B_INDEX: { char *in = text_of(a); s = strstr(in, text_of(b)); return number(s ? s - in + 1 : 0); }
  case B_SPLIT: s = text_of(a); return number(split(s, b->next ? pattern_of(b->next) : to_string(v_fs->v), array_of(cell_of(b))));
  case B_SUB: return substitute(a, 0);
  case B_GSUB: return substitute(a, 1);
  case B_MATCH:
    s = text_of(a);
    i = match(pattern_of(b), s) + 1;
    v_rstart->v = number(i);
    v_rlength->v = number(i ? match_length : -1);
    return number(i);
  case B_SPRINTF: return string(format(a));
  case B_TOLOWER: case B_TOUPPER:
    s = text_of(a);
    s = part(s, strlen(s));
    for (i = 0; s[i]; i++) s[i] = n->k == B_TOLOWER ? tolower(s[i]) : toupper(s[i]);
    return string(s);
  case B_INT: return number((long)to_number(run(a)));
  }
  return number(0);
}

static void perform(struct node *n);
static struct value call(struct node *n) {
  struct cell *was = locals, *mine;
  struct node *a;
  int i = 0;
  if (!n->f->body) fail("no such function", n->f->name);
  mine = room((n->f->params + 1) * sizeof *mine);
  for (a = n->a; a; a = a->next, i++) {
    if (i == n->f->params) fail("too many arguments", n->f->name);
    if (a->op == VARIABLE || a->op == LOCAL) {
      struct cell *c = cell_of(a);
      mine[i].v = c->v;
      if (c->v.kind == NONE) mine[i].same = c;
    } else mine[i].v = run(a);
  }
  locals = mine;
  result = string("");
  result.kind = NONE;
  perform(n->f->body);
  if (status == RETURN) status = GO;
  locals = was;
  return result;
}

static struct value run(struct node *n) {
  struct value v, w;
  switch (n->op) {
  case NUM: return n->v;
  case REGEX: return number(match(n->v.s, to_string(*field(0))) >= 0);
  case GROUP: return run(n->a);
  case VARIABLE: return n->cell->v;
  case LOCAL: return locals[n->k].v;
  case INDEX: case FIELD: return *place(n);
  case ASSIGN: v = run(n->b); if (v.kind == NONE) v.s = ""; return set(n->a, v);
  case UPDATE: v = run(n->b); return set(n->a, number(operate(n->k, to_number(run(n->a)), to_number(v))));
  case BEFORE: return set(n->a, number(to_number(run(n->a)) + n->k));
  case AFTER: v = number(to_number(run(n->a))); set(n->a, number(v.n + n->k)); return v;
  case NEGATE: return number(-to_number(run(n->a)));
  case PLUS: return number(to_number(run(n->a)));
  case '!': return number(!truth(run(n->a)));
  case AND: return number(truth(run(n->a)) && truth(run(n->b)));
  case OR: return number(truth(run(n->a)) || truth(run(n->b)));
  case CHOOSE: return truth(run(n->a)) ? run(n->b) : run(n->c);
  case CONCAT: { char *s = text_of(n->a); return string(join(s, text_of(n->b))); }
  case '~': case NOMATCH: { char *s = text_of(n->a); return number((match(pattern_of(n->b), s) >= 0) == (n->op == '~')); }
  case K_IN: { char *k = key_of(n->a); return number(find(array_of(cell_of(n->b)), k, 0) != 0); }
  case BUILTIN: return builtin(n);
  case USER: return call(n);
  case '<': case '>': case LE: case GE: case EQ: case NE: {
    int c;
    v = run(n->a);
    w = run(n->b);
    c = compare(v, w);
    return number(n->op == '<' ? c < 0 : n->op == '>' ? c > 0 : n->op == LE ? c <= 0 : n->op == GE ? c >= 0 : n->op == EQ ? c == 0 : c != 0);
  }
  }
  v = run(n->a);
  return number(operate(n->op, to_number(v), to_number(run(n->b))));
}

static int go_on(void) {        /* after a round of a loop */
  if (status == BREAK) { status = GO; return 0; }
  if (status == AGAIN) status = GO;
  return status == GO;
}
static void perform(struct node *n) {
  struct node *a;
  if (!n) return;
  switch (n->op) {
  case BLOCK: for (a = n->a; a && status == GO; a = a->next) perform(a); break;
  case EXPRESSION: run(n->a); break;
  case K_PRINT: case K_PRINTF: {
    char *s = "", *to;
    FILE *f = stdout;
    if (n->op == K_PRINTF) s = format(n->a);
    else if (!n->a) s = to_string(*field(0));
    else for (a = n->a; a; a = a->next) s = join(a == n->a ? "" : join(s, to_string(v_ofs->v)), text_of(a));
    if (n->b) { to = text_of(n->b); if (!strcmp(to, "/dev/stderr")) f = stderr; else if (strcmp(to, "/dev/stdout")) fail("cannot write there", to); }
    fputs(s, f);
    if (n->op == K_PRINT) fputs(to_string(v_ors->v), f);
    break;
  }
  case K_DELETE: forget(array_of(cell_of(n->a)), n->b ? key_of(n->b) : 0); break;
  case K_IF: if (truth(run(n->a))) perform(n->b); else perform(n->c); break;
  case K_WHILE: while (truth(run(n->a))) { perform(n->b); if (!go_on()) break; } break;
  case K_DO: do { perform(n->b); if (!go_on()) break; } while (truth(run(n->a))); break;
  case K_FOR:
    for (perform(n->a); !n->b || truth(run(n->b)); perform(n->c)) { perform(n->d); if (!go_on()) break; }
    break;
  case FOR_IN: {
    struct array *in = array_of(cell_of(n->b));
    struct item *i;
    for (i = in->first; i; i = i->later) { set(n->a, input(i->key)); perform(n->c); if (!go_on()) break; }
    break;
  }
  case K_BREAK: status = BREAK; break;
  case K_CONTINUE: status = AGAIN; break;
  case K_NEXT: status = NEXT; break;
  case K_EXIT: status = EXIT; result = n->a ? run(n->a) : number(0); break;
  case K_RETURN: { struct value v; v.kind = NONE; v.n = 0; v.s = ""; if (n->a) v = run(n->a); result = v; status = RETURN; }
  }
}
static void perform_rules(int when) {
  struct rule *u;
  for (u = rules; u && (status == GO); u = u->next) if (u->when == when && (!u->test || truth(run(u->test)))) perform(u->body);
}

static char *read_all(const char *name) {
  FILE *f = strcmp(name, "-") ? fopen(name, "r") : stdin;
  size_t n = 0, room_for = 1 << 16, k;
  char *s = malloc(room_for + 1);
  if (!f) fail("no such file", name);
  while ((k = fread(s + n, 1, room_for - n, f)) > 0) { n += k; if (n == room_for) s = realloc(s, (room_for *= 2) + 1); }
  s[n] = 0;
  return s;
}
static struct cell *special(char *name, struct value v) { struct cell *c = &find(&variables, name, 1)->c; c->v = v; return c; }

static void read_input(const char *name) {
  char *s = read_all(name), *end;
  v_filename->v = string((char *)name);
  v_fnr->v = number(0);
  for (; *s && status != EXIT; s = end) {
    end = strchr(s, '\n');
    if (end) *end++ = 0; else end = s + strlen(s);
    v_nr->v = number(to_number(v_nr->v) + 1);
    v_fnr->v = number(to_number(v_fnr->v) + 1);
    new_record(s);
    perform_rules(0);
    if (status == NEXT) status = GO;
  }
}

int main(int argc, char **argv) {
  int i, code = 0;
  v_fs = special("FS", string(" ")); v_nf = special("NF", number(0)); v_nr = special("NR", number(0)); v_fnr = special("FNR", number(0));
  v_ofs = special("OFS", string(" ")); v_ors = special("ORS", string("\n")); v_subsep = special("SUBSEP", string("\034"));
  v_rstart = special("RSTART", number(0)); v_rlength = special("RLENGTH", number(-1)); v_filename = special("FILENAME", string(""));
  fields[0] = input("");
  for (i = 1; i < argc && argv[i][0] == '-' && argv[i][1]; i++) {
    if (i + 1 == argc) fail("what follows?", argv[i]);
    if (argv[i][1] == 'f') read_script(read_all(argv[++i]));
    else if (argv[i][1] == 'v') { char *e = strchr(argv[++i], '='); special(part(argv[i], e - argv[i]), input(e + 1)); }
    else fail("what does this mean?", argv[i]);
  }
  if (!rules) { if (i == argc) fail("no script", ""); read_script(argv[i++]); }
  perform_rules(K_BEGIN);
  if (status != EXIT) { if (i == argc) read_input("-"); else for (; i < argc && status != EXIT; i++) read_input(argv[i]); }
  if (status == EXIT) code = to_number(result);
  status = GO;
  perform_rules(K_END);
  if (status == EXIT) code = to_number(result);
  if (fflush(stdout)) return 2;
  return code;
}
