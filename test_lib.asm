; test_lib.asm - Programme de test unitaire de lib.asm
; Verifie les valeurs de retour et la preservation des registres callee-saved.
; Sort avec 0 si tout reussit, ou le numero de la verification en echec (1..11).

extern longueur
extern ecrire_chaine
extern entier_vers_decimal
extern en_majuscules
extern compter_lignes
extern ouvrir_entree

section .data
    str_vide    db 0
    str_bonjour db "bonjour", 0
    exp_dec_0   db "0", 0
    exp_dec_n   db "98765", 0
    maj_buf     db "@", 96, "azAZ{"
    exp_maj     db "@", 96, "AZAZ{"
    lignes_0    db "abc"
    lignes_3    db "a", 10, "b", 10, 10, "c"
    nom_prog    db "test_lib", 0
    nom_absent  db "/tmp/fichier_inexistant_asm_tp2_test", 0
    argv_dummy  dq nom_prog, 0
    argv_absent dq nom_prog, nom_absent, 0

section .bss
    dec_buf resb 24

section .text
    global _start

_start:
    ; Valeurs reperes dans les six registres preserves (System V AMD64)
    mov rbx, 0x1111222233334444
    mov rbp, 0x2222333344445555
    mov r12, 0x3333444455556666
    mov r13, 0x4444555566667777
    mov r14, 0x5555666677778888
    mov r15, 0x6666777788889999

    ; 1. longueur("") == 0
    mov rdi, str_vide
    call longueur
    cmp rax, 0
    jne .fail_1

    ; 2. longueur("bonjour") == 7
    mov rdi, str_bonjour
    call longueur
    cmp rax, 7
    jne .fail_2

    ; 3. entier_vers_decimal(0, dec_buf) == 1 et "0\0"
    mov rdi, 0
    mov rsi, dec_buf
    call entier_vers_decimal
    cmp rax, 1
    jne .fail_3
    cmp byte [dec_buf], '0'
    jne .fail_3
    cmp byte [dec_buf + 1], 0
    jne .fail_3

    ; 4. entier_vers_decimal(98765, dec_buf) == 5 et "98765\0"
    mov rdi, 98765
    mov rsi, dec_buf
    call entier_vers_decimal
    cmp rax, 5
    jne .fail_4
    xor rcx, rcx
.cmp_dec:
    cmp rcx, 6
    jge .test_5
    mov al, [dec_buf + rcx]
    cmp al, [exp_dec_n + rcx]
    jne .fail_4
    inc rcx
    jmp .cmp_dec

.test_5:
    ; 5. en_majuscules("@`azAZ{", 7) -> "@`AZAZ{"
    mov rdi, maj_buf
    mov rsi, 7
    call en_majuscules
    xor rcx, rcx
.cmp_maj:
    cmp rcx, 7
    jge .test_6
    mov al, [maj_buf + rcx]
    cmp al, [exp_maj + rcx]
    jne .fail_5
    inc rcx
    jmp .cmp_maj

.test_6:
    ; 6. compter_lignes("abc", 3) == 0
    mov rdi, lignes_0
    mov rsi, 3
    call compter_lignes
    cmp rax, 0
    jne .fail_6

    ; 7. compter_lignes("a\nb\n\nc", 6) == 3
    mov rdi, lignes_3
    mov rsi, 6
    call compter_lignes
    cmp rax, 3
    jne .fail_7

    ; 8. ecrire_chaine(1, "") == 0 et ecrire_chaine(-1, "bonjour") < 0
    mov edi, 1
    mov rsi, str_vide
    call ecrire_chaine
    cmp rax, 0
    jne .fail_8
    mov edi, -1
    mov rsi, str_bonjour
    call ecrire_chaine
    cmp rax, 0
    jge .fail_8

    ; 9. ouvrir_entree(1, argv_dummy) == 0
    mov rdi, 1
    mov rsi, argv_dummy
    call ouvrir_entree
    cmp rax, 0
    jne .fail_9

    ; 10. ouvrir_entree(2, argv_absent) < 0
    mov rdi, 2
    mov rsi, argv_absent
    call ouvrir_entree
    cmp rax, 0
    jge .fail_10

    ; 11. Verification de l'integrite des six registres preserves
    mov rax, 0x1111222233334444
    cmp rbx, rax
    jne .fail_11
    mov rax, 0x2222333344445555
    cmp rbp, rax
    jne .fail_11
    mov rax, 0x3333444455556666
    cmp r12, rax
    jne .fail_11
    mov rax, 0x4444555566667777
    cmp r13, rax
    jne .fail_11
    mov rax, 0x5555666677778888
    cmp r14, rax
    jne .fail_11
    mov rax, 0x6666777788889999
    cmp r15, rax
    jne .fail_11

    xor rdi, rdi
    jmp .exit

.fail_1:
    mov rdi, 1
    jmp .exit
.fail_2:
    mov rdi, 2
    jmp .exit
.fail_3:
    mov rdi, 3
    jmp .exit
.fail_4:
    mov rdi, 4
    jmp .exit
.fail_5:
    mov rdi, 5
    jmp .exit
.fail_6:
    mov rdi, 6
    jmp .exit
.fail_7:
    mov rdi, 7
    jmp .exit
.fail_8:
    mov rdi, 8
    jmp .exit
.fail_9:
    mov rdi, 9
    jmp .exit
.fail_10:
    mov rdi, 10
    jmp .exit
.fail_11:
    mov rdi, 11

.exit:
    mov rax, 60
    syscall

section .note.GNU-stack noalloc noexec nowrite progbits
