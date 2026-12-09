; majuscules.asm - Filtre convertissant les lettres ASCII minuscules en majuscules
; Lit l'entree standard par blocs de 4096 octets et ecrit le resultat sur stdout.

section .bss
    tampon resb 4096            ; Tampon de lecture et d'ecriture (4096 octets)

section .text
    global _start

_start:
.boucle_lecture:
    ; Appel systeme read(0, tampon, 4096)
    mov rax, 0                  ; Numero du syscall sys_read
    mov rdi, 0                  ; Descripteur 0 : entree standard (stdin)
    mov rsi, tampon             ; Adresse du tampon de lecture
    mov rdx, 4096               ; Nombre maximal d'octets a lire
    syscall

    ; Arret si fin de fichier (0) ou erreur (< 0)
    cmp rax, 0
    jle .fin

    mov r12, rax                ; r12 conserve le nombre d'octets lus (preserve par syscall)
    xor rbx, rbx                ; rbx sert d'indice dans le tampon

.boucle_conversion:
    cmp rbx, r12
    jge .ecriture

    mov al, [tampon + rbx]      ; al recoit l'octet courant

    ; Convertir uniquement les lettres comprises entre 'a' et 'z' (comparaison non signee)
    cmp al, 'a'
    jb .suivant
    cmp al, 'z'
    ja .suivant

    sub al, 32                  ; Passage en majuscule ASCII ('a' - 'A' = 32)
    mov [tampon + rbx], al

.suivant:
    inc rbx
    jmp .boucle_conversion

.ecriture:
    ; Appel systeme write(1, tampon, r12)
    mov rax, 1                  ; Numero du syscall sys_write
    mov rdi, 1                  ; Descripteur 1 : sortie standard (stdout)
    mov rsi, tampon             ; Adresse du tampon modifie
    mov rdx, r12                ; Ecrit exactement le nombre d'octets lus
    syscall

    jmp .boucle_lecture

.fin:
    ; Appel systeme exit(0)
    mov rax, 60                 ; Numero du syscall sys_exit
    xor rdi, rdi                ; Code de sortie 0
    syscall
