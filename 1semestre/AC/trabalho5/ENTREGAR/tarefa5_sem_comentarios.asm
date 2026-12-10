org 100h

inicio:
    lea dx, [msg_cab]
    call imp_str

ciclo:
    call nova_linha
    lea dx, [msg_prompt]
    call imp_str
    call le_linha

    lea si, [buffer]
    call salta_espacos
    mov al, [si]
    cmp al, 0
    je fim_prog

    call processa
    jmp ciclo

fim_prog:
    lea dx, [msg_fim]
    call imp_str
    mov ah, 4Ch
    mov al, 0
    int 21h

processa:
    mov [addr_ini], si
    call deteta_proto
    jc erro_proto

    mov al, [is_v6]
    cmp al, 0
    je pr_cfg4

    mov ax, 8
    mov [nwords], ax
    lea di, [addr_v]
    call parse_ipv6
    jmp pr_depois_addr

pr_cfg4:
    mov ax, 2
    mov [nwords], ax
    lea di, [addr_v]
    call parse_ipv4

pr_depois_addr:
    jc erro_addr
    mov ax, si
    sub ax, [addr_ini]
    mov [addr_len], ax

    mov al, [si]
    cmp al, '/'
    jne pr_token2

    inc si
    call parse_dec3
    jc erro_pref
    mov [prefixo], ax
    mov al, 1
    mov [fmt_id], al
    jmp pr_fim_pref

pr_token2:
    call salta_espacos
    mov al, [si]
    cmp al, 0
    je erro_sem_pref
    call tipo_token2
    cmp al, 0
    je pr_t2_dec
    cmp al, 1
    je pr_t2_hex

    mov al, [is_v6]
    cmp al, 0
    jne erro_mask_mista
    lea di, [mask_v]
    call parse_ipv4
    jc erro_mask
    jmp pr_t2_m2p

pr_t2_hex:
    mov al, [is_v6]
    cmp al, 0
    je erro_mask_mista
    lea di, [mask_v]
    call parse_ipv6
    jc erro_mask

pr_t2_m2p:
    lea di, [mask_v]
    call masc_para_pref
    jc erro_mask_cont
    mov [prefixo], ax
    mov al, 2
    mov [fmt_id], al
    jmp pr_fim_pref

pr_t2_dec:
    call parse_dec3
    jc erro_pref
    mov [prefixo], ax
    mov al, 3
    mov [fmt_id], al

pr_fim_pref:
    call salta_espacos
    mov al, [si]
    cmp al, 0
    jne erro_lixo

    mov al, [is_v6]
    cmp al, 0
    jne pr_val6
    mov ax, [prefixo]
    cmp ax, 1
    jb erro_pref_v4
    cmp ax, 30
    ja erro_pref_v4
    jmp pr_calc
pr_val6:
    mov ax, [prefixo]
    cmp ax, 128
    ja erro_pref_v6

pr_calc:
    call constroi_mascara
    call calcula
    call imprime_resultado
    ret

erro_proto:
    lea dx, [msg_e_proto]
    call imp_str
    ret
erro_addr:
    lea dx, [msg_e_addr]
    call imp_str
    ret
erro_pref:
    lea dx, [msg_e_pref]
    call imp_str
    ret
erro_sem_pref:
    lea dx, [msg_e_sempr]
    call imp_str
    ret
erro_mask:
    lea dx, [msg_e_mask]
    call imp_str
    ret
erro_mask_cont:
    lea dx, [msg_e_cont]
    call imp_str
    ret
erro_mask_mista:
    lea dx, [msg_e_mista]
    call imp_str
    ret
erro_lixo:
    lea dx, [msg_e_lixo]
    call imp_str
    ret
erro_pref_v4:
    lea dx, [msg_e_p4]
    call imp_str
    ret
erro_pref_v6:
    lea dx, [msg_e_p6]
    call imp_str
    ret

deteta_proto:
    push si
    push ax
dp_loop:
    mov al, [si]
    cmp al, 0
    je dp_sem
    cmp al, ' '
    je dp_sem
    cmp al, 9
    je dp_sem
    cmp al, '/'
    je dp_sem
    cmp al, ':'
    je dp_v6
    cmp al, '.'
    je dp_v4
    inc si
    jmp dp_loop
dp_v6:
    mov al, 1
    mov [is_v6], al
    pop ax
    pop si
    clc
    ret
dp_v4:
    mov al, 0
    mov [is_v6], al
    pop ax
    pop si
    clc
    ret
dp_sem:
    pop ax
    pop si
    stc
    ret

tipo_token2:
    push si
    push bx
    mov bl, 0
tt_loop:
    mov al, [si]
    cmp al, 0
    je tt_fim
    cmp al, ' '
    je tt_fim
    cmp al, 9
    je tt_fim
    cmp al, ':'
    je tt_hex
    cmp al, '.'
    je tt_dot
    inc si
    jmp tt_loop
tt_hex:
    mov bl, 1
    jmp tt_fim
tt_dot:
    mov bl, 2
tt_fim:
    mov al, bl
    pop bx
    pop si
    ret

parse_ipv4:
    push bx
    push cx
    lea bx, [oct]
    mov cx, 4
p4_loop:
    call parse_dec3
    jc p4_err
    cmp ax, 255
    ja p4_err
    mov [bx], al
    inc bx
    dec cx
    jz p4_fim
    mov al, [si]
    cmp al, '.'
    jne p4_err
    inc si
    jmp p4_loop
p4_fim:
    call e_terminador
    jne p4_err
    lea bx, [oct]
    mov ah, [bx]
    mov al, [bx+1]
    mov [di], ax
    mov ah, [bx+2]
    mov al, [bx+3]
    mov [di+2], ax
    pop cx
    pop bx
    clc
    ret
p4_err:
    pop cx
    pop bx
    stc
    ret

parse_ipv6:
    push bx
    push cx
    push dx
    push di
    mov ax, 0
    mov [n_grupos], ax
    mov ax, 0FFFFh
    mov [idx_gap], ax

    mov al, [si]
    cmp al, ':'
    jne p6_loop
    mov al, [si+1]
    cmp al, ':'
    jne p6_err
    add si, 2
    mov ax, 0
    mov [idx_gap], ax
    call e_terminador
    je p6_fim

p6_loop:
    call parse_hex4
    jc p6_err
    mov bx, [n_grupos]
    cmp bx, 8
    jae p6_err
    add bx, bx
    lea dx, [tmp_v]
    add bx, dx
    mov [bx], ax
    mov bx, [n_grupos]
    inc bx
    mov [n_grupos], bx

    mov al, [si]
    cmp al, ':'
    je p6_sep
    call e_terminador
    je p6_fim
    jmp p6_err
p6_sep:
    inc si
    mov al, [si]
    cmp al, ':'
    jne p6_loop
    inc si
    mov ax, [idx_gap]
    cmp ax, 0FFFFh
    jne p6_err
    mov ax, [n_grupos]
    mov [idx_gap], ax
    call e_terminador
    je p6_fim
    jmp p6_loop

p6_fim:
    mov [sv_si], si
    pop di
    push di
    mov ax, 0
    mov bx, di
    mov cx, 8
p6_zera:
    mov [bx], ax
    add bx, 2
    loop p6_zera

    mov ax, [idx_gap]
    cmp ax, 0FFFFh
    jne p6_abrev

    mov ax, [n_grupos]
    cmp ax, 8
    jne p6_err
    lea si, [tmp_v]
    mov bx, di
    mov cx, 8
p6_copia:
    mov ax, [si]
    mov [bx], ax
    add si, 2
    add bx, 2
    loop p6_copia
    jmp p6_ok

p6_abrev:
    mov ax, [n_grupos]
    cmp ax, 7
    ja p6_err
    mov cx, [idx_gap]
    cmp cx, 0
    je p6_dir
    lea si, [tmp_v]
    mov bx, di
p6_esq:
    mov ax, [si]
    mov [bx], ax
    add si, 2
    add bx, 2
    loop p6_esq
p6_dir:
    mov cx, [n_grupos]
    sub cx, [idx_gap]
    cmp cx, 0
    je p6_ok
    mov ax, [idx_gap]
    add ax, ax
    mov bx, ax
    lea si, [tmp_v]
    add si, bx
    mov ax, 8
    sub ax, cx
    add ax, ax
    mov bx, di
    add bx, ax
p6_cdir:
    mov ax, [si]
    mov [bx], ax
    add si, 2
    add bx, 2
    loop p6_cdir
p6_ok:
    mov si, [sv_si]
    pop di
    pop dx
    pop cx
    pop bx
    clc
    ret
p6_err:
    pop di
    pop dx
    pop cx
    pop bx
    stc
    ret

parse_dec3:
    push bx
    push cx
    push dx
    mov ax, 0
    mov ch, 0
pd_loop:
    mov bl, [si]
    cmp bl, '0'
    jb pd_fim
    cmp bl, '9'
    ja pd_fim
    cmp ch, 3
    jae pd_err
    sub bl, '0'
    mov bh, 0
    push bx
    mov bx, 10
    mul bx
    pop bx
    add ax, bx
    inc ch
    inc si
    jmp pd_loop
pd_fim:
    cmp ch, 0
    je pd_err
    pop dx
    pop cx
    pop bx
    clc
    ret
pd_err:
    pop dx
    pop cx
    pop bx
    stc
    ret

parse_hex4:
    push bx
    push cx
    mov ax, 0
    mov ch, 0
ph_loop:
    mov bl, [si]
    cmp bl, '0'
    jb ph_fim
    cmp bl, '9'
    jbe ph_dig
    or bl, 20h
    cmp bl, 'a'
    jb ph_fim
    cmp bl, 'f'
    ja ph_fim
    sub bl, 'a'-10
    jmp ph_add
ph_dig:
    sub bl, '0'
ph_add:
    cmp ch, 4
    jae ph_err
    mov bh, 0
    push bx
    mov cl, 4
    shl ax, cl
    pop bx
    add ax, bx
    inc ch
    inc si
    jmp ph_loop
ph_fim:
    cmp ch, 0
    je ph_err
    pop cx
    pop bx
    clc
    ret
ph_err:
    pop cx
    pop bx
    stc
    ret

e_terminador:
    mov al, [si]
    cmp al, 0
    je et_sim
    cmp al, ' '
    je et_sim
    cmp al, 9
    je et_sim
    cmp al, '/'
    je et_sim
    or al, al
    ret
et_sim:
    cmp al, al
    ret

salta_espacos:
    push ax
se_loop:
    mov al, [si]
    cmp al, ' '
    je se_inc
    cmp al, 9
    je se_inc
    pop ax
    ret
se_inc:
    inc si
    jmp se_loop

masc_para_pref:
    push bx
    push cx
    push dx
    push di
    push bp
    mov bp, 0
    mov bh, 0
    mov dx, [nwords]
m2p_word:
    mov ax, [di]
    add di, 2
    mov cx, 16
m2p_bit:
    shl ax, 1
    jnc m2p_zero
    cmp bh, 0
    jne m2p_erro
    inc bp
    jmp m2p_next
m2p_zero:
    mov bh, 1
m2p_next:
    loop m2p_bit
    dec dx
    jnz m2p_word
    mov ax, bp
    pop bp
    pop di
    pop dx
    pop cx
    pop bx
    clc
    ret
m2p_erro:
    pop bp
    pop di
    pop dx
    pop cx
    pop bx
    stc
    ret

constroi_mascara:
    push ax
    push bx
    push cx
    push dx
    push di
    lea di, [mask_v]
    mov dx, [nwords]
    mov bx, [prefixo]
cm_loop:
    mov ax, 0
    cmp bx, 0
    jle cm_store
    cmp bx, 16
    jge cm_cheio
    mov cl, 16
    sub cl, bl
    mov ax, 0FFFFh
    shl ax, cl
    jmp cm_store
cm_cheio:
    mov ax, 0FFFFh
cm_store:
    mov [di], ax
    add di, 2
    sub bx, 16
    dec dx
    jnz cm_loop
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    ret

calcula:
    push ax
    push bx
    push cx
    push si
    push di
    lea si, [addr_v]
    lea di, [mask_v]
    lea bx, [net_v]
    mov cx, [nwords]
calc_and:
    mov ax, [si]
    and ax, [di]
    mov [bx], ax
    add si, 2
    add di, 2
    add bx, 2
    loop calc_and

    lea si, [net_v]
    lea di, [mask_v]
    lea bx, [bc_v]
    mov cx, [nwords]
calc_or:
    mov ax, [di]
    not ax
    or ax, [si]
    mov [bx], ax
    add si, 2
    add di, 2
    add bx, 2
    loop calc_or
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret

inc32:
    push ax
    mov ax, [di+2]
    add ax, 1
    mov [di+2], ax
    jnc inc32_fim
    mov ax, [di]
    add ax, 1
    mov [di], ax
inc32_fim:
    pop ax
    ret

dec32:
    push ax
    mov ax, [di+2]
    sub ax, 1
    mov [di+2], ax
    jnc dec32_fim
    mov ax, [di]
    sub ax, 1
    mov [di], ax
dec32_fim:
    pop ax
    ret

copia32:
    push ax
    mov ax, [si]
    mov [di], ax
    mov ax, [si+2]
    mov [di+2], ax
    pop ax
    ret

imprime_resultado:
    call nova_linha
    lea dx, [msg_proto]
    call imp_str
    mov al, [is_v6]
    cmp al, 0
    je ir_p4
    lea dx, [txt_ipv6]
    jmp ir_p_show
ir_p4:
    lea dx, [txt_ipv4]
ir_p_show:
    call imp_str
    call nova_linha

    lea dx, [msg_formato]
    call imp_str
    mov al, [fmt_id]
    cmp al, 1
    jne ir_f2
    lea dx, [txt_fmt1]
    jmp ir_f_show
ir_f2:
    cmp al, 2
    jne ir_f3
    mov al, [is_v6]
    cmp al, 0
    je ir_f2a
    lea dx, [txt_fmt2b]
    jmp ir_f_show
ir_f2a:
    lea dx, [txt_fmt2a]
    jmp ir_f_show
ir_f3:
    lea dx, [txt_fmt3]
ir_f_show:
    call imp_str
    call nova_linha

    lea dx, [msg_endr]
    call imp_str
    mov bx, [addr_ini]
    mov cx, [addr_len]
    call imp_bloco
    call nova_linha

    lea dx, [msg_pref]
    call imp_str
    mov al, '/'
    call imp_car
    mov ax, [prefixo]
    call imp_dec16
    call nova_linha

    lea dx, [msg_masc]
    call imp_str
    lea di, [mask_v]
    call imp_valor
    call nova_linha

    mov al, [is_v6]
    cmp al, 0
    jne ir_v6

    lea dx, [msg_rede]
    call imp_str
    lea di, [net_v]
    call imprime_v4
    call nova_linha

    lea dx, [msg_bcast]
    call imp_str
    lea di, [bc_v]
    call imprime_v4
    call nova_linha

    lea dx, [msg_h1]
    call imp_str
    lea si, [net_v]
    lea di, [aux_v]
    call copia32
    call inc32
    lea di, [aux_v]
    call imprime_v4
    call nova_linha

    lea dx, [msg_h2]
    call imp_str
    lea si, [bc_v]
    lea di, [aux_v]
    call copia32
    call dec32
    lea di, [aux_v]
    call imprime_v4
    call nova_linha

    lea dx, [msg_nhosts]
    call imp_str
    mov ax, 32
    sub ax, [prefixo]
    mov cx, ax
    mov dx, 0
    mov ax, 1
    cmp cx, 16
    jb ir_pot_baixo
    sub cx, 16
    mov dx, 1
    mov ax, 0
    shl dx, cl
    jmp ir_pot_fim
ir_pot_baixo:
    shl ax, cl
ir_pot_fim:
    sub ax, 2
    sbb dx, 0
    call imp_dec32
    call nova_linha
    ret

ir_v6:
    lea dx, [msg_norm]
    call imp_str
    lea di, [addr_v]
    call imprime_v6
    call nova_linha

    lea dx, [msg_rede]
    call imp_str
    lea di, [net_v]
    call imprime_v6
    mov al, '/'
    call imp_car
    mov ax, [prefixo]
    call imp_dec16
    call nova_linha

    lea dx, [msg_prim6]
    call imp_str
    lea di, [net_v]
    call imprime_v6
    call nova_linha

    lea dx, [msg_ult6]
    call imp_str
    lea di, [bc_v]
    call imprime_v6
    call nova_linha

    lea dx, [msg_num6]
    call imp_str
    mov ax, 128
    sub ax, [prefixo]
    call imp_dec16
    call nova_linha
    ret

imp_valor:
    mov al, [is_v6]
    cmp al, 0
    je iv_4
    call imprime_v6
    ret
iv_4:
    call imprime_v4
    ret

imprime_v4:
    push ax
    push bx
    mov bx, [di]
    mov al, bh
    call imp_dec8
    mov al, '.'
    call imp_car
    mov al, bl
    call imp_dec8
    mov al, '.'
    call imp_car
    mov bx, [di+2]
    mov al, bh
    call imp_dec8
    mov al, '.'
    call imp_car
    mov al, bl
    call imp_dec8
    pop bx
    pop ax
    ret

imprime_v6:
    push ax
    push bx
    push cx
    push dx
    mov ax, 0FFFFh
    mov [bi], ax
    mov ax, 0
    mov [bn], ax
    mov cx, 0
v6f_loop:
    cmp cx, 8
    jae v6f_fim
    mov bx, cx
    add bx, bx
    add bx, di
    mov ax, [bx]
    cmp ax, 0
    jne v6f_prox
    mov dx, cx
v6f_cnt:
    cmp dx, 8
    jae v6f_cnt_fim
    mov bx, dx
    add bx, bx
    add bx, di
    mov ax, [bx]
    cmp ax, 0
    jne v6f_cnt_fim
    inc dx
    jmp v6f_cnt
v6f_cnt_fim:
    mov ax, dx
    sub ax, cx
    cmp ax, [bn]
    jbe v6f_salta
    mov [bn], ax
    mov [bi], cx
v6f_salta:
    mov cx, dx
    jmp v6f_loop
v6f_prox:
    inc cx
    jmp v6f_loop
v6f_fim:
    mov ax, [bn]
    cmp ax, 2
    jae v6p_ini
    mov ax, 0FFFFh
    mov [bi], ax

v6p_ini:
    mov cx, 0
v6p_loop:
    cmp cx, 8
    jae v6p_fim
    mov ax, [bi]
    cmp ax, cx
    jne v6p_normal
    mov al, ':'
    call imp_car
    mov al, ':'
    call imp_car
    mov ax, [bn]
    add cx, ax
    jmp v6p_loop
v6p_normal:
    cmp cx, 0
    je v6p_sem_sep
    mov ax, [bi]
    cmp ax, 0FFFFh
    je v6p_sep
    mov bx, [bn]
    add ax, bx
    cmp ax, cx
    je v6p_sem_sep
v6p_sep:
    mov al, ':'
    call imp_car
v6p_sem_sep:
    mov bx, cx
    add bx, bx
    add bx, di
    mov ax, [bx]
    call imp_hex_grupo
    inc cx
    jmp v6p_loop
v6p_fim:
    pop dx
    pop cx
    pop bx
    pop ax
    ret

imp_hex_grupo:
    push ax
    push bx
    push cx
    push dx
    mov dx, ax
    mov bl, 0
    mov cx, 4
ihg_loop:
    push cx
    mov cl, 4
    rol dx, cl
    pop cx
    mov ax, dx
    and ax, 0Fh
    cmp ax, 0
    jne ihg_imp
    cmp bl, 0
    jne ihg_imp
    cmp cx, 1
    je ihg_imp
    jmp ihg_prox
ihg_imp:
    mov bl, 1
    cmp al, 10
    jb ihg_dec
    add al, 'a'-10
    jmp ihg_car
ihg_dec:
    add al, '0'
ihg_car:
    call imp_car
ihg_prox:
    loop ihg_loop
    pop dx
    pop cx
    pop bx
    pop ax
    ret

imp_dec8:
    push ax
    push bx
    push cx
    push dx
    mov bl, 10
    mov cx, 0
id8_loop:
    mov ah, 0
    div bl
    push ax
    inc cx
    cmp al, 0
    jne id8_loop
id8_out:
    pop ax
    mov al, ah
    add al, '0'
    call imp_car
    loop id8_out
    pop dx
    pop cx
    pop bx
    pop ax
    ret

imp_dec16:
    push ax
    push bx
    push cx
    push dx
    mov bx, 10
    mov cx, 0
i16_loop:
    mov dx, 0
    div bx
    push dx
    inc cx
    cmp ax, 0
    jne i16_loop
i16_out:
    pop ax
    add al, '0'
    call imp_car
    loop i16_out
    pop dx
    pop cx
    pop bx
    pop ax
    ret

imp_dec32:
    push ax
    push bx
    push cx
    push dx
    push bp
    mov bp, 10
    mov cx, 0
i32_loop:
    mov bx, ax
    mov ax, dx
    mov dx, 0
    div bp
    xchg ax, bx
    div bp
    push dx
    inc cx
    mov dx, bx
    mov bx, dx
    or bx, ax
    jnz i32_loop
i32_out:
    pop ax
    add al, '0'
    call imp_car
    loop i32_out
    pop bp
    pop dx
    pop cx
    pop bx
    pop ax
    ret

imp_bloco:
    push ax
    push bx
    push cx
    cmp cx, 0
    je ib_fim
ib_loop:
    mov al, [bx]
    call imp_car
    inc bx
    loop ib_loop
ib_fim:
    pop cx
    pop bx
    pop ax
    ret

le_linha:
    push ax
    push bx
    push cx
    lea bx, [buffer]
    mov cx, 0
ll_loop:
    mov ah, 01h
    int 21h
    cmp al, 0Dh
    je ll_fim
    cmp al, 08h
    je ll_back
    cmp cx, 120
    jae ll_loop
    mov [bx], al
    inc bx
    inc cx
    jmp ll_loop
ll_back:
    cmp cx, 0
    je ll_loop
    dec bx
    dec cx
    mov al, ' '
    call imp_car
    mov al, 08h
    call imp_car
    jmp ll_loop
ll_fim:
    mov al, 0
    mov [bx], al
    call nova_linha
    pop cx
    pop bx
    pop ax
    ret

imp_car:
    push ax
    push bx
    push cx
    push dx
    mov dl, al
    mov ah, 02h
    int 21h
    pop dx
    pop cx
    pop bx
    pop ax
    ret

imp_str:
    push ax
    mov ah, 09h
    int 21h
    pop ax
    ret

nova_linha:
    push ax
    push dx
    lea dx, [msg_nl]
    mov ah, 09h
    int 21h
    pop dx
    pop ax
    ret

msg_cab     db 0Dh,0Ah,'=============================================================',0Dh,0Ah
            db ' Calculadora de enderecamento IPv4 / IPv6 - 8086 (16 bits)',0Dh,0Ah
            db ' Arquitetura de Computadores - Tarefa Laboratorial #05',0Dh,0Ah
            db '=============================================================',0Dh,0Ah
            db 'Introduza os dados numa unica linha. Formatos aceites:',0Dh,0Ah
            db '  IPv4: 172.10.25.135/26',0Dh,0Ah
            db '  IPv4: 172.10.25.135 255.255.255.192',0Dh,0Ah
            db '  IPv6: 2001:db8:1234:5678:9abc::135/73',0Dh,0Ah
            db '  IPv6: 2001:db8:1234:5678:9abc::135 73',0Dh,0Ah
            db '  IPv6: 2001:db8:1234:5678:9abc::135 ffff:ffff:ffff:ffff:ff80::',0Dh,0Ah
            db 'ENTER numa linha vazia para terminar.',0Dh,0Ah,'$'
msg_prompt  db 'Endereco> $'
msg_fim     db 0Dh,0Ah,'Fim do programa.',0Dh,0Ah,'$'
msg_nl      db 0Dh,0Ah,'$'

msg_proto   db 'Protocolo ............: $'
msg_formato db 'Formato ..............: $'
msg_endr    db 'Endereco introduzido .: $'
msg_norm    db 'Endereco normalizado .: $'
msg_pref    db 'Comprimento do prefixo: $'
msg_masc    db 'Mascara ..............: $'
msg_rede    db 'Endereco de rede .....: $'
msg_bcast   db 'Endereco de broadcast : $'
msg_h1      db 'Primeiro host ........: $'
msg_h2      db 'Ultimo host ..........: $'
msg_nhosts  db 'Hosts utilizaveis ....: $'
msg_prim6   db 'Primeiro endereco ....: $'
msg_ult6    db 'Ultimo endereco ......: $'
msg_num6    db 'Total de enderecos ...: 2^$'

txt_ipv4    db 'IPv4 (32 bits)$'
txt_ipv6    db 'IPv6 (128 bits)$'
txt_fmt1    db 'Endereco/prefixo (CIDR)$'
txt_fmt2a   db 'Endereco + mascara de rede (SNM)$'
txt_fmt2b   db 'Endereco + mascara hexadecimal$'
txt_fmt3    db 'Endereco + comprimento do prefixo$'

msg_e_proto db 'ERRO: nao foi possivel identificar o protocolo (falta . ou :).',0Dh,0Ah,'$'
msg_e_addr  db 'ERRO: endereco invalido.',0Dh,0Ah,'$'
msg_e_pref  db 'ERRO: comprimento de prefixo invalido.',0Dh,0Ah,'$'
msg_e_sempr db 'ERRO: falta a mascara ou o comprimento do prefixo.',0Dh,0Ah,'$'
msg_e_mask  db 'ERRO: mascara invalida.',0Dh,0Ah,'$'
msg_e_cont  db 'ERRO: mascara nao contigua (tem uma transicao de 0 para 1).',0Dh,0Ah,'$'
msg_e_mista db 'ERRO: mascara de protocolo diferente do endereco.',0Dh,0Ah,'$'
msg_e_lixo  db 'ERRO: caracteres a mais no fim da linha.',0Dh,0Ah,'$'
msg_e_p4    db 'ERRO: prefixo IPv4 fora do ambito (use /1 a /30).',0Dh,0Ah,'$'
msg_e_p6    db 'ERRO: prefixo IPv6 fora do ambito (use /0 a /128).',0Dh,0Ah,'$'

is_v6       db 0
fmt_id      db 0
oct         db 0,0,0,0
nwords      dw 2
prefixo     dw 0
addr_ini    dw 0
addr_len    dw 0
n_grupos    dw 0
idx_gap     dw 0
sv_si       dw 0
bi          dw 0
bn          dw 0
addr_v      dw 0,0,0,0,0,0,0,0
mask_v      dw 0,0,0,0,0,0,0,0
net_v       dw 0,0,0,0,0,0,0,0
bc_v        dw 0,0,0,0,0,0,0,0
tmp_v       dw 0,0,0,0,0,0,0,0
aux_v       dw 0,0
buffer      db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            db 0,0,0,0,0,0,0,0,0,0
