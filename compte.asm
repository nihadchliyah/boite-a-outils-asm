; compte.asm - Compteur d'octets, de lignes et de mots sur l'entree standard
; Affiche : <octets> <lignes> <mots> suivi d'un saut de ligne.

section .data
    ; Tableau de trois compteurs 64 bits : [0]=octets, [8]=lignes, [16]=mots
    compteurs dq 0, 0, 0

section .bss
    tampon resb 4096            ; Tampon de lecture par blocs de 4096 octets
    sortie resb 128             ; Tampon unique pour construire la ligne de resultat

section .text
    global _start

_start:
    xor r13, r13                ; r13 = etat dans_mot (0 = hors mot, 1 = dans un mot)

.boucle_lecture:
    ; Appel systeme read(0, tampon, 4096)
    mov rax, 0                  ; Numero du syscall sys_read
    mov rdi, 0                  ; Descripteur 0 : stdin
    mov rsi, tampon             ; Adresse du tampon de lecture
    mov rdx, 4096               ; Taille maximale du bloc
    syscall

    cmp rax, 0                  ; Fin de fichier (0) ou erreur (< 0)
    jle .formater_sortie

    mov r12, rax                ; r12 = nombre d'octets lus dans ce bloc
    add [compteurs], r12        ; Ajout au total d'octets
    xor rbx, rbx                ; rbx = indice courant dans le tampon

.boucle_octets:
    cmp rbx, r12
    jge .boucle_lecture

    mov al, [tampon + rbx]      ; al = octet courant

    ; Un saut de ligne (LF = 10) incremente le compteur de lignes et termine un mot
    cmp al, 10
    jne .verifier_separateur
    inc qword [compteurs + 8]
    xor r13, r13
    jmp .octet_suivant

.verifier_separateur:
    ; Espace (32) et tabulation (9) terminent egalement un mot
    cmp al, ' '
    je .hors_mot
    cmp al, 9
    je .hors_mot

    ; Caractere non separateur : debut d'un nouveau mot si l'etat etait 0
    cmp r13, 0
    jne .octet_suivant
    mov r13, 1
    inc qword [compteurs + 16]
    jmp .octet_suivant

.hors_mot:
    xor r13, r13

.octet_suivant:
    inc rbx
    jmp .boucle_octets

.formater_sortie:
    ; Construction de la chaine de droite a gauche dans sortie (indice 127 -> 0)
    mov byte [sortie + 127], 10 ; Saut de ligne final
    mov rsi, 126                ; rsi = position d'ecriture courante dans sortie
    mov rbx, 10                 ; rbx = diviseur decimal
    mov r8, 2                   ; r8 = indice du compteur traite (2=mots, 1=lignes, 0=octets)

.boucle_compteur:
    mov rax, [compteurs + r8 * 8]

.boucle_chiffres:
    xor rdx, rdx                ; rdx doit etre nul avant la division non signee 64 bits
    div rbx                     ; rax = quotient, rdx = reste (0..9)
    add dl, '0'
    mov [sortie + rsi], dl
    dec rsi
    cmp rax, 0
    jne .boucle_chiffres

    ; Inserer un espace entre les compteurs (pas avant le premier)
    cmp r8, 0
    je .ecrire_sortie
    mov byte [sortie + rsi], ' '
    dec rsi
    dec r8
    jmp .boucle_compteur

.ecrire_sortie:
    inc rsi                     ; Premier octet valide dans sortie
    mov rdx, 128
    sub rdx, rsi                ; rdx = longueur totale a ecrire
    add rsi, sortie             ; rsi = adresse de debut du message

    ; Appel systeme write(1, rsi, rdx)
    mov rax, 1                  ; Numero du syscall sys_write
    mov rdi, 1                  ; Descripteur 1 : stdout
    syscall

    ; Appel systeme exit(0)
    mov rax, 60                 ; Numero du syscall sys_exit
    xor rdi, rdi                ; Code de retour 0
    syscall
