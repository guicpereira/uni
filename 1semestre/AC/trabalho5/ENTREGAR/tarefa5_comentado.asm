; Tarefa Laboratorial #05 - Arquitetura de Computadores 2026/2027
; Calculadora de enderecos IPv4 e IPv6 em Assembly 8086 (emu8086)
;
; O utilizador escreve os dados numa so linha, por exemplo:
;   172.10.25.135/26
;   172.10.25.135 255.255.255.192
;   2001:db8:1234:5678:9abc::135/73
;   2001:db8:1234:5678:9abc::135 73
;   2001:db8:1234:5678:9abc::135 ffff:ffff:ffff:ffff:ff80::
; O programa descobre sozinho se e IPv4 ou IPv6 e qual dos formatos foi
; usado, valida os dados e mostra:
;   IPv4: rede, broadcast, primeiro e ultimo host
;   IPv6: rede (com prefixo), primeiro e ultimo endereco
;
; Os registos do 8086 so tem 16 bits, por isso cada endereco fica num
; vetor de palavras de 16 bits: 2 palavras no IPv4 e 8 palavras no IPv6.
; A palavra 0 e a mais significativa (em 172.10.25.135, addr_v[0] = 172.10
; e addr_v[1] = 25.135). As rotinas de calculo percorrem 'nwords' palavras,
; por isso as mesmas rotinas servem para 32 e para 128 bits.

org 100h

; ---------- programa principal ----------
inicio:
    lea dx, [msg_cab]              ; titulo e exemplos de entrada
    call imp_str

ciclo:
    call nova_linha
    lea dx, [msg_prompt]           ; "Endereco> "
    call imp_str
    call le_linha                  ; a linha fica em 'buffer', acabada em 0

    lea si, [buffer]
    call salta_espacos
    mov al, [si]
    cmp al, 0
    je fim_prog                    ; so carregou ENTER -> sair

    call processa                  ; trata a linha (ou mostra o erro)
    jmp ciclo                      ; volta a pedir outro endereco

fim_prog:
    lea dx, [msg_fim]
    call imp_str
    mov ah, 4Ch                    ; terminar o programa
    mov al, 0
    int 21h

; ---------- processa ----------
; Trata uma linha: descobre o protocolo, le o endereco, le o prefixo
; (ou a mascara), valida tudo, faz as contas e mostra o resultado.
; Se algo estiver mal, escreve a mensagem de erro e volta ao ciclo.
; Entrada: SI aponta para o primeiro caracter da linha que nao e espaco
processa:
    mov [addr_ini], si             ; guardar onde comeca o endereco
    call deteta_proto              ; is_v6 = 0 ou 1 (CF = 1 se nao souber)
    jc erro_proto

    mov al, [is_v6]
    cmp al, 0
    je pr_cfg4

    ; IPv6: 8 palavras de 16 bits
    mov ax, 8
    mov [nwords], ax
    lea di, [addr_v]
    call parse_ipv6
    jmp pr_depois_addr

pr_cfg4:
    ; IPv4: 2 palavras de 16 bits
    mov ax, 2
    mov [nwords], ax
    lea di, [addr_v]
    call parse_ipv4

pr_depois_addr:
    jc erro_addr                   ; o endereco tem erros
    mov ax, si                     ; tamanho do texto do endereco, para o
    sub ax, [addr_ini]             ; mostrar depois tal como foi escrito
    mov [addr_len], ax

    ; Depois do endereco pode vir '/P' (CIDR) ou um espaco e um 2.o campo
    mov al, [si]
    cmp al, '/'
    jne pr_token2

    inc si                         ; saltar a '/'
    call parse_dec3
    jc erro_pref
    mov [prefixo], ax
    mov al, 1                      ; formato 1: endereco/prefixo
    mov [fmt_id], al
    jmp pr_fim_pref

pr_token2:
    call salta_espacos
    mov al, [si]
    cmp al, 0
    je erro_sem_pref               ; nao ha 2.o campo
    call tipo_token2               ; AL = 0 numero, 1 tem ':', 2 tem '.'
    cmp al, 0
    je pr_t2_dec
    cmp al, 1
    je pr_t2_hex

    ; 2.o campo com pontos: e uma mascara IPv4 (ex: 255.255.255.192)
    mov al, [is_v6]
    cmp al, 0
    jne erro_mask_mista            ; mascara IPv4 com endereco IPv6
    lea di, [mask_v]
    call parse_ipv4
    jc erro_mask
    jmp pr_t2_m2p

pr_t2_hex:
    ; 2.o campo com ':': e uma mascara IPv6 (ex: ffff:ffff::)
    mov al, [is_v6]
    cmp al, 0
    je erro_mask_mista             ; mascara IPv6 com endereco IPv4
    lea di, [mask_v]
    call parse_ipv6
    jc erro_mask

pr_t2_m2p:
    lea di, [mask_v]
    call masc_para_pref            ; conta os bits a 1 da mascara
    jc erro_mask_cont              ; mascara com um 1 depois de um 0
    mov [prefixo], ax
    mov al, 2                      ; formato 2: endereco + mascara
    mov [fmt_id], al
    jmp pr_fim_pref

pr_t2_dec:
    call parse_dec3                ; 2.o campo so com algarismos: prefixo
    jc erro_pref
    mov [prefixo], ax
    mov al, 3                      ; formato 3: endereco + comprimento
    mov [fmt_id], al

pr_fim_pref:
    call salta_espacos
    mov al, [si]
    cmp al, 0
    jne erro_lixo                  ; sobrou texto no fim da linha

    ; Prefixos aceites: IPv4 de /1 a /30 e IPv6 de /0 a /128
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
    call constroi_mascara          ; mascara a partir do prefixo
    call calcula                   ; rede e ultimo endereco
    call imprime_resultado
    ret

; Erros: cada um escreve a sua mensagem e volta ao ciclo principal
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

; ---------- deteta_proto ----------
; Percorre o 1.o campo ate encontrar um separador:
; ':' -> IPv6, '.' -> IPv4. Para no fim do campo (espaco, TAB, '/' ou 0).
; Entrada: SI aponta para o endereco (SI nao e alterado)
; Saida: is_v6 = 1 ou 0; CF = 1 se nao encontrou nem ':' nem '.'
deteta_proto:
    push si
    push ax
dp_loop:
    mov al, [si]
    cmp al, 0
    je dp_sem
    cmp al, ' '
    je dp_sem
    cmp al, 9                      ; TAB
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

; ---------- tipo_token2 ----------
; Ve o que e o 2.o campo pelos caracteres que tem.
; Entrada: SI aponta para o 2.o campo (SI nao e alterado)
; Saida: AL = 1 se tem ':' (mascara IPv6)
;        AL = 2 se tem '.' (mascara IPv4)
;        AL = 0 se nao tem nenhum (comprimento do prefixo)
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

; ---------- parse_ipv4 ----------
; Converte o texto "A.B.C.D" em 2 palavras: [DI] = A:B e [DI+2] = C:D.
; Cada octeto tem de ter 1 a 3 algarismos e valer no maximo 255.
; Entrada: SI aponta para o texto, DI para o vetor de destino
; Saida: CF = 1 se houver erro; SI fica no caracter a seguir ao endereco
parse_ipv4:
    push bx
    push cx
    lea bx, [oct]
    mov cx, 4                      ; tem de haver 4 octetos
p4_loop:
    call parse_dec3
    jc p4_err
    cmp ax, 255
    ja p4_err
    mov [bx], al                   ; guardar o octeto em oct[]
    inc bx
    dec cx
    jz p4_fim
    mov al, [si]                   ; entre octetos tem de haver um '.'
    cmp al, '.'
    jne p4_err
    inc si
    jmp p4_loop
p4_fim:
    call e_terminador              ; depois do 4.o octeto o campo tem de
    jne p4_err                     ; acabar (ex: 1.2.3.4.5 da erro)
    lea bx, [oct]                  ; juntar os octetos 2 a 2:
    mov ah, [bx]                   ; AH = A, AL = B
    mov al, [bx+1]
    mov [di], ax
    mov ah, [bx+2]                 ; AH = C, AL = D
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

; ---------- parse_ipv6 ----------
; Converte um endereco IPv6 em 8 palavras. Aceita a forma completa
; (8 grupos) e a abreviada com '::' (os grupos em falta sao zeros).
; Os grupos lidos vao primeiro para tmp_v. idx_gap guarda quantos grupos
; havia antes do '::' (0FFFFh = nao ha '::'). No fim, os grupos antes do
; '::' vao para o inicio do destino e os de depois vao para o fim.
; Ex: 2001:db8::1 -> 2001 0db8 0000 0000 0000 0000 0000 0001
; Entrada: SI aponta para o texto, DI para o vetor de destino
; Saida: CF = 1 se houver erro; SI fica no caracter a seguir ao endereco
parse_ipv6:
    push bx
    push cx
    push dx
    push di
    mov ax, 0
    mov [n_grupos], ax
    mov ax, 0FFFFh
    mov [idx_gap], ax

    mov al, [si]                   ; se comeca por ':' tem de ser "::"
    cmp al, ':'
    jne p6_loop
    mov al, [si+1]
    cmp al, ':'
    jne p6_err
    add si, 2
    mov ax, 0
    mov [idx_gap], ax              ; o '::' esta antes do 1.o grupo
    call e_terminador
    je p6_fim                      ; o endereco e so "::"

p6_loop:
    call parse_hex4                ; ler um grupo (1 a 4 algarismos hex)
    jc p6_err
    mov bx, [n_grupos]
    cmp bx, 8                      ; mais de 8 grupos da erro
    jae p6_err
    add bx, bx                     ; cada grupo ocupa 2 bytes
    lea dx, [tmp_v]
    add bx, dx
    mov [bx], ax                   ; tmp_v[n_grupos] = grupo
    mov bx, [n_grupos]
    inc bx
    mov [n_grupos], bx

    mov al, [si]
    cmp al, ':'
    je p6_sep
    call e_terminador
    je p6_fim                      ; acabou o endereco
    jmp p6_err                     ; caracter que nao pode estar aqui
p6_sep:
    inc si
    mov al, [si]
    cmp al, ':'
    jne p6_loop                    ; era so um ':', ler o grupo seguinte
    inc si                         ; era "::"
    mov ax, [idx_gap]
    cmp ax, 0FFFFh
    jne p6_err                     ; ja tinha aparecido um "::"
    mov ax, [n_grupos]
    mov [idx_gap], ax
    call e_terminador
    je p6_fim                      ; endereco acaba em "::"
    jmp p6_loop

p6_fim:
    mov [sv_si], si                ; SI vai ser usado nas copias, guardar
    pop di                         ; ir buscar o DI original a pilha
    push di
    mov ax, 0                      ; por as 8 palavras do destino a zero
    mov bx, di
    mov cx, 8
p6_zera:
    mov [bx], ax
    add bx, 2
    loop p6_zera

    mov ax, [idx_gap]
    cmp ax, 0FFFFh
    jne p6_abrev

    mov ax, [n_grupos]             ; sem "::" tem de haver 8 grupos
    cmp ax, 8
    jne p6_err
    lea si, [tmp_v]                ; copiar os 8 grupos tal como estao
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
    mov ax, [n_grupos]             ; com "::" pode haver no maximo 7 grupos
    cmp ax, 7
    ja p6_err
    ; grupos antes do "::" -> inicio do destino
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
    ; grupos depois do "::" -> fim do destino
    mov cx, [n_grupos]
    sub cx, [idx_gap]              ; CX = numero de grupos depois do "::"
    cmp cx, 0
    je p6_ok
    mov ax, [idx_gap]              ; origem: tmp_v + idx_gap*2
    add ax, ax
    mov bx, ax
    lea si, [tmp_v]
    add si, bx
    mov ax, 8                      ; destino: DI + (8 - CX)*2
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
    mov si, [sv_si]                ; SI volta ao fim do endereco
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

; ---------- parse_dec3 ----------
; Le um numero decimal com 1 a 3 algarismos (usado nos octetos IPv4
; e no comprimento do prefixo).
; Entrada: SI aponta para o texto
; Saida: AX = valor; CF = 1 se nao houver algarismos ou houver mais de 3
parse_dec3:
    push bx
    push cx
    push dx
    mov ax, 0
    mov ch, 0                      ; CH conta os algarismos lidos
pd_loop:
    mov bl, [si]
    cmp bl, '0'
    jb pd_fim                      ; nao e algarismo -> acabou o numero
    cmp bl, '9'
    ja pd_fim
    cmp ch, 3
    jae pd_err                     ; 4.o algarismo -> erro
    sub bl, '0'                    ; caracter -> valor (0 a 9)
    mov bh, 0
    push bx
    mov bx, 10
    mul bx                         ; AX = AX * 10
    pop bx
    add ax, bx                     ; AX = AX * 10 + algarismo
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

; ---------- parse_hex4 ----------
; Le um grupo hexadecimal com 1 a 4 algarismos (0-9, a-f ou A-F).
; Entrada: SI aponta para o texto
; Saida: AX = valor do grupo; CF = 1 se o grupo estiver vazio ou tiver
;        mais de 4 algarismos
parse_hex4:
    push bx
    push cx
    mov ax, 0
    mov ch, 0                      ; CH conta os algarismos lidos
ph_loop:
    mov bl, [si]
    cmp bl, '0'
    jb ph_fim
    cmp bl, '9'
    jbe ph_dig
    or bl, 20h                     ; 'A'-'F' passa a 'a'-'f'
    cmp bl, 'a'
    jb ph_fim
    cmp bl, 'f'
    ja ph_fim
    sub bl, 'a'-10                 ; 'a' -> 10, ..., 'f' -> 15
    jmp ph_add
ph_dig:
    sub bl, '0'                    ; '0' -> 0, ..., '9' -> 9
ph_add:
    cmp ch, 4
    jae ph_err                     ; 5.o algarismo -> erro
    mov bh, 0
    push bx
    mov cl, 4
    shl ax, cl                     ; AX = AX * 16
    pop bx
    add ax, bx                     ; AX = AX * 16 + algarismo
    inc ch
    inc si
    jmp ph_loop
ph_fim:
    cmp ch, 0
    je ph_err                      ; grupo sem algarismos
    pop cx
    pop bx
    clc
    ret
ph_err:
    pop cx
    pop bx
    stc
    ret

; ---------- e_terminador ----------
; Diz se o caracter em [SI] acaba um campo: 0, espaco, TAB ou '/'.
; Saida: ZF = 1 se acaba, ZF = 0 se nao (AL fica com o caracter)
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
    or al, al                      ; AL nao e 0, por isso ZF fica a 0
    ret
et_sim:
    cmp al, al                     ; comparar AL com ele proprio poe ZF a 1
    ret

; ---------- salta_espacos ----------
; Avanca SI enquanto houver espacos ou TABs.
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

; ---------- masc_para_pref ----------
; Converte uma mascara no comprimento do prefixo, contando os bits a 1.
; Percorre os bits do mais significativo para o menos significativo;
; depois do primeiro 0 ja nao pode aparecer nenhum 1.
; Ex: 255.255.255.192 = 26 uns seguidos de 6 zeros -> prefixo 26
;     255.255.0.255 tem um 1 depois de um 0 -> erro
; Entrada: DI aponta para a mascara (nwords palavras)
; Saida: AX = prefixo; CF = 1 se a mascara nao for valida
masc_para_pref:
    push bx
    push cx
    push dx
    push di
    push bp
    mov bp, 0                      ; BP conta os bits a 1
    mov bh, 0                      ; BH = 1 depois de aparecer um 0
    mov dx, [nwords]
m2p_word:
    mov ax, [di]
    add di, 2
    mov cx, 16                     ; 16 bits por palavra
m2p_bit:
    shl ax, 1                      ; o bit da esquerda vai para o CF
    jnc m2p_zero
    cmp bh, 0
    jne m2p_erro                   ; um 1 depois de um 0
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

; ---------- constroi_mascara ----------
; Calcula a mascara a partir do prefixo, palavra a palavra.
; BX comeca com o prefixo e desce 16 em cada palavra:
;   BX >= 16      -> palavra toda a 1 (0FFFFh)
;   BX <= 0       -> palavra toda a 0
;   BX de 1 a 15  -> 0FFFFh deslocado (16 - BX) bits para a esquerda
; Ex: /73 em IPv6 -> 4 palavras 0FFFFh, depois 0FF80h (9 bits), depois 0
constroi_mascara:
    push ax
    push bx
    push cx
    push dx
    push di
    lea di, [mask_v]
    mov dx, [nwords]               ; DX = palavras que faltam
    mov bx, [prefixo]              ; BX = bits a 1 que faltam por
cm_loop:
    mov ax, 0
    cmp bx, 0
    jle cm_store
    cmp bx, 16
    jge cm_cheio
    mov cl, 16
    sub cl, bl                     ; CL = numero de bits a 0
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

; ---------- calcula ----------
; rede = endereco AND mascara
; fim  = rede OR (NOT mascara)   (no IPv4 e o broadcast)
; Como o AND, o OR e o NOT nao passam nada de um bit para o outro,
; pode fazer-se palavra a palavra, tanto para 2 como para 8 palavras.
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
    mov [bx], ax                   ; net_v[i] = addr_v[i] AND mask_v[i]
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
    mov [bx], ax                   ; bc_v[i] = net_v[i] OR NOT mask_v[i]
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

; ---------- inc32 e dec32 ----------
; Somam ou subtraem 1 a um valor de 32 bits ([DI] = parte alta,
; [DI+2] = parte baixa). Comeca-se pela parte baixa; so se mexe na
; parte alta se houver transporte (ex: 0000FFFFh + 1 = 00010000h).
inc32:
    push ax
    mov ax, [di+2]
    add ax, 1
    mov [di+2], ax
    jnc inc32_fim                  ; sem transporte, a parte alta nao muda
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
    jnc dec32_fim                  ; sem emprestimo, a parte alta nao muda
    mov ax, [di]
    sub ax, 1
    mov [di], ax
dec32_fim:
    pop ax
    ret

; ---------- copia32 ----------
; Copia um valor de 32 bits de [SI] para [DI].
copia32:
    push ax
    mov ax, [si]
    mov [di], ax
    mov ax, [si+2]
    mov [di+2], ax
    pop ax
    ret

; ---------- imprime_resultado ----------
; Mostra o protocolo, o formato, o endereco escrito, o prefixo, a mascara
; e os resultados (diferentes para IPv4 e IPv6).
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
    lea dx, [txt_fmt1]             ; formato 1: CIDR
    jmp ir_f_show
ir_f2:
    cmp al, 2
    jne ir_f3
    mov al, [is_v6]                ; formato 2: o texto depende do protocolo
    cmp al, 0
    je ir_f2a
    lea dx, [txt_fmt2b]
    jmp ir_f_show
ir_f2a:
    lea dx, [txt_fmt2a]
    jmp ir_f_show
ir_f3:
    lea dx, [txt_fmt3]             ; formato 3: endereco + comprimento
ir_f_show:
    call imp_str
    call nova_linha

    lea dx, [msg_endr]             ; endereco tal como o utilizador escreveu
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

    ; resultados IPv4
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

    lea dx, [msg_h1]               ; primeiro host = rede + 1
    call imp_str
    lea si, [net_v]
    lea di, [aux_v]
    call copia32
    call inc32
    lea di, [aux_v]
    call imprime_v4
    call nova_linha

    lea dx, [msg_h2]               ; ultimo host = broadcast - 1
    call imp_str
    lea si, [bc_v]
    lea di, [aux_v]
    call copia32
    call dec32
    lea di, [aux_v]
    call imprime_v4
    call nova_linha

    ; hosts = 2^(32 - prefixo) - 2, calculado em DX:AX (32 bits)
    lea dx, [msg_nhosts]
    call imp_str
    mov ax, 32
    sub ax, [prefixo]
    mov cx, ax                     ; CX = bits de host (2 a 31)
    mov dx, 0
    mov ax, 1
    cmp cx, 16
    jb ir_pot_baixo
    sub cx, 16                     ; 2^16 ou mais: o 1 vai para a parte alta
    mov dx, 1
    mov ax, 0
    shl dx, cl
    jmp ir_pot_fim
ir_pot_baixo:
    shl ax, cl                     ; menos de 2^16: so a parte baixa
ir_pot_fim:
    sub ax, 2                      ; DX:AX = DX:AX - 2 (SBB leva o emprestimo
    sbb dx, 0                      ; da parte baixa para a alta)
    call imp_dec32
    call nova_linha
    ret

    ; resultados IPv6
ir_v6:
    lea dx, [msg_norm]             ; endereco escrito na forma abreviada
    call imp_str
    lea di, [addr_v]
    call imprime_v6
    call nova_linha

    lea dx, [msg_rede]             ; rede com o prefixo, ex: 2001:db8::/32
    call imp_str
    lea di, [net_v]
    call imprime_v6
    mov al, '/'
    call imp_car
    mov ax, [prefixo]
    call imp_dec16
    call nova_linha

    lea dx, [msg_prim6]            ; no IPv6 o primeiro endereco e a rede
    call imp_str
    lea di, [net_v]
    call imprime_v6
    call nova_linha

    lea dx, [msg_ult6]
    call imp_str
    lea di, [bc_v]
    call imprime_v6
    call nova_linha

    lea dx, [msg_num6]             ; numero de enderecos = 2^(128 - prefixo)
    call imp_str
    mov ax, 128
    sub ax, [prefixo]
    call imp_dec16
    call nova_linha
    ret

; ---------- imp_valor ----------
; Escreve o vetor apontado por DI em IPv4 ou IPv6, conforme is_v6.
imp_valor:
    mov al, [is_v6]
    cmp al, 0
    je iv_4
    call imprime_v6
    ret
iv_4:
    call imprime_v4
    ret

; ---------- imprime_v4 ----------
; Escreve 2 palavras como A.B.C.D (a parte alta de cada palavra e o
; primeiro octeto e a parte baixa e o segundo).
imprime_v4:
    push ax
    push bx
    mov bx, [di]                   ; BH = A, BL = B
    mov al, bh
    call imp_dec8
    mov al, '.'
    call imp_car
    mov al, bl
    call imp_dec8
    mov al, '.'
    call imp_car
    mov bx, [di+2]                 ; BH = C, BL = D
    mov al, bh
    call imp_dec8
    mov al, '.'
    call imp_car
    mov al, bl
    call imp_dec8
    pop bx
    pop ax
    ret

; ---------- imprime_v6 ----------
; Escreve 8 palavras em IPv6 abreviado:
;  1) procura a maior sequencia de grupos a zero (bi = inicio, bn = tamanho)
;  2) se tiver 2 ou mais grupos, troca-a por "::"
;  3) os grupos sao escritos em minusculas e sem zeros a esquerda
; Ex: 2001 0db8 0000 0000 0000 0000 0000 0001 -> 2001:db8::1
imprime_v6:
    push ax
    push bx
    push cx
    push dx
    mov ax, 0FFFFh
    mov [bi], ax                   ; ainda nao ha sequencia de zeros
    mov ax, 0
    mov [bn], ax
    mov cx, 0                      ; CX = grupo atual (0 a 7)
v6f_loop:
    cmp cx, 8
    jae v6f_fim
    mov bx, cx
    add bx, bx
    add bx, di
    mov ax, [bx]
    cmp ax, 0
    jne v6f_prox
    mov dx, cx                     ; contar os zeros seguidos a partir de CX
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
    sub ax, cx                     ; AX = tamanho desta sequencia
    cmp ax, [bn]
    jbe v6f_salta                  ; nao e maior que a que ja havia
    mov [bn], ax
    mov [bi], cx
v6f_salta:
    mov cx, dx                     ; continuar depois da sequencia
    jmp v6f_loop
v6f_prox:
    inc cx
    jmp v6f_loop
v6f_fim:
    mov ax, [bn]                   ; um grupo a zero sozinho nao se abrevia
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
    mov al, ':'                    ; inicio da sequencia: escrever "::"
    call imp_car
    mov al, ':'
    call imp_car
    mov ax, [bn]
    add cx, ax                     ; e saltar os grupos a zero
    jmp v6p_loop
v6p_normal:
    ; o ':' antes do grupo nao se escreve no 1.o grupo nem logo a
    ; seguir ao "::"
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

; ---------- imp_hex_grupo ----------
; Escreve AX em hexadecimal sem os zeros a esquerda (0db8 -> db8).
; Se AX = 0 escreve so "0".
imp_hex_grupo:
    push ax
    push bx
    push cx
    push dx
    mov dx, ax
    mov bl, 0                      ; BL = 1 depois de escrever um algarismo
    mov cx, 4                      ; 4 algarismos hex por grupo
ihg_loop:
    push cx
    mov cl, 4
    rol dx, cl                     ; o algarismo seguinte fica nos bits 0-3
    pop cx
    mov ax, dx
    and ax, 0Fh
    cmp ax, 0
    jne ihg_imp
    cmp bl, 0
    jne ihg_imp                    ; zero no meio do numero: escreve-se
    cmp cx, 1
    je ihg_imp                     ; ultimo algarismo: escreve-se mesmo a 0
    jmp ihg_prox                   ; zero a esquerda: nao se escreve
ihg_imp:
    mov bl, 1
    cmp al, 10
    jb ihg_dec
    add al, 'a'-10                 ; 10 a 15 -> 'a' a 'f'
    jmp ihg_car
ihg_dec:
    add al, '0'                    ; 0 a 9 -> '0' a '9'
ihg_car:
    call imp_car
ihg_prox:
    loop ihg_loop
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; ---------- imp_dec8 ----------
; Escreve AL (0 a 255) em decimal. Divide por 10 e guarda os restos na
; pilha; como saem ao contrario, ficam pela ordem certa ao escrever.
imp_dec8:
    push ax
    push bx
    push cx
    push dx
    mov bl, 10
    mov cx, 0                      ; CX conta os algarismos
id8_loop:
    mov ah, 0
    div bl                         ; AL = AX / 10, AH = resto
    push ax
    inc cx
    cmp al, 0
    jne id8_loop
id8_out:
    pop ax
    mov al, ah                     ; o algarismo e o resto
    add al, '0'
    call imp_car
    loop id8_out
    pop dx
    pop cx
    pop bx
    pop ax
    ret

; ---------- imp_dec16 ----------
; Escreve AX (0 a 65535) em decimal, da mesma forma que imp_dec8.
imp_dec16:
    push ax
    push bx
    push cx
    push dx
    mov bx, 10
    mov cx, 0
i16_loop:
    mov dx, 0
    div bx                         ; AX = DX:AX / 10, DX = resto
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

; ---------- imp_dec32 ----------
; Escreve DX:AX (32 bits) em decimal. O DIV de 16 bits so da um
; quociente de 16 bits, por isso divide-se por 10 em duas partes:
; primeiro a parte alta, e o resto dessa divisao junta-se a parte baixa
; para a segunda divisao (como na divisao a mao).
imp_dec32:
    push ax
    push bx
    push cx
    push dx
    push bp
    mov bp, 10
    mov cx, 0
i32_loop:
    mov bx, ax                     ; BX = parte baixa
    mov ax, dx                     ; AX = parte alta
    mov dx, 0
    div bp                         ; AX = alta / 10, DX = resto
    xchg ax, bx                    ; BX = quociente alto, AX = parte baixa
    div bp                         ; (resto:baixa) / 10 -> AX, resto em DX
    push dx                        ; DX e o algarismo
    inc cx
    mov dx, bx                     ; DX:AX = quociente completo
    mov bx, dx
    or bx, ax
    jnz i32_loop                   ; repetir enquanto nao for 0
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

; ---------- imp_bloco ----------
; Escreve CX caracteres a partir de [BX].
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

; ---------- le_linha ----------
; Le teclas ate ao ENTER e guarda-as em 'buffer', acabando com um 0.
; BACKSPACE apaga o ultimo caracter. Aceita no maximo 120 caracteres.
le_linha:
    push ax
    push bx
    push cx
    lea bx, [buffer]
    mov cx, 0                      ; CX = caracteres ja escritos
ll_loop:
    mov ah, 01h                    ; ler uma tecla (com eco) para AL
    int 21h
    cmp al, 0Dh
    je ll_fim                      ; ENTER
    cmp al, 08h
    je ll_back                     ; BACKSPACE
    cmp cx, 120
    jae ll_loop                    ; buffer cheio: ignorar a tecla
    mov [bx], al
    inc bx
    inc cx
    jmp ll_loop
ll_back:
    cmp cx, 0
    je ll_loop                     ; nao ha nada para apagar
    dec bx
    dec cx
    mov al, ' '                    ; tapar o caracter no ecra com um espaco
    call imp_car                   ; e voltar o cursor atras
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

; ---------- imp_car ----------
; Escreve o caracter que esta em AL.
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

; ---------- imp_str ----------
; Escreve o texto apontado por DX (tem de acabar em '$').
imp_str:
    push ax
    mov ah, 09h
    int 21h
    pop ax
    ret

; ---------- nova_linha ----------
nova_linha:
    push ax
    push dx
    lea dx, [msg_nl]
    mov ah, 09h
    int 21h
    pop dx
    pop ax
    ret

; ---------- dados ----------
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

; variaveis
is_v6       db 0                   ; 0 = IPv4, 1 = IPv6
fmt_id      db 0                   ; 1 = CIDR, 2 = mascara, 3 = comprimento
oct         db 0,0,0,0             ; os 4 octetos IPv4 lidos
nwords      dw 2                   ; palavras de 16 bits usadas (2 ou 8)
prefixo     dw 0                   ; comprimento do prefixo
addr_ini    dw 0                   ; onde comeca o endereco no buffer
addr_len    dw 0                   ; quantos caracteres tem
n_grupos    dw 0                   ; grupos IPv6 lidos
idx_gap     dw 0                   ; posicao do "::" (0FFFFh = nao ha)
sv_si       dw 0                   ; copia de SI usada em parse_ipv6
bi          dw 0                   ; inicio da maior sequencia de zeros
bn          dw 0                   ; tamanho dessa sequencia
addr_v      dw 0,0,0,0,0,0,0,0     ; endereco
mask_v      dw 0,0,0,0,0,0,0,0     ; mascara
net_v       dw 0,0,0,0,0,0,0,0     ; endereco de rede
bc_v        dw 0,0,0,0,0,0,0,0     ; ultimo endereco (broadcast no IPv4)
tmp_v       dw 0,0,0,0,0,0,0,0     ; grupos IPv6 antes de os arrumar
aux_v       dw 0,0                 ; primeiro / ultimo host IPv4
buffer      db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
            db 0,0,0,0,0,0,0,0,0,0
