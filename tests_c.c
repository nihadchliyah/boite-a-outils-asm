#include <ctype.h>
#include <limits.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include "texte.h"

static int verifier(const char *nom, int condition) {
    if (condition) {
        printf("[OK] %s\n", nom);
        return 0;
    }
    printf("[ECHEC] %s\n", nom);
    return 1;
}

static int test_longueur_chaine(const char *nom, const char *s) {
    return verifier(nom, longueur(s) == strlen(s));
}

static int test_majuscules_ref(const char *nom, const char *entree, size_t n) {
    char obtenu[64];
    char attendu[64];
    size_t len = strlen(entree);

    if (len >= sizeof(obtenu)) {
        return verifier(nom, 0);
    }

    memcpy(obtenu, entree, len + 1);
    memcpy(attendu, entree, len + 1);

    en_majuscules(obtenu, n);
    for (size_t i = 0; i < n; i++) {
        attendu[i] = (char)toupper((unsigned char)attendu[i]);
    }

    return verifier(nom, memcmp(obtenu, attendu, len + 1) == 0);
}

static int test_decimal_ref(const char *nom, unsigned long valeur) {
    char obtenu[32];
    char attendu[32];
    size_t ret = entier_vers_decimal(valeur, obtenu);
    int len_c = snprintf(attendu, sizeof(attendu), "%lu", valeur);

    return verifier(nom,
                    len_c > 0 &&
                    ret == (size_t)len_c &&
                    strcmp(obtenu, attendu) == 0);
}

static size_t compter_lignes_ref(const char *s, size_t n) {
    size_t total = 0;
    for (size_t i = 0; i < n; i++) {
        if (s[i] == '\n') {
            total++;
        }
    }
    return total;
}

int main(void) {
    int echecs = 0;
    int tube[2];
    char lu[16];
    ssize_t n_lu;

    /* 1-3. longueur comparee a strlen */
    echecs += test_longueur_chaine("longueur : chaine vide", "");
    echecs += test_longueur_chaine("longueur : bonjour", "bonjour");
    echecs += test_longueur_chaine("longueur : multilignes et ponctuation", "Lab 42!\nLigne 2\tfin.");

    /* 4-7. en_majuscules comparee a toupper et cas limites */
    echecs += test_majuscules_ref("en_majuscules : n nul (chaine inchangee)", "abcXYZ", 0);
    echecs += test_majuscules_ref("en_majuscules : chaine vide", "", 0);
    echecs += test_majuscules_ref("en_majuscules : bornes @ [ ` { a z A Z", "@[`{azAZ", 8);
    echecs += test_majuscules_ref("en_majuscules : phrase mixte 0-9", "Test C/ASM 2026!\n", 17);

    /* 8-10. entier_vers_decimal comparee a snprintf(%lu) */
    echecs += test_decimal_ref("entier_vers_decimal : valeur 0", 0UL);
    echecs += test_decimal_ref("entier_vers_decimal : valeur 42069", 42069UL);
    echecs += test_decimal_ref("entier_vers_decimal : valeur ULONG_MAX", ULONG_MAX);

    /* 11-13. compter_lignes */
    echecs += verifier("compter_lignes : n nul",
                       compter_lignes("\n\n", 0) == 0);
    echecs += verifier("compter_lignes : sans saut de ligne",
                       compter_lignes("abcdef", 6) == compter_lignes_ref("abcdef", 6));
    echecs += verifier("compter_lignes : plusieurs sauts de ligne",
                       compter_lignes("\na\n\nb\nc\n", 8) == compter_lignes_ref("\na\n\nb\nc\n", 8));

    /* 14-15. ecrire_chaine (tube valide + fd invalide) */
    if (pipe(tube) == 0) {
        long w = ecrire_chaine(tube[1], "test_tube\n");
        n_lu = read(tube[0], lu, sizeof(lu));
        close(tube[0]);
        close(tube[1]);
        echecs += verifier("ecrire_chaine : ecriture dans un tube",
                           w == 10 && n_lu == 10 && memcmp(lu, "test_tube\n", 10) == 0);
    } else {
        echecs += verifier("ecrire_chaine : creation du tube", 0);
    }

    echecs += verifier("ecrire_chaine : descripteur invalide (-1)",
                       ecrire_chaine(-1, "erreur") < 0);

    if (echecs > 0) {
        printf("Total echecs : %d\n", echecs);
        return 1;
    }

    printf("Toutes les verifications C ont reussi (15/15).\n");
    return 0;
}
