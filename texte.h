/* texte.h -- interface C de la bibliotheque libtexte (ecrite en NASM x86-64) */
#ifndef TEXTE_H
#define TEXTE_H

#include <stddef.h>

size_t longueur(const char *chaine);
long   ecrire_chaine(int fd, const char *chaine);
size_t entier_vers_decimal(unsigned long valeur, char *tampon);
void   en_majuscules(char *tampon, size_t n);
size_t compter_lignes(const char *tampon, size_t n);

#endif
