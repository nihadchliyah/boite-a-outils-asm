// arm/compter_lignes.s - Comptage des sauts de ligne ('\n') en AArch64 (AAPCS64)
// Entrees : x0 = adresse du tampon, x1 = nombre d'octets n
// Retour  : x0 = nombre d'octets LF (10)
// Registres modifies : x0, x2, x3, w4

.arch armv8-a
.text
.global compter_lignes
.type compter_lignes, %function

compter_lignes:
    mov     x2, x0              // x2 = adresse du tampon
    mov     x0, #0              // x0 = compteur de lignes (retour)
    mov     x3, #0              // x3 = indice courant i

.boucle:
    cmp     x3, x1
    b.hs    .fin                // Si i >= n (non signe), sortir
    ldrb    w4, [x2, x3]        // Lecture d'un octet dans w4
    cmp     w4, #10             // Comparaison avec '\n' (10)
    b.ne    .suivant
    add     x0, x0, #1          // Incrementation du compteur

.suivant:
    add     x3, x3, #1          // i++
    b       .boucle

.fin:
    ret
.size compter_lignes, .-compter_lignes

.section .note.GNU-stack,"",%progbits
