; inverse.asm - Inverse les caracteres de la premiere ligne (256 max)
; Lit l'entree standard ou le fichier passe en argument via lib.asm.

extern ouvrir_entree
extern ecrire_chaine

section .data
    msg_usage db "inverse : usage : inverse [FICHIER]", 10, 0
    msg_err_open db "inverse : impossible d'ouvrir le fichier", 10, 0
    msg_err_read db "inverse : erreur de lecture", 10, 0
    msg_err_write db "inverse : erreur d'ecriture", 10, 0

section .bss
    tampon resb 258             ; 256 caracteres utiles + LF + octet nul

section .text
    global _start

_start:
    mov rdi, [rsp]              ; rdi = argc
    lea rsi, [rsp + 8]          ; rsi = argv

    cmp rdi, 2
    jg .err_usage

    ; Ouverture de stdin (0) ou du fichier argv[1]
    call ouvrir_entree
    cmp rax, 0
    jl .err_open
    mov r14, rax                ; r14 = descripteur d'entree

    xor r12, r12                ; r12 = nombre de caracteres utiles lus (hors LF)
    xor r13, r13                ; r13 = 1 si au moins un octet a ete lu

.boucle_lecture:
    cmp r12, 256
    jge .inverser

    ; Lecture octet par octet jusqu'au premier LF ou EOF
    mov rax, 0                  ; Numero du syscall sys_read
    mov rdi, r14
    mov rsi, tampon
    add rsi, r12
    mov rdx, 1
    syscall

    cmp rax, 0
    jl .err_read                ; Erreur de lecture
    je .fin_lecture             ; Fin de fichier (EOF)

    mov r13, 1                  ; Au moins un octet lu
    cmp byte [tampon + r12], 10 ; Saut de ligne LF
    je .inverser

    inc r12
    jmp .boucle_lecture

.fin_lecture:
    cmp r13, 0                  ; Entree totalement vide : aucune sortie
    je .succes

.inverser:
    cmp r12, 1
    jle .ecrire

    xor rbx, rbx                ; rbx = indice gauche
    mov rcx, r12
    dec rcx                     ; rcx = indice droit

.boucle_inversion:
    cmp rbx, rcx
    jge .ecrire

    mov al, [tampon + rbx]
    mov dl, [tampon + rcx]
    mov [tampon + rbx], dl
    mov [tampon + rcx], al

    inc rbx
    dec rcx
    jmp .boucle_inversion

.ecrire:
    mov byte [tampon + r12], 10 ; Saut de ligne final
    mov byte [tampon + r12 + 1], 0 ; Octet nul pour ecrire_chaine

    mov edi, 1                  ; Sortie standard
    mov rsi, tampon
    call ecrire_chaine
    cmp rax, 0
    jl .err_write

.succes:
    xor r15, r15                ; Code de sortie 0
    jmp .fermer_et_quitter

.err_usage:
    mov edi, 2
    mov rsi, msg_usage
    call ecrire_chaine
    mov r15, 1
    jmp .quitter

.err_open:
    mov edi, 2
    mov rsi, msg_err_open
    call ecrire_chaine
    mov r15, 1
    jmp .quitter

.err_read:
    mov edi, 2
    mov rsi, msg_err_read
    call ecrire_chaine
    mov r15, 1
    jmp .fermer_et_quitter

.err_write:
    mov edi, 2
    mov rsi, msg_err_write
    call ecrire_chaine
    mov r15, 1

.fermer_et_quitter:
    cmp r14, 0
    jle .quitter
    mov rax, 3                  ; Numero du syscall sys_close
    mov rdi, r14
    syscall

.quitter:
    mov rax, 60                 ; Numero du syscall sys_exit
    mov rdi, r15
    syscall
