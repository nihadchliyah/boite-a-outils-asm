; lib.asm - Bibliotheque de fonctions conformes a la convention System V AMD64
; Exporte : longueur, ecrire_chaine, afficher_erreur, entier_vers_decimal,
;           en_majuscules, compter_lignes, ouvrir_entree.

default rel

section .rodata
    err_sep db " : ", 0

section .text
    global longueur
    global ecrire_chaine
    global afficher_erreur
    global entier_vers_decimal
    global en_majuscules
    global compter_lignes
    global ouvrir_entree

; ------------------------------------------------------------------------------
; longueur(chaine)
; Role    : Calcule la longueur d'une chaine terminee par un octet nul.
; Entrees : rdi = adresse de la chaine (const char *chaine)
; Retour  : rax = nombre d'octets avant l'octet nul (size_t)
; Registres modifies : rax
; ------------------------------------------------------------------------------
longueur:
    xor rax, rax                ; rax = compteur d'octets
.boucle:
    cmp byte [rdi + rax], 0
    je .fin
    inc rax
    jmp .boucle
.fin:
    ret

; ------------------------------------------------------------------------------
; ecrire_chaine(fd, chaine)
; Role    : Ecrit une chaine terminee par un octet nul sur le descripteur fd.
;           Appelle longueur pour obtenir la taille a ecrire.
; Entrees : edi = descripteur de fichier (int fd)
;           rsi = adresse de la chaine (const char *chaine)
; Retour  : rax = retour de sys_write (octets ecrits ou -errno)
; Registres modifies : rax, rcx, rdi, rsi, rdx, r11
; ------------------------------------------------------------------------------
ecrire_chaine:
    push rbx                    ; Sauvegarde des registres preserves utilises
    push r12
    sub rsp, 8                  ; Alignement de rsp sur 16 octets avant call

    movsxd rbx, edi             ; rbx = fd etendu sur 64 bits
    mov r12, rsi                ; r12 = adresse de la chaine

    mov rdi, r12                ; Argument 1 de longueur : chaine
    call longueur

    mov rdx, rax                ; rdx = longueur obtenue
    mov rax, 1                  ; Numero du syscall sys_write
    mov rdi, rbx                ; Descripteur de destination
    mov rsi, r12                ; Adresse du tampon
    syscall

    add rsp, 8
    pop r12
    pop rbx
    ret

; ------------------------------------------------------------------------------
; afficher_erreur(programme, message)
; Role    : Affiche "<programme> : <message>" sur la sortie d'erreur (fd 2).
; Entrees : rdi = nom du programme (const char *programme)
;           rsi = message d'erreur termine par '\0' (const char *message)
; Retour  : aucun (void)
; Registres modifies : rax, rcx, rdi, rsi, rdx, r11
; ------------------------------------------------------------------------------
afficher_erreur:
    push rbx
    push r12
    sub rsp, 8                  ; Alignement de rsp sur 16 octets avant call

    mov rbx, rdi                ; rbx = nom du programme
    mov r12, rsi                ; r12 = message d'erreur

    mov edi, 2
    mov rsi, rbx
    call ecrire_chaine

    mov edi, 2
    lea rsi, [err_sep]
    call ecrire_chaine

    mov edi, 2
    mov rsi, r12
    call ecrire_chaine

    add rsp, 8
    pop r12
    pop rbx
    ret

; ------------------------------------------------------------------------------
; entier_vers_decimal(valeur, tampon)
; Role    : Convertit un entier non signe 64 bits en chaine decimale suivie d'un '\0'.
; Entrees : rdi = entier non signe (unsigned long valeur)
;           rsi = adresse d'un tampon d'au moins 21 octets (char *tampon)
; Retour  : rax = nombre de chiffres ecrits (hors octet nul final)
; Registres modifies : rax, rcx, rdx, r8, r9, r10
; ------------------------------------------------------------------------------
entier_vers_decimal:
    mov rax, rdi                ; rax = valeur a convertir
    xor rcx, rcx                ; rcx = nombre de chiffres generes
    mov r8, 10                  ; r8 = base decimale

.boucle_division:
    xor rdx, rdx                ; rdx nul avant la division 64 bits
    div r8                      ; rax = quotient, rdx = chiffre (0..9)
    add dl, '0'
    mov [rsi + rcx], dl
    inc rcx
    test rax, rax
    jnz .boucle_division

    mov byte [rsi + rcx], 0     ; Octet nul de fin de chaine

    ; Inversion des chiffres ecrits dans l'ordre inverse
    xor r9, r9                  ; r9 = indice gauche
    mov r10, rcx
    dec r10                     ; r10 = indice droit

.boucle_inversion:
    cmp r9, r10
    jge .fin
    mov al, [rsi + r9]
    mov dl, [rsi + r10]
    mov [rsi + r9], dl
    mov [rsi + r10], al
    inc r9
    dec r10
    jmp .boucle_inversion

.fin:
    mov rax, rcx                ; Retourne le nombre de chiffres ecrits
    ret

; ------------------------------------------------------------------------------
; en_majuscules(tampon, n)
; Role    : Convertit sur place les lettres ASCII minuscules d'un tampon en majuscules.
; Entrees : rdi = adresse du tampon (char *tampon)
;           rsi = nombre d'octets a traiter (size_t n)
; Retour  : aucun (void)
; Registres modifies : rax, rcx
; ------------------------------------------------------------------------------
en_majuscules:
    xor rcx, rcx                ; rcx = indice courant dans le tampon
.boucle:
    cmp rcx, rsi
    jae .fin

    mov al, [rdi + rcx]
    cmp al, 'a'
    jb .suivant
    cmp al, 'z'
    ja .suivant

    sub al, 32                  ; Conversion minuscule -> majuscule ASCII
    mov [rdi + rcx], al

.suivant:
    inc rcx
    jmp .boucle
.fin:
    ret

; ------------------------------------------------------------------------------
; compter_lignes(tampon, n)
; Role    : Compte le nombre de caracteres de saut de ligne (LF = 10) dans un tampon.
; Entrees : rdi = adresse du tampon (const char *tampon)
;           rsi = nombre d'octets a inspecter (size_t n)
; Retour  : rax = nombre de caracteres LF trouves (size_t)
; Registres modifies : rax, rcx
; ------------------------------------------------------------------------------
compter_lignes:
    xor rax, rax                ; rax = compteur de lignes
    xor rcx, rcx                ; rcx = indice courant
.boucle:
    cmp rcx, rsi
    jae .fin

    cmp byte [rdi + rcx], 10
    jne .suivant
    inc rax

.suivant:
    inc rcx
    jmp .boucle
.fin:
    ret

; ------------------------------------------------------------------------------
; ouvrir_entree(argc, argv)
; Role    : Retourne 0 pour stdin s'il n'y a pas d'argument, sinon ouvre argv[1] en lecture.
; Entrees : rdi = argc (long)
;           rsi = adresse de argv[0] (char **argv)
; Retour  : rax = 0 (stdin), descripteur >= 0 ou -errno retourne par sys_open
; Registres modifies : rax, rcx, rdi, rsi, rdx, r11
; ------------------------------------------------------------------------------
ouvrir_entree:
    cmp rdi, 1
    jle .stdin

    ; Appel systeme open(argv[1], O_RDONLY, 0)
    mov rdi, [rsi + 8]          ; argv[1]
    mov rax, 2                  ; Numero du syscall sys_open
    xor rsi, rsi                ; O_RDONLY = 0
    xor rdx, rdx                ; Mode inutilise en lecture seule
    syscall
    ret

.stdin:
    xor rax, rax                ; Descripteur 0 (entree standard)
    ret

section .note.GNU-stack noalloc noexec nowrite progbits
