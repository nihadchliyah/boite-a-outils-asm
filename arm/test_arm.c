#include <stddef.h>
#include <stdio.h>

size_t compter_lignes(const char *tampon, size_t n);

int main(void) {
    const char *cas1 = "";
    const char *cas2 = "sans saut de ligne";
    const char *cas3 = "un\ndeux\n\ntrois\n";

    size_t r1 = compter_lignes(cas1, 0);
    size_t r2 = compter_lignes(cas2, 19);
    size_t r3 = compter_lignes(cas3, 15);

    printf("test 1 (vide)    : %zu (attendu 0)\n", r1);
    printf("test 2 (sans LF) : %zu (attendu 0)\n", r2);
    printf("test 3 (4 LF)    : %zu (attendu 4)\n", r3);

    if (r1 != 0 || r2 != 0 || r3 != 4) {
        return 1;
    }

    printf("Option AArch64 OK.\n");
    return 0;
}
