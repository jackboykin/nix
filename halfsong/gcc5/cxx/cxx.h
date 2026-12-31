// The little of C++'s library that GCC 5 uses; the headers it asks for only include this.
#ifndef CXX_H
#define CXX_H
#include <libc.h>

inline void *operator new(size_t, void *p) { return p; }
inline void *operator new[](size_t, void *p) { return p; }
inline void operator delete(void *, void *) {}
inline void operator delete[](void *, void *) {}

namespace std {
  using ::size_t;
  using ::ptrdiff_t;

  template <class T> inline void swap(T &a, T &b) { T c = a; a = b; b = c; }
  template <class T> inline const T &min(const T &a, const T &b) { return b < a ? b : a; }
  template <class T> inline const T &max(const T &a, const T &b) { return a < b ? b : a; }

  template <class A, class B> struct pair {
    typedef A first_type;
    typedef B second_type;
    A first;
    B second;
    pair() : first(), second() {}
    pair(const A &a, const B &b) : first(a), second(b) {}
    template <class C, class D> pair(const pair<C, D> &p) : first(p.first), second(p.second) {}
  };
  template <class A, class B> inline pair<A, B> make_pair(A a, B b) { return pair<A, B>(a, b); }
  template <class A, class B> inline bool operator==(const pair<A, B> &a, const pair<A, B> &b) {
    return a.first == b.first && a.second == b.second;
  }
  template <class A, class B> inline bool operator<(const pair<A, B> &a, const pair<A, B> &b) {
    return a.first < b.first || !(b.first < a.first) && a.second < b.second;
  }

  class string {
    char *s;
  public:
    string(const char *t = "") : s(strdup(t)) {}
    string(const string &t) : s(strdup(t.s)) {}
    ~string() { free(s); }
    string &operator=(const string &t) { char *n = strdup(t.s); free(s); s = n; return *this; }
    string &operator+=(const char *t) { s = static_cast<char *>(realloc(s, strlen(s) + strlen(t) + 1)); strcat(s, t); return *this; }
    string &operator+=(const string &t) { string u(t); return *this += u.s; }
    const char *c_str() const { return s; }
    size_t length() const { return strlen(s); }
  };

  // Linked both ways, round through a node that holds nothing
  template <class T> class list {
    struct link { link *next, *last; };
    struct node : link { T value; node(const T &v) : value(v) {} };
    link ends;
    size_t count;
  public:
    struct iterator {
      link *at;
      iterator(link *l = 0) : at(l) {}
      T &operator*() const { return static_cast<node *>(at)->value; }
      T *operator->() const { return &**this; }
      iterator &operator++() { at = at->next; return *this; }
      iterator operator++(int) { iterator i = *this; at = at->next; return i; }
      iterator &operator--() { at = at->last; return *this; }
      bool operator==(const iterator &i) const { return at == i.at; }
      bool operator!=(const iterator &i) const { return at != i.at; }
    };
    typedef iterator const_iterator;
    list() : count(0) { ends.next = ends.last = &ends; }
    explicit list(size_t n) : count(0) { ends.next = ends.last = &ends; while (n--) push_back(T()); }
    list(const list &l) : count(0) { ends.next = ends.last = &ends; *this = l; }
    ~list() { clear(); }
    list &operator=(const list &l) {
      if (this != &l) { clear(); for (link *i = l.ends.next; i != &l.ends; i = i->next) push_back(static_cast<node *>(i)->value); }
      return *this;
    }
    iterator begin() const { return iterator(ends.next); }
    iterator end() const { return iterator(const_cast<link *>(&ends)); }
    size_t size() const { return count; }
    bool empty() const { return !count; }
    T &front() { return *begin(); }
    T &back() { return static_cast<node *>(ends.last)->value; }
    iterator insert(iterator before, const T &v) {
      node *n = new node(v);
      n->next = before.at;
      n->last = before.at->last;
      n->last->next = n->next->last = n;
      count++;
      return iterator(n);
    }
    iterator erase(iterator i) {
      link *next = i.at->next;
      next->last = i.at->last;
      next->last->next = next;
      delete static_cast<node *>(i.at);
      count--;
      return iterator(next);
    }
    void push_back(const T &v) { insert(end(), v); }
    void push_front(const T &v) { insert(begin(), v); }
    void pop_back() { erase(iterator(ends.last)); }
    void pop_front() { erase(begin()); }
    void clear() { while (count) pop_front(); }
  };
}
#endif
