; inverse.asm - Inverse les caracteres de la premiere ligne lue sur stdin (256 max)
; N'affiche rien si l'entree est totalement vide ; sinon ajoute un saut de ligne final.

section .bss
    tampon resb 257             ; 256 caracteres utiles maximum + 1 octet pour le LF final

section .text
    global _start

_start:
    xor r12, r12                ; r12 = nombre de caracteres utiles lus (hors LF)
    xor r13, r13                ; r13 = 1 si au moins un octet a ete lu (distingue "" de "\n")

.boucle_lecture:
    cmp r12, 256                ; Limite stricte a 256 caracteres utiles
    jge .inverser

    ; Lecture octet par octet pour s'arreter des le premier LF
    mov rax, 0                  ; Numero du syscall sys_read
    mov rdi, 0                  ; Descripteur 0 : stdin
    mov rsi, tampon
    add rsi, r12                ; Position courante dans le tampon
    mov rdx, 1                  ; Lire un seul octet
    syscall

    cmp rax, 0                  ; Fin de fichier ou erreur
    jle .fin_lecture

    mov r13, 1                  ; Au moins un octet a bien ete lu

    cmp byte [tampon + r12], 10 ; Saut de ligne LF : fin de la premiere ligne
    je .inverser

    inc r12
    jmp .boucle_lecture

.fin_lecture:
    ; Si aucun octet n'a ete lu, l'entree est totalement vide : aucune sortie
    cmp r13, 0
    je .fin

.inverser:
    ; Inversion en place des caracteres de tampon[0 .. r12 - 1]
    cmp r12, 1
    jle .ajouter_lf

    xor rbx, rbx                ; rbx = indice debut (gauche)
    mov rcx, r12
    dec rcx                     ; rcx = indice fin (droite)

.boucle_inversion:
    cmp rbx, rcx
    jge .ajouter_lf

    mov al, [tampon + rbx]
    mov dl, [tampon + rcx]
    mov [tampon + rbx], dl
    mov [tampon + rcx], al

    inc rbx
    dec rcx
    jmp .boucle_inversion

.ajouter_lf:
    mov byte [tampon + r12], 10 ; Ajout d'un unique saut de ligne final
    mov rdx, r12
    inc rdx                     ; rdx = r12 + 1 octets a ecrire

    ; Appel systeme write(1, tampon, rdx)
    mov rax, 1                  ; Numero du syscall sys_write
    mov rdi, 1                  ; Descripteur 1 : stdout
    mov rsi, tampon
    syscall

.fin:
    ; Appel systeme exit(0)
    mov rax, 60                 ; Numero du syscall sys_exit
    xor rdi, rdi                ; Code de sortie 0
    syscall
