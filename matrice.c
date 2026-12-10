#define _POSIX_C_SOURCE 199309L
#include <stdio.h>
#include <time.h>

#define N 4096

static int matrice[N][N];

static double diff_ms(struct timespec debut, struct timespec fin) {
    double sec = (double)(fin.tv_sec - debut.tv_sec);
    double nsec = (double)(fin.tv_nsec - debut.tv_nsec);
    return sec * 1000.0 + nsec / 1000000.0;
}

__attribute__((noinline))
static long long somme_par_lignes(void) {
    long long total = 0;
    for (int i = 0; i < N; i++) {
        for (int j = 0; j < N; j++) {
            total += matrice[i][j];
        }
    }
    return total;
}

__attribute__((noinline))
static long long somme_par_colonnes(void) {
    long long total = 0;
    for (int j = 0; j < N; j++) {
        for (int i = 0; i < N; i++) {
            total += matrice[i][j];
        }
    }
    return total;
}

int main(void) {
    struct timespec t0, t1;
    long long s_lignes;
    long long s_colonnes;
    double ms_lignes;
    double ms_colonnes;

    for (int i = 0; i < N; i++) {
        for (int j = 0; j < N; j++) {
            matrice[i][j] = (i + j) & 0xff;
        }
    }

    clock_gettime(CLOCK_MONOTONIC, &t0);
    s_lignes = somme_par_lignes();
    clock_gettime(CLOCK_MONOTONIC, &t1);
    ms_lignes = diff_ms(t0, t1);

    clock_gettime(CLOCK_MONOTONIC, &t0);
    s_colonnes = somme_par_colonnes();
    clock_gettime(CLOCK_MONOTONIC, &t1);
    ms_colonnes = diff_ms(t0, t1);

    printf("Parcours par lignes   : %.3f ms (somme = %lld)\n", ms_lignes, s_lignes);
    printf("Parcours par colonnes : %.3f ms (somme = %lld)\n", ms_colonnes, s_colonnes);
    if (ms_lignes > 0.0) {
        printf("Rapport colonnes / lignes : %.2f x\n", ms_colonnes / ms_lignes);
    }

    if (s_lignes != s_colonnes) {
        fprintf(stderr, "Erreur : sommes differentes (%lld != %lld)\n",
                s_lignes, s_colonnes);
        return 1;
    }

    return 0;
}
