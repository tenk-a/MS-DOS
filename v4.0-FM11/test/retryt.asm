; RETRYT.COM: copy E:BIG.BIN to E:BIG2.BIN with an INT 24h handler that always answers Retry (dwtest)
        org     100h
        mov     ax, 2524h
        mov     dx, crit
        int     21h
        mov     ax, 3D00h
        mov     dx, src
        int     21h
        jc      fail
        mov     [hs], ax
        mov     ah, 3Ch
        xor     cx, cx
        mov     dx, dst
        int     21h
        jc      fail
        mov     [hd], ax
.lp:    mov     ah, 3Fh
        mov     bx, [hs]
        mov     cx, 4096
        mov     dx, buf
        int     21h
        jc      fail
        or      ax, ax
        jz      .end
        mov     cx, ax
        mov     ah, 40h
        mov     bx, [hd]
        mov     dx, buf
        int     21h
        jc      fail
        jmp     .lp
.end:   mov     ah, 3Eh
        mov     bx, [hd]
        int     21h
        mov     ah, 3Eh
        mov     bx, [hs]
        int     21h
        mov     al, [cnt]
        aam
        add     ax, 3030h
        xchg    al, ah
        mov     [num], ax
        mov     ah, 9
        mov     dx, msg
        int     21h
        mov     ax, 4C00h
        int     21h
fail:   mov     ah, 9
        mov     dx, msgf
        int     21h
        mov     ax, 4C01h
        int     21h

crit:   inc     byte [cs:cnt]
        mov     al, 1
        iret

src:    db      'E:BIG.BIN', 0
dst:    db      'E:BIG2.BIN', 0
msg:    db      'RETRYT done, retries '
num:    db      '00', 13, 10, '$'
msgf:   db      'RETRYT failed', 13, 10, '$'
cnt:    db      0
hs:     dw      0
hd:     dw      0
buf:
