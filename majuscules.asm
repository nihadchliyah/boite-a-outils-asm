; majuscules.asm - Filtre convertissant les lettres ASCII minuscules en majuscules
; Lit l'entree standard ou le fichier passe en argument via lib.asm.

extern ouvrir_entree
extern en_majuscules
extern ecrire_chaine

section .data
    msg_usage db "majuscules : usage : majuscules [FICHIER]", 10, 0
    msg_err_open db "majuscules : impossible d'ouvrir le fichier", 10, 0
    msg_err_read db "majuscules : erreur de lecture", 10, 0
    msg_err_write db "majuscules : erreur d'ecriture", 10, 0

section .bss
    tampon resb 4096            ; Tampon de lecture et d'ecriture (4096 octets)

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
    mov r14, rax                ; r14 = descripteur d'entree (preserve par call/syscall)

.boucle_lecture:
    ; Appel systeme read(r14, tampon, 4096)
    mov rax, 0                  ; Numero du syscall sys_read
    mov rdi, r14                ; Descripteur d'entree
    mov rsi, tampon             ; Adresse du tampon
    mov rdx, 4096               ; Taille maximale du bloc
    syscall

    cmp rax, 0
    jl .err_read                ; Erreur de lecture (ex : repertoire)
    je .fin_lecture             ; Fin de fichier (EOF)

    mov r12, rax                ; r12 = nombre d'octets lus

    ; Conversion sur place via la bibliotheque
    mov rdi, tampon
    mov rsi, r12
    call en_majuscules

    ; Appel systeme write(1, tampon, r12)
    mov rax, 1                  ; Numero du syscall sys_write
    mov rdi, 1                  ; Descripteur 1 : stdout
    mov rsi, tampon
    mov rdx, r12
    syscall

    cmp rax, 0
    jl .err_write               ; Erreur d'ecriture (ex : /dev/full)

    jmp .boucle_lecture

.fin_lecture:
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
