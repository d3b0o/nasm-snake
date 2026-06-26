default rel
global _start
extern printf

section .bss
    frame       resb 600                 ; ( ( rows + 2 ) * ( cols + 3 ) ) + 1          [("+" + cols + "+" + "\n") * rows + "null byte"]
    snake       resb 200                 ; (cols * rows) * 2   xyxyxyxyxy...
    snake_len   resb 1                    ; len of the snake no size.   if len = 2 size = 4bytes
    die         resb 1
    input       resb 1
    apple_y     resb 1 
    apple_x     resb 1
    dir_x       resb 1
    dir_y       resb 1
    random      resb 1
    eated       resb 1
    termios_orig resb 60
    termios_raw  resb 60

section .data
    cols        db 20
    rows        db 10
    sleep_time:
        dq 0          
        dq 140000000            
    clear_screen  db 27, "[H", 27, "[2J", 27, "[3J"  ; strace -e trace=write clear > /dev/null
    clear_len     equ $ - clear_screen
    ; fmt           db "%s", 10, 0

section .text

main:
    push    rbp

    call    init ; initialize vars
    call    enable_raw_mode
.loop_main:                                  ; while != die

    call    build_frame
    call    print_frame
    call    get_user_input
    call    change_dir
    call    move_snake
    call    sleep
    cmp     byte [die], 0
    je      .loop_main
    
    call    disable_raw_mode

    mov     rax, 0                          ; return 0
    pop     rbp
    ret

sleep:
    push    rbp
    mov     rax, 35             
    mov     rdi, sleep_time
    xor     rsi, rsi
    syscall
    pop     rbp
    ret

check_eat:
    push rbp
    xor rax, rax

.check_x:
    mov al, byte [apple_x]
    cmp al, byte [snake]
    jne .done_no

.check_y:
    mov al, byte [apple_y]
    cmp al, byte [snake+1]
    je .done_yes
    jne .done_no

.done_yes:
    mov rax, 1
    jmp .done

.done_no:
    mov rax, 0

.done:
    pop rbp
    ret

move_apple:
    push rbp                              ; TODO check if new pos is snake & check if there are no more possible positions (win)
    
    xor     rdi, rdi
    xor     rsi, rsi

.new_y:
    call    generate_random_byte
    cmp     al, byte [rows]
    jg      .new_y
    cmp     al, 0 
    jle      .new_y

.done_y:
    push    rax
    mov     byte [apple_y], al

.new_x:
    call    generate_random_byte
    cmp     al, byte [cols]
    jg      .new_x
    cmp     al, 0 
    jle      .new_x

.done_x:
    push    rax
    
    mov     byte [apple_x], al
    pop     rsi
    pop     rdi

    ; call    check_apple_in_snake

    ; cmp     rax, 0 
    ; jne     .new_y

.done:
    ; mov     byte [apple_x], dil
    ; mov     byte [apple_y], sil
    pop     rbp
    ret
;
; check_apple_in_snake:
;                                   ; recives new_x via rdi, and new_y via rsi
;     push    rbp
;
;     mov     rcx, 0
;
; .check_x:
;     cmp     byte [snake+rcx], 0          ; no more boyd end of iteration 
;     je      .done_ok
;
;     cmp     byte [snake+rcx], dil        ; compare current iteration body with new_x
;     jne     .next
;
; .check_y:
;     cmp     byte [snake+rcx+1], sil      ; compare current iteration body with new_y
;     je      .done_bad
;
; .next:
;     add     rcx, 2
;     jmp     .check_x
;
; .done_bad:                             ; return 1 if apple IN the same pos as snake
;     mov     rax, 1    
;     jmp     .end
;
; .done_ok:
;     mov     rax, 0                      ; return 0 if apple NOT IN the same pos as snake
;
; .end:
;     pop     rbp
;     ret

generate_random_byte:           ; returns random byte via rax
                                  ; getrandom syscall
    push    rbp

    xor     rdx, rdx

    mov     rax, 318
    mov     rdi, random
    mov     rsi, 1

    syscall

    xor     rax, rax
    mov     al, byte [random]

    pop     rbp
    ret

change_dir:                       ; TODO CHECK POSSIBLE MOVE    no move if oposite dir    (s->body[0].x + mx == s->body[1].x && s->body[0].y + my == s->body[1].y)
    push    rbp
    
    cmp     byte [input], 'a'
    je      .left

    cmp     byte [input], 'd'
    je      .right
    
    cmp     byte [input], 'w'
    je      .up

    cmp     byte [input], 's'
    je      .down

    jne     .done    ; else skip

.left:
    mov     byte[dir_x], -1       
    mov     byte[dir_y], 0
    jmp     .done

.right:
    mov     byte[dir_x], 1        
    mov     byte[dir_y], 0
    jmp     .done

.down:
    mov     byte[dir_x], 0      
    mov     byte[dir_y], 1 
    jmp     .done

.up:
    mov     byte[dir_x], 0    
    mov     byte[dir_y], -1
    jmp     .done

.done:

    pop     rbp
    ret

move_snake:
    push    rbp

    xor     rcx, rcx 
    mov     cl, byte [snake_len]

.save_tail:
    xor rax, rax
    xor rbx, rbx

    mov al, byte [snake_len]
    ; shl al, 1
    imul rax, 2
    mov bl, byte [snake+rax]   ; save x
    push rbx
    mov bl, byte [snake+rax+1] ; save y
    push rbx
    
.loop:
    cmp     cl, 0
    je      .done
    cmp     cl, 1
    je      .head
    jne     .tail

.head:
    ; dec   byte [snake+1]          ; move left
    ; inc byte [snake +1]           ; move right                ; manual
    ; inc byte [snake]              ; move down
    ; dec     byte [snake]          ; move up
    xor rax, rax 
    xor rbx, rbx

    mov     al, byte[snake]          ; x
    mov     bl, byte[snake+1]        ; y

    add     al, byte [dir_x]         ; x + dir_x = new_x                                 ; with dir
    add     bl, byte [dir_y]         ; y + dir_y = new_y

    cmp     al, 0 
    je      .die 
    cmp     bl, 0 
    je      .die 

    cmp     al, byte [cols]
    jg      .die 
    cmp     bl, byte [rows]
    jg      .die 

.move_head:

    mov     byte [snake], al        ; x = new_x
    mov     byte [snake+1], bl      ; y = new_y

    jmp     .done

.tail:
    xor     rdi, rdi
    mov     dil, cl 

    shl    rdi, 1             ; curret tail x OFFSET in snake array
    dec     rdi
    mov     rsi, rdi 

    sub     rsi, 2              ; next tail x OFFSET in snake array

    mov     al, byte [snake+rsi]
    mov     byte [snake + rdi], al
    
    dec     rsi                         ; current tail y OFFSET in snake array
    dec     rdi                         ; next    tail y OFFSET in snake array

    mov     al, byte [snake+rsi]
    mov     byte [snake + rdi], al

    dec     cl
    jmp     .loop

.die:
    mov     byte [die], 1

.done:
    call check_eat
    pop rdi
    pop rsi
    cmp rax, 0
    je .done2

.new_apple:
    call add_body
    call move_apple

.done2:
    pop     rbp
    ret

add_body: ; recives rdi, new x        rsi, new y
    push    rbp
    
    xor     rax, rax
    
    mov     al, byte [snake_len]
    add     al, 1                   ; snake_len++
    mov     byte [snake_len], al

    imul    rax, 2

    mov     byte [snake+rax], dil
    mov     byte [snake+rax+1], sil

    

    pop rbp
    ret

get_user_input:
    push    rbp
    
    mov     byte [input], 0

    mov     rax, 0
    mov     rdi, 0
    mov     rsi, input
    mov     rdx, 1
    syscall

    pop     rbp
    ret

build_frame:
    push    rbp
    
    xor     rdi, rdi            
    call    draw_box_line   ; top line

    mov     rdi, rax
    call    draw_box  
    
    mov     rdi, rax
    call    draw_box_line   ; bottom line
    
    call    draw_apple
    call    draw_snake

    pop     rbp
    ret

draw_box_line:                    ; recives as first argument de iteration point of the frame
    push    rbp
    mov     rcx, rdi
    xor     rdi, rdi
    mov     [frame+rcx], '+'
    inc     rcx

.loop1:                         
    mov     [frame+rcx], '-'    
    inc     rcx                   ; rcx frame iteration 
    inc     dil                   ; rdi colum iteration
    cmp     dil, byte [cols]    
    jne     .loop1              
                                
    mov     [frame+rcx], '+'    
    inc     rcx                 
    mov     [frame+rcx], 0xa    
    inc     rcx                 

    mov     rax, rcx            ; returns the iteration point of the frame
    pop     rbp
    ret

draw_box:
    push    rbp

    mov     rcx, rdi        ; recives as first argument de iteration point of the frame 
    xor     rdi, rdi

.out_loop:
    cmp     dil, byte [rows]              ; rsi = iteration inner looop   rsi = y     (cols)
    je      .done
    inc     rdi                           ; rdi = iteration out loop      rdi = x     (rows) 
    mov     [frame+rcx], '|'
    inc     rcx

    xor     rsi, rsi
    
.inner_loop:
    mov     [frame+rcx], ' '
    inc     rcx

    inc     rsi
    cmp     sil, byte [cols]
    jne     .inner_loop
    je      .inner_loop_done

.inner_loop_done:
    mov     [frame+rcx], '|'
    inc     rcx

    mov     [frame+rcx], 0x0a
    inc     rcx
    
    jmp .out_loop

.done:
    
    mov     rax, rcx            ; returns the iteration point of the frame
    pop     rbp
    ret

draw_apple:
    push    rbp

    xor     rax, rax
    xor     rcx, rcx

    mov     al, byte [cols]                 ; header number of cols plus "+" and plus "\n". resume: the width of bytes in a line frame
    add     rax, 3

    mov     cl, byte [apple_y]              ; len default line (| ... |) * y + x
    imul    rcx, rax 
    add     cl, byte [apple_x]
    
    mov     [frame+rcx], 'a' 

    
    pop     rbp
    ret

draw_snake:
    push    rbp

    xor     rax, rax
    xor     rcx, rcx
    
    mov     al, byte [cols]                 ; header number of cols plus "+" and plus "\n". resume: the width of bytes in a line frame
    add     rax, 3

.loop:
    cmp     byte [snake+rcx], 0 
    je      .done

    mov     dil, byte [snake+rcx+1] 
    imul    rdi, rax 
    add     dil, byte [snake+rcx] 
    
    cmp     rcx, 0 
    jne     .body

.head:
    cmp     byte [dir_x], -1
    je      .head_left 

    cmp     byte [dir_x], 1 
    je      .head_right

    cmp     byte [dir_y], -1
    je      .head_up 

    cmp     byte [dir_y], 1 
    je      .head_down

.head_up:
    mov     [frame+rdi], '^'
    jmp .return_loop

.head_down:
    mov     [frame+rdi], 'v'
    jmp .return_loop

.head_left:
    mov     [frame+rdi], '<'
    jmp .return_loop

.head_right:
    mov     [frame+rdi], '>'
    jmp .return_loop


.body:
    mov     [frame+rdi], 's'

.return_loop:
    add     rcx, 2
    jmp     .loop

.done:

    pop     rbp
    ret

print_frame:
    push    rbp

    mov     rax, 1              ; write
    mov     rdi, 1
    mov     rsi, clear_screen
    mov     rdx, clear_len
    syscall

    mov     rax, 1
    mov     rdi, 1
    mov     rsi, frame
    mov     rdx, 600
    syscall

    pop     rbp
    ret



init:
    push    rbp

    mov     byte[die], 0

    mov     byte[dir_x], 1        ; right
    mov     byte[dir_y], 0
    ; mov     byte[dir_x], -1       ; left
    ; mov     byte[dir_y], 0
    ; mov     byte[dir_x], 0        ; up
    ; mov     byte[dir_y], -1
    ; mov     byte[dir_x], 0        ; down
    ; mov     byte[dir_y], 1

    mov     byte[apple_x], 4         ; manual
    mov     byte[apple_y], 3

    ; call    move_apple                  ; auto random

    mov     byte[snake], 4            ; snake head x cord 
    mov     byte[snake+1], 4          ; snake head y cord
    mov     byte[snake+2], 4          ; snake tail 1 x cord
    mov     byte[snake+3], 5          ; snake tail 1 y cord
    mov     byte[snake+4], 4          ; snake tail 2 x cord
    mov     byte[snake+5], 6          ; snake tail 2 y cord

    mov     byte[snake_len], 3

    mov     byte[eated], 0

    pop     rbp
    ret

enable_raw_mode:
    push    rbp

    mov     rax, 16
    mov     rdi, 0
    mov     rsi, 0x5401
    mov     rdx, termios_orig
    syscall

    mov     rax, 16
    mov     rdi, 0
    mov     rsi, 0x5401
    mov     rdx, termios_raw
    syscall

    and     dword [termios_raw + 12], ~0x0A
    mov     byte  [termios_raw + 22], 0
    mov     byte  [termios_raw + 23], 0

    mov     rax, 16
    mov     rdi, 0
    mov     rsi, 0x5402
    mov     rdx, termios_raw
    syscall

    pop     rbp
    ret

disable_raw_mode:
    push    rbp
    mov     rax, 16
    mov     rdi, 0
    mov     rsi, 0x5402
    mov     rdx, termios_orig
    syscall
    pop     rbp
    ret

_start:
    mov     byte [die], 0              ; set die to 0
    call    main

    mov     rdi, rax                   ; exit status code returned by main
    mov     rax, 60
    syscall
