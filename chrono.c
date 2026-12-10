#define _POSIX_C_SOURCE 199309L
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include "texte.h"

#define TAILLE_TAMPON (16 * 1024 * 1024)
#define ESSAIS 7

void en_majuscules_c(char *tampon, size_t n);
size_t compter_lignes_c(const char *tampon, size_t n);

static void remplir_tampon(char *tampon, size_t n) {
    static const char motif[] = "AbCdEfGhIjKlMnOpQrStUvWxYz 0123456789\n";
    size_t len = sizeof(motif) - 1;
    for (size_t i = 0; i < n; i++) {
        tampon[i] = motif[i % len];
    }
}

static double diff_ms(struct timespec debut, struct timespec fin) {
    double sec = (double)(fin.tv_sec - debut.tv_sec);
    double nsec = (double)(fin.tv_nsec - debut.tv_nsec);
    return sec * 1000.0 + nsec / 1000000.0;
}

static double mediane(double valeurs[ESSAIS]) {
    for (int i = 0; i < ESSAIS - 1; i++) {
        for (int j = i + 1; j < ESSAIS; j++) {
            if (valeurs[j] < valeurs[i]) {
                double tmp = valeurs[i];
                valeurs[i] = valeurs[j];
                valeurs[j] = tmp;
            }
        }
    }
    return valeurs[ESSAIS / 2];
}

int main(void) {
    char *tampon = malloc(TAILLE_TAMPON);
    double temps[ESSAIS];
    struct timespec t0, t1;
    volatile size_t puits = 0;

    if (!tampon) {
        fprintf(stderr, "Erreur d'allocation memoire\n");
        return 1;
    }

    /* 1. en_majuscules (NASM) */
    for (int e = 0; e < ESSAIS; e++) {
        remplir_tampon(tampon, TAILLE_TAMPON);
        clock_gettime(CLOCK_MONOTONIC, &t0);
        en_majuscules(tampon, TAILLE_TAMPON);
        clock_gettime(CLOCK_MONOTONIC, &t1);
        temps[e] = diff_ms(t0, t1);
    }
    printf("en_majuscules (NASM)   : mediane = %.3f ms\n", mediane(temps));

    /* 2. en_majuscules_c (C) */
    for (int e = 0; e < ESSAIS; e++) {
        remplir_tampon(tampon, TAILLE_TAMPON);
        clock_gettime(CLOCK_MONOTONIC, &t0);
        en_majuscules_c(tampon, TAILLE_TAMPON);
        clock_gettime(CLOCK_MONOTONIC, &t1);
        temps[e] = diff_ms(t0, t1);
    }
    printf("en_majuscules_c (C)    : mediane = %.3f ms\n", mediane(temps));

    /* 3. compter_lignes (NASM) */
    remplir_tampon(tampon, TAILLE_TAMPON);
    for (int e = 0; e < ESSAIS; e++) {
        clock_gettime(CLOCK_MONOTONIC, &t0);
        puits = compter_lignes(tampon, TAILLE_TAMPON);
        clock_gettime(CLOCK_MONOTONIC, &t1);
        temps[e] = diff_ms(t0, t1);
    }
    size_t lignes_asm = puits;
    printf("compter_lignes (NASM)  : mediane = %.3f ms (lignes = %zu)\n",
           mediane(temps), lignes_asm);

    /* 4. compter_lignes_c (C) */
    for (int e = 0; e < ESSAIS; e++) {
        clock_gettime(CLOCK_MONOTONIC, &t0);
        puits = compter_lignes_c(tampon, TAILLE_TAMPON);
        clock_gettime(CLOCK_MONOTONIC, &t1);
        temps[e] = diff_ms(t0, t1);
    }
    size_t lignes_c = puits;
    printf("compter_lignes_c (C)   : mediane = %.3f ms (lignes = %zu)\n",
           mediane(temps), lignes_c);

    free(tampon);

    if (lignes_asm != lignes_c) {
        fprintf(stderr, "Ecart entre compter_lignes et compter_lignes_c\n");
        return 1;
    }
    return 0;
}
