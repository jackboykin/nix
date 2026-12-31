.intel_syntax noprefix
start:
  pop rax                 # argc
  pop rax                 # our own name
  pop rbp                 # file to write
  pop rdi                 # file to read
  push rbp
  xor ebp, ebp            # rbp: may a name be unknown? the first time, yes
  xor esi, esi            # O_RDONLY
  push 2
  pop rax                 # open
  syscall
  xchg edi, eax           # rdi: input
  mov esi, 0x1000000      # rsi: where the source goes
load:
  mov edx, 0x100000
  xor eax, eax            # read
  syscall
  add rsi, rax
  test eax, eax
  jnz load
  mov ebx, 0x3000000      # rbx: end of the names, 24 bytes each: text, length, value
  call pass               # learn the names
  inc ebp                 # and from now on, no
  call pass               # write the bytes
  mov ebx, edi
  sub ebx, 0x2000000      # rbx: size of the result
  mov esi, 0x400000       # our own header serves the result too
  mov edi, 0x2000000
  mov ecx, 0x78
  rep movsb
  mov [0x2000060], rbx    # size in the file
  pop rdi                 # file to write
  mov esi, 0x241          # O_WRONLY | O_CREAT | O_TRUNC
  mov edx, 0x1ED          # rwxr-xr-x
  push 2
  pop rax                 # open
  syscall
  xchg edi, eax
  mov esi, 0x2000000
  mov edx, ebx
  push 1
  pop rax                 # write
  syscall
  xor edi, edi
exit:
  push 60
  pop rax                 # exit
  syscall
fail:
  push 1
  pop rdi
  jmp exit

pass:
  mov esi, 0x1000000      # rsi: source
  mov edi, 0x2000078      # rdi: result, after its header
next:
  lodsb
  test al, al
  jz return
  cmp al, 0x20            # space and below
  jbe next
  cmp al, 0x23            # '#' to the end of the line: a remark
  je skip
  cmp al, 0x22            # '"' to the next one: those bytes
  je string
  call token
  cmp al, 0x3A            # ':name' stands for this address
  je label
  cmp al, 0x3D            # '=name bytes' stands for the bytes after it
  je define
  cmp al, 0x40            # '@name': how far it is from here
  je relative
  cmp al, 0x26            # '&name': its address
  je absolute
  dec rdx                 # none of those, so the first letter counts
  inc ecx
  call find
  jz defined
  mov r8, rdx             # no such name: must be bytes
  call bytes
  jmp next
defined:
  push rsi
  mov r8, rax
  call bytes
  pop rsi
  jmp next
skip:
  lodsb
  cmp al, 10
  jne skip
  jmp next
string:
  lodsb
  cmp al, 0x22
  je next
  stosb
  jmp string
label:
  lea rax, [rdi - 0x1C00000]
  call add
  jmp next
define:
  lea rax, [rsi + 1]
  call add
  jmp skip
relative:
  call find
  jnz unknown
  sub rax, rdi
  add rax, 0x1BFFFFC
  stosd
  jmp next
absolute:
  call find
  jnz unknown
  stosd
  jmp next
unknown:
  test ebp, ebp
  jnz fail
  stosd
  jmp next

token:                    # rdx, rcx: the text at rsi, up to a space
  mov rdx, rsi
token_more:
  inc rsi
  cmp byte ptr [rsi - 1], 0x20
  ja token_more
  dec rsi
  mov rcx, rsi
  sub rcx, rdx
return:
  ret

add:                      # name rdx, rcx is rax
  mov [rbx], rdx
  mov [rbx + 8], rcx
  mov [rbx + 16], rax
  add rbx, 24
  ret

find:                     # rax: what rdx, rcx stands for; zero flag: found
  push rsi
  push rdi
  mov r9d, 0x3000000
find_next:
  cmp r9, rbx
  jae find_none
  cmp [r9 + 8], rcx
  jne find_not
  push rcx
  mov rsi, rdx
  mov rdi, [r9]
  repe cmpsb
  pop rcx
  je find_done
find_not:
  add r9, 24
  jmp find_next
find_none:
  test rbx, rbx           # clears the zero flag
find_done:
  mov rax, [r9 + 16]
  pop rdi
  pop rsi
  ret

bytes:                    # hex pairs from r8 to a space
  mov r9, r8
  mov r8, rsi
  mov rsi, r9
bytes_next:
  call digit
  shl eax, 4
  mov edx, eax
  call digit
  or eax, edx
  stosb
  cmp byte ptr [rsi], 0x20
  ja bytes_next
  mov rsi, r8
  ret
digit:
  xor eax, eax
  lodsb
  sub al, 0x30
  cmp al, 10
  jb return
  sub al, 0x11            # 'A' - '0'
  cmp al, 6
  jae fail
  add al, 10
  ret
