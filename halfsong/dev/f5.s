.intel_syntax noprefix
start:
  pop rax                 # argc
  pop rax                 # our own name
  pop rdi                 # file to write
  mov esi, 0x241          # O_WRONLY | O_CREAT | O_TRUNC
  mov edx, 0x1ED          # rwxr-xr-x
  push 2
  pop rax                 # open
  syscall
  xchg ebp, eax           # rbp: output
  pop rdi                 # file to read
  xor esi, esi            # O_RDONLY
  push 2
  pop rax                 # open
  syscall
  xchg ebx, eax           # rbx: input
  push rax
  mov rsi, rsp            # rsi: a one byte buffer, from here on
  push 1
  pop rdx                 # rdx: its length, from here on
reset:
  push 1
  pop r8                  # r8: 1, then the digits so far
next:
  call read
  cmp al, 0x23            # '#'
  je comment
  sub al, 0x30            # '0'
  cmp al, 10
  jb digit
  or al, 0x20             # A-F and a-f alike
  sub al, 0x31            # 'a' - '0'
  cmp al, 6
  jae next                # not a digit: skip it
  add al, 10
digit:
  shl r8d, 4
  movzx eax, al
  or r8d, eax
  cmp r8d, 0x100          # two digits yet?
  jb next
  mov [rsi], r8b
  mov edi, ebp
  mov eax, edx            # write
  syscall
  jmp reset
comment:
  call read
  cmp al, 10              # end of line
  jne comment
  jmp next
read:
  mov edi, ebx
  xor eax, eax            # read
  syscall
  test eax, eax
  jz exit
  mov al, [rsi]
  ret
exit:
  push 60
  pop rax                 # exit
  xor edi, edi
  syscall
