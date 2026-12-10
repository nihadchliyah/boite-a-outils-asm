; inverse.asm - Inverse les caracteres de la premiere ligne (256 max)
; Lit l'entree standard ou le fichier passe en argument via lib.asm.

extern ouvrir_entree
extern ecrire_chaine
extern afficher_erreur

section .data
    nom_prog      db "inverse", 0
    msg_usage     db "usage : inverse [FICHIER]", 10, 0
    msg_err_open  db "impossible d'ouvrir le fichier", 10, 0
    msg_err_read  db "erreur de lecture", 10, 0
    msg_err_write db "erreur d'ecriture", 10, 0

section .bss
    tampon resb 258             ; 256 caracteres utiles + LF + octet nul

section .text
    global _start

_start:
    xor r14, r14                ; r14 = descripteur d'entree (0 = stdin)
    mov rdi, [rsp]              ; rdi = argc
    lea rsi, [rsp + 8]          ; rsi = argv

    mov rbx, msg_usage
    cmp rdi, 2
    jg .erreur

    ; Ouverture de stdin (0) ou du fichier argv[1]
    call ouvrir_entree
    mov rbx, msg_err_open
    cmp rax, 0
    jl .erreur
    mov r14, rax

    xor r12, r12                ; r12 = nombre de caracteres utiles lus (hors LF)
    xor r13, r13                ; r13 = 1 si au moins un octet a ete lu

.boucle_lecture:
    cmp r12, 256
    jge .inverser

    ; Lecture par bloc jusqu'a 256 octets au total
    mov rax, 0                  ; Numero du syscall sys_read
    mov rdi, r14
    lea rsi, [tampon + r12]     ; Suite du tampon deja rempli
    mov rdx, 256
    sub rdx, r12                ; Place restante avant la limite de 256 octets
    syscall

    mov rbx, msg_err_read
    cmp rax, 0
    jl .erreur                  ; Erreur de lecture
    je .fin_lecture             ; Fin de fichier (EOF)

    mov r13, 1                  ; Au moins un octet lu
    mov r8, r12
    add r8, rax                 ; r8 = fin de la tranche lue dans ce bloc

.chercher_lf:
    cmp r12, r8
    jge .boucle_lecture
    cmp byte [tampon + r12], 10 ; Saut de ligne LF : fin de la premiere ligne
    je .inverser
    inc r12
    jmp .chercher_lf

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
    mov rbx, msg_err_write
    cmp rax, 0
    jl .erreur

.succes:
    xor r15, r15                ; Code de sortie 0
    jmp .fermer_et_quitter

.erreur:
    mov rdi, nom_prog
    mov rsi, rbx
    call afficher_erreur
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

section .note.GNU-stack noalloc noexec nowrite progbits
