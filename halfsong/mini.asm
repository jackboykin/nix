# mini OUT IN...: a small part of C to a program.
#
#   enum { A, B = 5, C };          long f(long a, char *b);
#   long n; char *s; char t[N];    long f(long a, char *b) { ... }
#   { } if else while break continue return, locals, expressions
#
# Every value is 64 bits, signed. Only what an index reaches has a size: a byte
# through a char * or a char [], else 8. It reads its source twice, as asm does.
#
#   rsi  source            r12  the word at hand: its text
#   rdi  result            r13  its length
#   rbx  end of the names  r14  its kind: 0 a sign, 1 a name, 2 a number, 3 a string
#   rbp  next free memory  r15  its value, for a number
#   r8   how a function    r9   its first 8 letters, nothing if it has more
#        finds its caller  r10  next free local
#                          r11  where break goes; continue goes 5 further

# instructions
=add_al, 04
=add_eax, 05
=add_eax,2 83C002
=add_eax,3 83C003
=add_eax,4 83C004
=add_r10,2 4983C202
=add_r15,rax 4901C7
=add_rax,7 4883C007
=add_rbp,8 4883C508
=add_rbp,rax 4801C5
=add_rbx,32 4883C320
=add_rdi,4 4883C704
=add_rdx,16 4883C210
=add_rsi,2 4883C602
=add_rsi,rax 4801C6
=and_eax,7 83E007
=and_rax,-8 4883E0F8
=call E8
=cmp_[rax+8],r13 4C396808
=cmp_ah, 80FC
=cmp_al, 3C
=cmp_al,ah 38E0
=cmp_byte_[rax],0 803800
=cmp_byte_[rsi], 803E
=cmp_cl, 80F9
=cmp_dword_[rdx],0 833A00
=cmp_eax,2 83F802
=cmp_eax,4 83F804
=cmp_eax,5 83F805
=cmp_eax,[rsp] 3B0424
=cmp_edx,1 83FA01
=cmp_r10d,64 4183FA40
=cmp_r13d,8 4183FD08
=cmp_r14d,1 4183FE01
=cmp_r14d,2 4183FE02
=cmp_r14d,3 4183FE03
=cmp_r9, 4981F9
=cmp_r9,rax 4939C1
=cmp_r9d, 4181F9
=cmp_r9d,[rdx] 443B0A
=cmp_rax, 483D
=cmp_rax,r9 4C39C8
=cmp_rcx,r9 4C39C9
=dec_rsi 48FFCE
=imul_r15,rdx 4C0FAFFA
=inc_byte_[rax] FE00
=inc_dword_[rsp] FF0424
=inc_eax FFC0
=inc_r10 49FFC2
=inc_r11 49FFC3
=inc_r14d 41FFC6
=inc_rsi 48FFC6
=ja 0F87
=jae 0F83
=jb 0F82
=jbe 0F86
=je 0F84
=jmp E9
=jne 0F85
=lea_r11,[rdi-0x1C00001] 4C8D9FFFFF3FFE
=lea_r12,[rsi-1] 4C8D66FF
=lea_r8,[r10*8+8] 4E8D04D508000000
=lea_rax,[rcx+0x1BFFFFC] 488D81FCFFBF01
=lea_rcx,[r11+5] 498D4B05
=lea_rcx,[rdi-0x1C00000] 488D8F000040FE
=lea_rsi,[rdx+6] 488D7206
=lodsb AC
=mov_[rax],ecx 8908
=mov_[rax],rbx 488918
=mov_[rbx+16],rax 48894310
=mov_[rbx+24],rcx 48894B18
=mov_[rbx+8],r13 4C896B08
=mov_[rbx],r12 4C8923
=mov_ah,[rsi] 8A26
=mov_al, B0
=mov_al,[rsi-1] 8A46FF
=mov_al,[rsi] 8A06
=mov_dword_[rsp], C70424
=mov_eax, B8
=mov_eax,[rsp] 8B0424
=mov_eax,edx 89D0
=mov_eax,r8d 4489C0
=mov_ebp, BD
=mov_ebx, BB
=mov_ebx,edi 89FB
=mov_ecx, B9
=mov_ecx,eax 89C1
=mov_ecx,edi 89F9
=mov_edi, BF
=mov_edx, BA
=mov_edx,[rax+16] 8B5010
=mov_edx,ebx 89DA
=mov_esi, BE
=mov_r11,rax 4989C3
=mov_r12d, 41BC
=mov_r13,rsi 4989F5
=mov_r13d, 41BD
=mov_r14d, 41BE
=mov_r15d,eax 4189C7
=mov_r9,[r12] 4D8B0C24
=mov_rax, 48B8
=mov_rax,[rax+24] 488B4018
=mov_rax,r15 4C89F8
=mov_rax,rbx 4889D8
=mov_rcx, 48B9
=mov_rcx,[rax+24] 488B4818
=mov_rcx,r10 4C89D1
=mov_rcx,r11 4C89D9
=mov_rcx,r13 4C89E9
=mov_rcx,r15 4C89F9
=mov_rcx,rbp 4889E9
=mov_rdi,[rax] 488B38
=mov_rsi,r12 4C89E6
=movzx_eax,al 0FB6C0
=movzx_eax,byte_[rdx+4] 0FB64204
=movzx_ecx,byte_[rdx+5] 0FB64A05
=movzx_r9d,al 440FB6C8
=movzx_r9d,ax 440FB7C8
=neg_eax F7D8
=neg_r8 49F7D8
=neg_rax 48F7D8
=or_al, 0C
=or_cl, 80C9
=pop_r11 415B
=pop_r12 415C
=pop_r13 415D
=pop_r9 4159
=pop_rax 58
=pop_rbp 5D
=pop_rbx 5B
=pop_rcx 59
=pop_rdi 5F
=pop_rdx 5A
=pop_rsi 5E
=push_0 6A00
=push_1 6A01
=push_2 6A02
=push_60 6A3C
=push_r11 4153
=push_r12 4154
=push_r13 4155
=push_r9 4151
=push_rax 50
=push_rbp 55
=push_rbx 53
=push_rcx 51
=push_rdi 57
=push_rdx 52
=push_rsi 56
=rep_movsb F3A4
=repe_cmpsb F3A6
=ret C3
=shl_eax,3 C1E003
=shl_ecx,3 C1E103
=shl_r9,cl 49D3E1
=shl_rax,3 48C1E003
=shr_r9,cl 49D3E9
=stc F9
=stosb AA
=stosd AB
=stosq 48AB
=sub_al, 2C
=sub_cl, 80E9
=sub_ebx, 81EB
=sub_ecx,4 83E904
=sub_ecx,eax 29C1
=sub_ecx,r13d 4429E9
=sub_r13,r12 4D29E5
=sub_rax,32 4883E820
=sub_rcx,rdi 4829F9
=syscall 0F05
=test_al,al 84C0
=test_byte_[rsp], F60424
=test_eax,eax 85C0
=test_ecx,ecx 85C9
=test_edx,edx 85D2
=test_rax,rax 4885C0
=test_rdi,rdi 4885FF
=xchg_[rsp],rsi 48873424
=xchg_ecx,eax 91
=xchg_edi,eax 97
=xor_eax,eax 31C0
=xor_ecx,ecx 31C9
=xor_edi,edi 31FF
=xor_esi,esi 31F6
=xor_r10d,r10d 4531D2
=xor_r11d,r11d 4531DB
=xor_r14d,r14d 4531F6
=xor_r15d,r15d 4531FF
=xor_r9d,r9d 4531C9

:start
  pop_rax pop_rax pop_rbp            # argc, our own name, file to write
  mov_esi, 00000001                  # the source goes to 1000000
:load
  pop_rdi test_rdi,rdi je @loaded
  push_rsi xor_esi,esi push_2 pop_rax syscall
  xchg_edi,eax pop_rsi
:load_more
  mov_edx, 00001000 xor_eax,eax syscall
  add_rsi,rax test_eax,eax jne @load_more
  jmp @load
:loaded
  push_rbp
  mov_ebx, 00000003                  # names, 32 bytes each: text, length, kind, value
  call @pass
  mov_eax, &second inc_byte_[rax]
  call @pass
  mov_ebx,edi sub_ebx, 00000002      # the header is our own, but for the size
  mov_esi, 00004000 mov_edi, 00000002 mov_ecx, 78000000 rep_movsb
  mov_eax, 60000002 mov_[rax],rbx
  pop_rdi mov_esi, 41020000 mov_edx, ED010000 push_2 pop_rax syscall
  xchg_edi,eax mov_esi, 00000002 mov_edx,ebx push_1 pop_rax syscall
  xor_edi,edi
:exit
  push_60 pop_rax syscall
:fail                                # show where
  push_2 pop_rdi mov_rsi,r12 mov_edx, 50000000 push_1 pop_rax syscall
  push_1 pop_rdi jmp @exit
:second 00


# ---- the whole source

:pass
  mov_esi, 00000001 mov_edi, 78000002
  mov_ebp, 00000002                  # memory starts at 2000000
  call @emit 0C 488B0424 488D4C2408 50 51 E8      # main(argc, argv)
  mov_r12d, &main mov_r13d, 04000000 call @find
  xor_ecx,ecx test_rax,rax je @pass_main
  mov_rcx,[rax+24]
:pass_main
  call @distance
  call @emit 07 89C7 6A3C 58 0F05                 # exit(what it returns)
  call @next
:outside
  cmp_r9, 00000000 je @return
  mov_rax, "enum" 00000000 cmp_rax,r9 je @enum
  call @type push_rax
  push_r12 push_r13 call @next pop_r13 pop_r12    # the name, but one sign further
  cmp_r9d, "(" 000000 je @function
  cmp_r9d, "[" 000000 je @array
  pop_rax add_eax,3 mov_rcx,rbp call @add
  add_rbp,8
  call @expect ";"
  jmp @outside
:array
  pop_rax push_rax add_eax,4 mov_rcx,rbp call @add
  call @next call @constant push_rax call @expect "]"
  pop_rax pop_rcx test_ecx,ecx jne @array_bytes
  shl_rax,3
:array_bytes
  add_rax,7 and_rax,-8 add_rbp,rax
  call @expect ";"
  jmp @outside
:main "main"

:enum
  call @next call @expect "{"
  xor_r11d,r11d
:enum_next
  push_r12 push_r13 call @next pop_r13 pop_r12
  cmp_r9d, "=" 000000 jne @enum_add
  push_r12 push_r13 call @next call @constant pop_r13 pop_r12
  mov_r11,rax
:enum_add
  xor_eax,eax mov_rcx,r11 call @add
  inc_r11
  cmp_r9d, "," 000000 jne @enum_end
  call @next
  cmp_r9d, "}" 000000 jne @enum_next
:enum_end
  call @expect "}" call @expect ";"
  jmp @outside

:function
  pop_rax push_rbx
  mov_eax, 01000000 lea_rcx,[rdi-0x1C00000] call @add
  xor_r10d,r10d
  call @next
:parameter
  cmp_r9d, ")" 000000 je @parameters
  call @type
  cmp_r14d,1 jne @parameters         # (void)
  add_eax,2 mov_rcx,r10 call @add
  inc_r10
  call @next
  cmp_r9d, "," 000000 jne @parameters
  call @next jmp @parameter
:parameters
  call @expect ")"
  cmp_r9d, ";" 000000 je @prototype
  # The caller pushed the first argument first: rbp points at it, the others,
  # the way back, its rbp and our locals follow downwards, 8 bytes each.
  lea_r8,[r10*8+8]
  call @emit 05 55 488DAC24 mov_eax,r8d stosd
  call @emit 07 4881EC00020000
  neg_r8 add_r10,2
  call @statement
  call @leave
  pop_rbx add_rbx,32
  jmp @outside
:prototype
  pop_rbx call @next jmp @outside

:leave
  call @emit 03 488DA5 mov_eax,r8d stosd
  call @emit 02 5DC3
:return
  ret


# ---- statements

:statement
  cmp_r9d, "{" 000000 je @block
  cmp_r9d, ";" 000000 je @next
  mov_rax, "if" 000000000000 cmp_rax,r9 je @if
  mov_rax, "while" 000000 cmp_rax,r9 je @while
  mov_rax, "return" 0000 cmp_rax,r9 je @leaving
  mov_rax, "break" 000000 cmp_rax,r9 je @break
  mov_rax, "continue" cmp_rax,r9 je @continue
  mov_rax, "long" 00000000 cmp_rax,r9 je @local
  mov_rax, "char" 00000000 cmp_rax,r9 je @local
  call @expression
:semicolon
  call @expect ";" ret

:block
  call @next
:block_next
  cmp_r9d, "}" 000000 je @next
  call @statement
  jmp @block_next

:condition                           # ( ... ), then a jump if it is false
  call @next call @expect "("
  call @expression call @expect ")"
  call @emit 05 4885C0 0F84 ret

:if
  call @condition push_rdi stosd
  call @statement
  mov_rax, "else" 00000000 cmp_rax,r9 jne @if_end
  call @next
  call @emit 01 E9 pop_rax push_rdi stosd call @land
  call @statement
:if_end
  pop_rax jmp @land

:while                               # jmp top; out: jmp end; top: if false, jmp out
  push_r11
  call @emit 06 E905000000 E9
  lea_r11,[rdi-0x1C00001] push_rdi stosd
  call @condition mov_rcx,r11 call @distance
  call @statement
  call @emit 01 E9 lea_rcx,[r11+5] call @distance
  pop_rax call @land
  pop_r11 ret

:break
  mov_rcx,r11 jmp @leap
:continue
  lea_rcx,[r11+5]
:leap
  push_rcx call @emit 01 E9 pop_rcx call @distance
  call @next jmp @semicolon

:leaving
  call @next
  cmp_r9d, ";" 000000 je @leaving_now
  call @expression
:leaving_now
  call @leave jmp @semicolon

:local
  call @type
  add_eax,2 mov_rcx,r10 inc_r10
  cmp_r10d,64 ja @fail
  push_rcx call @add pop_rcx
  push_rcx call @next pop_rcx
  cmp_r9d, "=" 000000 jne @semicolon
  push_rcx call @next call @expression
  call @emit 03 488985 pop_rax neg_rax shl_eax,3 stosd
  jmp @semicolon


# ---- expressions, leaving their value in rax

:expression
  xor_eax,eax
:binary                              # eax: the loosest operator to take
  push_rax
  call @unary
:binary_next
  mov_edx, &operators
:binary_find
  cmp_r9d,[rdx] je @binary_found
  add_rdx,16 cmp_dword_[rdx],0 jne @binary_find
:binary_done
  pop_rax ret
:binary_found
  movzx_eax,byte_[rdx+4]
  cmp_eax,[rsp] jb @binary_done
  push_rdx push_rax call @next pop_rax
  cmp_eax,2 jbe @shortcut
  push_rax call @emit 01 50 pop_rax
  inc_eax call @binary
  call @emit 04 4889C1 58
:binary_emit
  pop_rdx push_rsi
  lea_rsi,[rdx+6] movzx_ecx,byte_[rdx+5] rep_movsb
  pop_rsi jmp @binary_next
:shortcut                            # 1 is ||, 2 is &&: the left may decide
  push_rax call @emit 04 4885C0 0F pop_rax
  push_rax neg_eax add_eax, 86000000 stosb pop_rax
  push_rdi add_rdi,4
  inc_eax call @binary
  pop_rax call @land
  jmp @binary_emit

:operators                           # sign, strength, length, code: rax by rcx
  "||" 0000 01 09 4885C0 0F95C0 0FB6C0 00
  "&&" 0000 02 09 4885C0 0F95C0 0FB6C0 00
  "|" 000000 03 03 4809C8 00000000000000
  "^" 000000 04 03 4831C8 00000000000000
  "&" 000000 05 03 4821C8 00000000000000
  "==" 0000 06 09 4839C8 0F94C0 0FB6C0 00
  "!=" 0000 06 09 4839C8 0F95C0 0FB6C0 00
  "<" 000000 07 09 4839C8 0F9CC0 0FB6C0 00
  ">" 000000 07 09 4839C8 0F9FC0 0FB6C0 00
  "<=" 0000 07 09 4839C8 0F9EC0 0FB6C0 00
  ">=" 0000 07 09 4839C8 0F9DC0 0FB6C0 00
  "<<" 0000 08 03 48D3E0 00000000000000
  ">>" 0000 08 03 48D3F8 00000000000000
  "+" 000000 09 03 4801C8 00000000000000
  "-" 000000 09 03 4829C8 00000000000000
  "*" 000000 0A 04 480FAFC1 000000000000
  "/" 000000 0A 05 4899 48F7F9 0000000000
  "%" 000000 0A 07 4899 48F7F9 4892 000000
  00000000

:unary
  cmp_r14d,1 je @name
  cmp_r14d,2 je @number
  cmp_r14d,3 je @string
  cmp_r9d, "(" 000000 je @inner
  cmp_r9d, "-" 000000 je @minus
  cmp_r9d, "!" 000000 je @not
  cmp_r9d, "~" 000000 jne @fail
  call @next call @unary call @emit 03 48F7D0 ret
:minus
  call @next call @unary call @emit 03 48F7D8 ret
:not
  call @next call @unary call @emit 09 4885C0 0F94C0 0FB6C0 ret
:inner
  call @next call @expression call @expect ")" ret
:number
  mov_rcx,r15
:value
  push_rcx call @emit 02 48B8 pop_rax stosq
  jmp @next

:string                              # call over it: that leaves its address
  call @emit 01 E8 push_rdi stosd
:string_next
  lodsb
  cmp_al, 22 je @string_end
  call @letter stosb
  jmp @string_next
:string_end
  xor_eax,eax stosb
  pop_rax call @land
  call @emit 01 58
  jmp @next

:name
  call @find test_rax,rax je @unknown
  mov_edx,[rax+16] mov_rcx,[rax+24]
  test_edx,edx je @value
  cmp_edx,1 je @called
  push_rdx
  mov_eax,edx and_eax,7 cmp_eax,2 je @name_local
  push_rcx call @emit 03 48C7C0 pop_rax stosd
  jmp @name_next
:name_local
  push_rcx call @emit 03 488D85 pop_rax neg_rax shl_eax,3 stosd
:name_next                           # rax: its address
  call @next
  cmp_r9d, "[" 000000 jne @name_end
  mov_eax,[rsp] and_eax,7 cmp_eax,4 je @index
  call @emit 03 488B00               # a pointer: what it holds
:index
  call @emit 01 50
  call @next call @expression call @expect "]"
  call @emit 01 59
  test_byte_[rsp], 08 jne @index_byte
  call @emit 04 488D04C1 mov_dword_[rsp], 02000000 jmp @name_end
:index_byte
  call @emit 04 488D0401 mov_dword_[rsp], 05000000
:name_end                            # 5: a byte, 4: an array, else 8 bytes
  cmp_r9d, "=" 000000 je @assign
  pop_rax and_eax,7
  cmp_eax,4 je @return
  cmp_eax,5 je @load_byte
  call @emit 03 488B00 ret
:load_byte
  call @emit 04 480FB600 ret
:assign
  call @emit 01 50
  call @next call @expression
  call @emit 01 59
  pop_rax and_eax,7
  cmp_eax,5 je @store_byte
  call @emit 03 488901 ret
:store_byte
  call @emit 02 8801 ret

:unknown                             # a function further on, or a mistake
  mov_eax, &second cmp_byte_[rax],0 jne @unknown_yet
  xor_ecx,ecx jmp @called
:unknown_yet
  mov_rax, "sys" 0000000000 cmp_rax,r9 jne @fail
  xor_ecx,ecx
:called
  push_r9 push_rcx call @next call @expect "("
  push_0
  jmp @argument
:argument_next
  call @expect ","
:argument
  cmp_r9d, ")" 000000 je @call_end
  call @expression call @emit 01 50
  inc_dword_[rsp]
  cmp_r9d, ")" 000000 jne @argument_next
:call_end
  call @next
  pop_rdx pop_rcx pop_r9
  mov_rax, "sys" 0000000000 cmp_rax,r9 je @call_kernel
  push_rdx push_rcx call @emit 01 E8 pop_rcx call @distance
  call @emit 03 4881C4 pop_rax shl_eax,3 stosd
  jmp @again
:call_kernel                         # sys(number, a, b, c)
  call @emit 06 5A5E5F58 0F05
:again                               # r9 was lost, read the word again
  mov_rsi,r12 jmp @next


# ---- names

:type                                # after it, eax: 8 if it reaches bytes
  xor_eax,eax
  mov_rcx, "char" 00000000 cmp_rcx,r9 jne @type_known
  mov_al, 08
:type_known
  push_rax call @next pop_rax
  cmp_r9d, "*" 000000 jne @return
  push_rax call @next pop_rax
  cmp_r9d, "*" 000000 jne @return
  xor_eax,eax jmp @type_known

:constant                            # rax: a number, or the name of one
  mov_rax,r15
  cmp_r14d,2 je @constant_end
  call @find test_rax,rax je @fail
  mov_rax,[rax+24]
:constant_end
  push_rax call @next pop_rax ret

:add                                 # the word at hand: kind eax, value rcx
  mov_[rbx],r12 mov_[rbx+8],r13
  mov_[rbx+16],rax mov_[rbx+24],rcx
  add_rbx,32 ret

:find                                # rax: where it is, the newest first, or 0
  mov_rax,rbx
:find_next
  sub_rax,32
  cmp_rax, 00000003 jb @find_none
  cmp_[rax+8],r13 jne @find_next
  push_rsi push_rdi mov_rsi,r12 mov_rdi,[rax] mov_rcx,r13
  repe_cmpsb pop_rdi pop_rsi jne @find_next
  ret
:find_none
  xor_eax,eax ret


# ---- writing

:emit                                # the bytes after the call; the first says how many
  xchg_[rsp],rsi
  xor_eax,eax lodsb xchg_ecx,eax rep_movsb
  xchg_[rsp],rsi ret
:distance                            # how far rcx is from here
  sub_rcx,rdi lea_rax,[rcx+0x1BFFFFC] stosd ret
:land                                # the jump at rax comes here
  mov_ecx,edi sub_ecx,eax sub_ecx,4 mov_[rax],ecx ret


# ---- reading

:expect                              # the sign after the call
  xchg_[rsp],rsi
  xor_eax,eax lodsb
  xchg_[rsp],rsi
  cmp_r9,rax jne @fail
:next
  lodsb
  test_al,al je @next_end
  cmp_al, 20 jbe @next
  cmp_al, "/" jne @next_word
  cmp_byte_[rsi], "/" jne @next_word
:remark
  lodsb cmp_al, 0A jne @remark
  jmp @next
:next_end
  dec_rsi
  xor_r9d,r9d xor_r14d,r14d ret
:next_word
  lea_r12,[rsi-1]
  xor_r9d,r9d xor_r14d,r14d xor_r15d,r15d
  cmp_al, 22 je @next_string
  cmp_al, 27 je @next_letter
  mov_ecx,eax sub_cl, 30 cmp_cl, 0A jb @next_number
  call @part jb @next_name
  movzx_r9d,al                       # a sign, of one letter or two
  mov_ah,[rsi]
  cmp_ah, "=" jne @next_double
  cmp_al, "=" je @next_two
  cmp_al, "!" je @next_two
  cmp_al, "<" je @next_two
  cmp_al, ">" je @next_two
  ret
:next_double
  cmp_al,ah jne @return
  cmp_al, "&" je @next_two
  cmp_al, "|" je @next_two
  cmp_al, "<" je @next_two
  cmp_al, ">" jne @return
:next_two
  movzx_r9d,ax inc_rsi ret
:next_name
  inc_r14d
:next_name_more
  mov_al,[rsi] call @part jae @next_name_end
  inc_rsi jmp @next_name_more
:next_name_end
  mov_r13,rsi sub_r13,r12
  cmp_r13d,8 ja @return
  mov_ecx, 08000000 sub_ecx,r13d shl_ecx,3
  mov_r9,[r12] shl_r9,cl shr_r9,cl ret
:next_string
  mov_r14d, 03000000 ret
:next_letter
  mov_r14d, 02000000
  xor_eax,eax lodsb call @letter mov_r15d,eax
  lodsb cmp_al, 27 jne @fail
  ret
:next_number
  mov_r14d, 02000000 mov_edx, 0A000000
  cmp_al, "0" jne @digit
  cmp_byte_[rsi], "x" jne @digit
  add_rsi,2 mov_al,[rsi-1] mov_edx, 10000000
:digit
  sub_al, "0" cmp_al, 0A jb @digit_known
  or_al, 20 sub_al, 31 cmp_al, 06 jae @digit_none
  add_al, 0A
:digit_known
  imul_r15,rdx movzx_eax,al add_r15,rax
  lodsb jmp @digit
:digit_none                          # an L may follow, it means nothing here
  dec_rsi cmp_byte_[rsi], "L" jne @return
  inc_rsi ret

:part                                # carry: al may be in a name
  cmp_al, "_" je @part_yes
  mov_ecx,eax sub_cl, 30 cmp_cl, 0A jb @return
  mov_ecx,eax or_cl, 20 sub_cl, 61 cmp_cl, 1A ret
:part_yes
  stc ret

:letter                              # al: what it stands for, after a backslash
  cmp_al, 5C jne @return
  lodsb
  cmp_al, "n" je @letter_line
  cmp_al, "t" je @letter_tab
  cmp_al, "0" jne @return
  mov_al, 00 ret
:letter_line
  mov_al, 0A ret
:letter_tab
  mov_al, 09 ret
