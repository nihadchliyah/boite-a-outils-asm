; majuscules.asm - Filtre convertissant les lettres ASCII minuscules en majuscules
; Lit l'entree standard ou le fichier passe en argument via lib.asm.

extern ouvrir_entree
extern en_majuscules
extern afficher_erreur

section .data
    nom_prog      db "majuscules", 0
    msg_usage     db "usage : majuscules [FICHIER]", 10, 0
    msg_err_open  db "impossible d'ouvrir le fichier", 10, 0
    msg_err_read  db "erreur de lecture", 10, 0
    msg_err_write db "erreur d'ecriture", 10, 0

section .bss
    tampon resb 4096            ; Tampon de lecture et d'ecriture (4096 octets)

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

.boucle_lecture:
    ; Appel systeme read(r14, tampon, 4096)
    mov rax, 0                  ; Numero du syscall sys_read
    mov rdi, r14                ; Descripteur d'entree
    mov rsi, tampon             ; Adresse du tampon
    mov rdx, 4096               ; Taille maximale du bloc
    syscall

    mov rbx, msg_err_read
    cmp rax, 0
    jl .erreur                  ; Erreur de lecture (ex : repertoire)
    je .fin_lecture             ; Fin de fichier (EOF)

    mov r12, rax                ; r12 = nombre d'octets lus

    ; Conversion sur place via la bibliotheque
    mov rdi, tampon
    mov rsi, r12
    call en_majuscules

    ; Ecriture complete du bloc (gestion des ecritures partielles)
    xor r13, r13                ; r13 = nombre d'octets deja ecrits

.boucle_ecriture:
    cmp r13, r12
    jge .boucle_lecture

    mov rax, 1                  ; Numero du syscall sys_write
    mov rdi, 1                  ; Descripteur 1 : stdout
    lea rsi, [tampon + r13]     ; Suite des octets restants a ecrire
    mov rdx, r12
    sub rdx, r13                ; Nombre d'octets restants
    syscall

    mov rbx, msg_err_write
    cmp rax, 0
    jl .erreur                  ; Erreur d'ecriture (ex : /dev/full)
    je .erreur                  ; Ecriture nulle inattendue alors que rdx > 0

    add r13, rax
    jmp .boucle_ecriture

.fin_lecture:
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
