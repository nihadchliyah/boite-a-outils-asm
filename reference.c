#include <stddef.h>

void en_majuscules_c(char *tampon, size_t n) {
    for (size_t i = 0; i < n; i++) {
        if (tampon[i] >= 'a' && tampon[i] <= 'z') {
            tampon[i] = (char)(tampon[i] - 32);
        }
    }
}

size_t compter_lignes_c(const char *tampon, size_t n) {
    size_t total = 0;
    for (size_t i = 0; i < n; i++) {
        if (tampon[i] == '\n') {
            total++;
        }
    }
    return total;
}
