; compte.asm - Compteur d'octets, de lignes et de mots
; Lit stdin ou le fichier passe en argument et affiche : <octets> <lignes> <mots>.

extern ouvrir_entree
extern compter_lignes
extern entier_vers_decimal
extern ecrire_chaine
extern afficher_erreur

section .data
    ; Tableau de trois compteurs 64 bits : [0]=octets, [8]=lignes, [16]=mots
    compteurs     dq 0, 0, 0
    nom_prog      db "compte", 0
    msg_usage     db "usage : compte [FICHIER]", 10, 0
    msg_err_open  db "impossible d'ouvrir le fichier", 10, 0
    msg_err_read  db "erreur de lecture", 10, 0
    msg_err_write db "erreur d'ecriture", 10, 0

section .bss
    tampon resb 4096            ; Tampon de lecture par blocs de 4096 octets
    sortie resb 128             ; Tampon unique pour la ligne de resultat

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
    xor r13, r13                ; r13 = etat dans_mot (0 = hors mot, 1 = dans un mot)

.boucle_lecture:
    ; Appel systeme read(r14, tampon, 4096)
    mov rax, 0                  ; Numero du syscall sys_read
    mov rdi, r14
    mov rsi, tampon
    mov rdx, 4096
    syscall

    mov rbx, msg_err_read
    cmp rax, 0
    jl .erreur                  ; Erreur de lecture
    je .formater_sortie         ; Fin de fichier

    mov r12, rax                ; r12 = nombre d'octets lus dans ce bloc
    add [compteurs], r12        ; Mise a jour du compteur d'octets

    ; Comptage des sauts de ligne via la bibliotheque
    mov rdi, tampon
    mov rsi, r12
    call compter_lignes
    add [compteurs + 8], rax

    ; Comptage des mots en conservant l'etat r13 entre deux blocs
    xor rbx, rbx                ; rbx = indice courant dans tampon

.boucle_mots:
    cmp rbx, r12
    jge .boucle_lecture

    mov al, [tampon + rbx]
    cmp al, 10                  ; LF
    je .hors_mot
    cmp al, ' '                 ; Espace
    je .hors_mot
    cmp al, 9                   ; Tabulation
    je .hors_mot

    cmp r13, 0
    jne .octet_suivant
    mov r13, 1
    inc qword [compteurs + 16]
    jmp .octet_suivant

.hors_mot:
    xor r13, r13

.octet_suivant:
    inc rbx
    jmp .boucle_mots

.formater_sortie:
    ; Construction de "<octets> <lignes> <mots>\n\0" avec entier_vers_decimal
    mov r15, sortie             ; r15 = curseur d'ecriture dans sortie

    mov rdi, [compteurs]
    mov rsi, r15
    call entier_vers_decimal
    add r15, rax
    mov byte [r15], ' '
    inc r15

    mov rdi, [compteurs + 8]
    mov rsi, r15
    call entier_vers_decimal
    add r15, rax
    mov byte [r15], ' '
    inc r15

    mov rdi, [compteurs + 16]
    mov rsi, r15
    call entier_vers_decimal
    add r15, rax
    mov byte [r15], 10          ; Saut de ligne final
    inc r15
    mov byte [r15], 0           ; Octet nul pour ecrire_chaine

    mov edi, 1                  ; Sortie standard
    mov rsi, sortie
    call ecrire_chaine
    mov rbx, msg_err_write
    cmp rax, 0
    jl .erreur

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
