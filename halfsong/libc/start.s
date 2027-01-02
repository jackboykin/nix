# Where a program begins, and how it asks the kernel for things
.text
.globl _start
_start:
movq (%rsp),%rax
leaq 8(%rsp),%rcx
leaq 16(%rsp,%rax,8),%rdx
pushq %rdx
pushq %rcx
pushq %rax
call begin
movq %rax,%rdi
movl $60,%eax
syscall

.globl sys
sys:
movq 8(%rsp),%rax
movq 16(%rsp),%rdi
movq 24(%rsp),%rsi
movq 32(%rsp),%rdx
xorl %r10d,%r10d
syscall
ret

.globl setjmp
setjmp:
movq 8(%rsp),%rcx
movq (%rsp),%rax
movq %rax,(%rcx)
movq %rsp,8(%rcx)
movq %rbp,16(%rcx)
movq %rbx,24(%rcx)
xorl %eax,%eax
ret

.globl longjmp
longjmp:
movq 8(%rsp),%rcx
movl 16(%rsp),%eax
testl %eax,%eax
jne .Lone
incl %eax
.Lone:
movq 8(%rcx),%rsp
movq 16(%rcx),%rbp
movq 24(%rcx),%rbx
movq (%rcx),%rdx
movq %rdx,(%rsp)
ret
