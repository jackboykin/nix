/* Which plural of a word goes with a number: glibc's plural.y, with its grammar by hand.
   An operator takes what follows it as far as only stronger ones do. */
#include "plural-1.h"
typedef union { unsigned long int num; enum expression_operator op; struct expression *exp; } YYSTYPE;
enum { YYEOF, YYERRCODE = 256, EQUOP2, CMPOP2, ADDOP2, MULOP2, NUMBER };
#include "plural-2.h"

struct reader { struct parse_args *arg; int token; YYSTYPE value; };

static void next (struct reader *r) { r->token = yylex (&r->value, r->arg); }

static struct expression *expression (struct reader *r, int level);

static struct expression *simple (struct reader *r)
{
  struct expression *e = NULL;
  int token = r->token;
  unsigned long int n = r->value.num;
  next (r);
  if (token == '!')
    return new_exp_1 (lnot, simple (r));
  if (token == 'n')
    return new_exp_0 (var);
  if (token == NUMBER && (e = new_exp_0 (num)) != NULL)
    e->val.num = n;
  if (token == '(')
    {
      e = expression (r, 0);
      if (r->token == ')')
	next (r);
      else
	{
	  FREE_EXPRESSION (e);
	  e = NULL;
	}
    }
  return e;
}

static int level_of (int token)
{
  switch (token)
    {
    case '?': return 1;
    case '|': return 2;
    case '&': return 3;
    case EQUOP2: return 4;
    case CMPOP2: return 5;
    case ADDOP2: return 6;
    case MULOP2: return 7;
    default: return 0;
    }
}

static struct expression *expression (struct reader *r, int level)
{
  struct expression *left = simple (r);
  int here;
  while (left != NULL && (here = level_of (r->token)) > level)
    {
      int token = r->token;
      enum expression_operator op = token == '|' ? lor : token == '&' ? land : r->value.op;
      next (r);
      if (token == '?')
	{
	  struct expression *yes = expression (r, 0), *no = NULL;
	  if (r->token == ':')
	    {
	      next (r);
	      no = expression (r, 0);
	    }
	  left = new_exp_3 (qmop, left, yes, no);
	}
      else
	left = new_exp_2 (op, left, expression (r, here));
    }
  return left;
}

int __gettextparse (struct parse_args *arg)
{
  struct reader r = { arg };
  struct expression *e;
  next (&r);
  e = expression (&r, 0);
  if (e != NULL && r.token == YYEOF)
    {
      arg->res = e;
      return 0;
    }
  FREE_EXPRESSION (e);
  return 1;
}
#include "plural-3.h"
