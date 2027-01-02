# start.s for code that GCC compiled: arguments are in registers
.text
.globl _start
_start:
movq (%rsp),%rdi
leaq 8(%rsp),%rsi
leaq 8(%rsi,%rdi,8),%rdx
xorl %ebp,%ebp
andq $-16,%rsp
call begin
hlt

.globl sys
sys:
movq %rdi,%rax
movq %rsi,%rdi
movq %rdx,%rsi
movq %rcx,%rdx
xorl %r10d,%r10d
syscall
ret

.globl setjmp
.globl _setjmp
setjmp:
_setjmp:
movq (%rsp),%rax
movq %rax,(%rdi)
leaq 8(%rsp),%rax
movq %rax,8(%rdi)
movq %rbp,16(%rdi)
movq %rbx,24(%rdi)
movq %r12,32(%rdi)
movq %r13,40(%rdi)
movq %r14,48(%rdi)
movq %r15,56(%rdi)
xorl %eax,%eax
ret

.globl longjmp
longjmp:
movl %esi,%eax
testl %eax,%eax
jne .Lone
incl %eax
.Lone:
movq 8(%rdi),%rsp
movq 16(%rdi),%rbp
movq 24(%rdi),%rbx
movq 32(%rdi),%r12
movq 40(%rdi),%r13
movq 48(%rdi),%r14
movq 56(%rdi),%r15
jmp *(%rdi)
