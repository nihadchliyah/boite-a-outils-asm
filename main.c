#include <stdio.h>
#include "texte.h"

int main(void) {
    char message[] = "Bonjour le Lab 42!\nDeuxieme ligne.\n";
    char nombre[24];
    size_t len;
    size_t lignes;
    size_t chiffres;
    long ecrits;

    len = longueur(message);
    lignes = compter_lignes(message, len);
    en_majuscules(message, len);
    chiffres = entier_vers_decimal((unsigned long)lignes, nombre);

    ecrits = ecrire_chaine(1, "Texte converti :\n");
    if (ecrits < 0) {
        return 1;
    }
    ecrits = ecrire_chaine(1, message);
    if (ecrits < 0) {
        return 1;
    }

    printf("Longueur : %zu octets, Lignes : %s (%zu chiffre(s))\n",
           len, nombre, chiffres);

    return 0;
}
