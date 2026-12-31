enum { A, B = 5, C, WRITE = 1 };
long total; char big[100000]; char text[32]; long list[10]; char *s;
long put(char *p);
long length(char *p) { long n; n = 0; while (p[n]) n = n + 1; return n; }
long show(long n) {
  if (n < 0) { put("-"); n = -n; }
  if (n >= 10) show(n / 10);
  text[0] = '0' + n % 10; text[1] = 0;
  put(text);
  return 0;
}
long fib(long n) { if (n < 2) return n; return fib(n - 1) + fib(n - 2); }
long say(char *what, long n) { put(what); put(" "); show(n); put("\n"); return n; }
long put(char *p) { return sys(WRITE, 1, p, length(p)); }
// a remark
long main(long argc, char **argv) {
  long i = 0;
  char *a;
  say("C", C); say("fib", fib(27)); say("prec", 2 + 3 * 4 - 10 / 3 % 2 << 1);
  say("logic", (1 && 0 || 7) + (3 == 3) * 10 + !5 + (~0 & 0x64));
  while (1) { i = i + 1; if (i == 3) continue; if (i > 9) break; list[i] = i * i; total = total + list[i]; }
  say("total", total); say("neg", 0 - 12345);
  big[99999] = 7; say("text", text[0]); a = argv[1]; put(a); put("\\\t\"q\"\n");
  s = "global"; say(s, s[2]);
  if (argc == 1) return 1; else if (argc == 2) return 42; else { return 3; }
}
