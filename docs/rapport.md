# Rapport technique — Bibliothèque de texte en assembleur x86-64 appelée depuis le C

## 1. Environnement et outils

- **Architecture du poste** : `x86_64` (exécution native pour tous les binaires x86-64 ; émulation `qemu-aarch64` uniquement pour l'option AArch64).
- **Processeur** : `13th Gen Intel(R) Core(TM) i7-1355U` (`lscpu` : 12 cœurs logiques exposés au conteneur Linux Debian 12).
- **Assembleur** : `NASM version 2.16.01`
- **Compilateur C** : `gcc (Debian 12.2.0-14+deb12u1) 12.2.0`
- **Éditeur de liens / archiveur / désassembleur** : `GNU Binutils 2.40` (`ld`, `ar`, `objdump`, `nm`)

Commandes pour reproduire les informations d'environnement, la construction et les tests :

```bash
uname -m
nasm -v
gcc --version | head -n 1
getconf LEVEL1_DCACHE_LINESIZE
make
nm libtexte.a | grep ' T '
./demo
make test
```

Sortie obtenue lors de la vérification :

```text
$ nm libtexte.a | grep ' T '
000000000000003c T afficher_erreur
00000000000000e8 T compter_lignes
000000000000000f T ecrire_chaine
00000000000000ca T en_majuscules
000000000000007c T entier_vers_decimal
0000000000000000 T longueur
0000000000000102 T ouvrir_entree

$ ./demo
Texte converti :
BONJOUR LE LAB 42!
DEUXIEME LIGNE.
Longueur : 35 octets, Lignes : 2 (1 chiffre(s))
```

La suite complète `make test` passe sans avertissement (`test_lib` : 11 vérifications, `tests.sh` : 22 tests shell des filtres, `tests_c` : 15 vérifications comparées à `strlen`, `toupper` et `snprintf` avec `%lu`).

---

## 2. Interface C et convention d'appel System V AMD64

L'en-tête `texte.h` expose les cinq fonctions de traitement de texte regroupées dans l'archive statique `libtexte.a` (produite par `ar rcs libtexte.a lib.o`). Le fichier `lib.asm` active `default rel` (adressage relatif à `rip` via `lea`, compatible avec les exécutables PIE produits par GCC sans `-no-pie`) et déclare `section .note.GNU-stack noalloc noexec nowrite progbits` dans tous les fichiers `.asm` afin de conserver une pile non exécutable (`RW`) sans avertissement de `ld`.

| Fonction (`texte.h`) | 1er argument | 2e argument | Valeur de retour |
| --- | --- | --- | --- |
| `longueur(chaine)` | `rdi` : `const char *chaine` | — | `rax` : octets avant `\0` (`size_t`) |
| `ecrire_chaine(fd, chaine)` | `edi` : `int fd` (32 bits étendus en `rbx`) | `rsi` : `const char *chaine` | `rax` : retour de `sys_write` ou `-errno` (`long`) |
| `entier_vers_decimal(valeur, tampon)` | `rdi` : `unsigned long valeur` | `rsi` : `char *tampon` (>= 21 octets) | `rax` : chiffres écrits hors `\0` (`size_t`) |
| `en_majuscules(tampon, n)` | `rdi` : `char *tampon` | `rsi` : `size_t n` | aucun (`void`) |
| `compter_lignes(tampon, n)` | `rdi` : `const char *tampon` | `rsi` : `size_t n` | `rax` : nombre d'octets `'\n'` (`size_t`) |

Les fonctions feuilles n'altèrent aucun des registres préservés (`rbx`, `rbp`, `r12` à `r15`). `ecrire_chaine` (qui appelle `longueur`) et `afficher_erreur` sauvegardent `rbx` et `r12` par `push`, ajustent `rsp` de 8 octets (`sub rsp, 8`) pour garantir un `rsp` multiple de 16 à chaque `call`, puis restaurent le tout dans l'ordre inverse avant `ret`.

---

## 3. Désassemblage annoté (`en_majuscules` et `compter_lignes`)

Les trois fichiers objets sont générés et désassemblés par :

```bash
make desassemblage
```

Ce qui exécute :

```bash
objdump -d -M intel lib.o > docs/desassemblage-lib.txt
objdump -d -M intel reference-O0.o > docs/desassemblage-O0.txt
objdump -d -M intel reference-O2.o > docs/desassemblage-O2.txt
```

### 3.1 `en_majuscules` — Version manuelle NASM (`lib.o`)

```asm
00000000000000ca <en_majuscules>:
  ca: 48 31 c9             xor    rcx,rcx               ; i = 0 (indice courant dans rcx)
  cd: 48 39 f1             cmp    rcx,rsi               ; compare i et n (rsi)
  d0: 73 15                jae    e7 <en_majuscules.fin>; si i >= n (non signe), termine
  d2: 8a 04 0f             mov    al,BYTE PTR [rdi+rcx*1]; al = tampon[i] (rdi = tampon)
  d5: 3c 61                cmp    al,0x61               ; compare tampon[i] avec 'a' (97)
  d7: 72 09                jb     e2 <en_majuscules.suivant> ; si < 'a', ne modifie pas
  d9: 3c 7a                cmp    al,0x7a               ; compare tampon[i] avec 'z' (122)
  db: 77 05                ja     e2 <en_majuscules.suivant> ; si > 'z', ne modifie pas
  dd: 2c 20                sub    al,0x20               ; convertit en majuscule (-32)
  df: 88 04 0f             mov    BYTE PTR [rdi+rcx*1],al ; tampon[i] = al
  e2: 48 ff c1             inc    rcx                   ; i++
  e5: eb e6                jmp    cd <en_majuscules.boucle> ; tour de boucle suivant
  e7: c3                   ret                          ; retour a l'appelant
```

### 3.2 `en_majuscules_c` — Version GCC `-O0` (`reference-O0.o`)

```asm
0000000000000000 <en_majuscules_c>:
   0: 55                   push   rbp                   ; sauvegarde l'ancien rbp
   1: 48 89 e5             mov    rbp,rsp               ; etablit le cadre de pile
   4: 48 89 7d e8          mov    QWORD PTR [rbp-0x18],rdi ; stocke tampon sur la pile
   8: 48 89 75 e0          mov    QWORD PTR [rbp-0x20],rsi ; stocke n sur la pile
   c: 48 c7 45 f8 00 00 00 00 mov QWORD PTR [rbp-0x8],0x0 ; size_t i = 0
  14: eb 49                jmp    5f <en_majuscules_c+0x5f> ; saute au test i < n
  16: 48 8b 55 e8          mov    rdx,QWORD PTR [rbp-0x18] ; recharge tampon et i depuis la pile
  1a: 48 8b 45 f8          mov    rax,QWORD PTR [rbp-0x8]  ; puis calcule rax = &tampon[i]
  1e: 48 01 d0             add    rax,rdx
  21: 0f b6 00             movzx  eax,BYTE PTR [rax]    ; lit tampon[i] (extension zero -> eax)
  24: 3c 60                cmp    al,0x60               ; compare avec 'a' - 1 (96)
  26: 7e 32                jle    5a <en_majuscules_c+0x5a> ; si tampon[i] <= 96, saute
  28: 48 8b 55 e8          mov    rdx,QWORD PTR [rbp-0x18] ; recharge tampon et i depuis la pile
  2c: 48 8b 45 f8          mov    rax,QWORD PTR [rbp-0x8]  ; pour le second test
  30: 48 01 d0             add    rax,rdx
  33: 0f b6 00             movzx  eax,BYTE PTR [rax]    ; relit tampon[i]
  36: 3c 7a                cmp    al,0x7a               ; compare avec 'z' (122)
  38: 7f 20                jg     5a <en_majuscules_c+0x5a> ; si tampon[i] > 'z', saute
  3a: 48 8b 55 e8          mov    rdx,QWORD PTR [rbp-0x18] ; recharge tampon et i depuis la pile
  3e: 48 8b 45 f8          mov    rax,QWORD PTR [rbp-0x8]  ; pour calculer tampon[i] - 32
  42: 48 01 d0             add    rax,rdx
  45: 0f b6 00             movzx  eax,BYTE PTR [rax]    ; relit tampon[i]
  48: 8d 48 e0             lea    ecx,[rax-0x20]        ; ecx = tampon[i] - 32
  4b: 48 8b 55 e8          mov    rdx,QWORD PTR [rbp-0x18] ; recharge tampon et i une 4e fois
  4f: 48 8b 45 f8          mov    rax,QWORD PTR [rbp-0x8]  ; pour obtenir l'adresse cible
  53: 48 01 d0             add    rax,rdx
  56: 89 ca                mov    edx,ecx               ; dl = nouveau caractere majuscule
  58: 88 10                mov    BYTE PTR [rax],dl     ; tampon[i] = (char)(tampon[i] - 32)
  5a: 48 83 45 f8 01       add    QWORD PTR [rbp-0x8],0x1 ; i++ directement en pile
  5f: 48 8b 45 f8          mov    rax,QWORD PTR [rbp-0x8] ; recharge i
  63: 48 3b 45 e0          cmp    rax,QWORD PTR [rbp-0x20] ; compare i avec n en pile
  67: 72 ad                jb     16 <en_majuscules_c+0x16> ; si i < n (non signe), boucle
  69: 90                   nop                          ; remplissage d'alignement
  6a: 90                   nop
  6b: 5d                   pop    rbp                   ; restaure rbp
  6c: c3                   ret                          ; retour
```

### 3.3 `en_majuscules_c` — Version GCC `-O2` (`reference-O2.o`)

```asm
0000000000000000 <en_majuscules_c>:
   0: 48 85 f6             test   rsi,rsi               ; teste si n == 0
   3: 74 24                je     29 <en_majuscules_c+0x29> ; si n == 0, retourne tout de suite
   5: 48 01 fe             add    rsi,rdi               ; rsi = tampon + n (pointeur de fin)
   8: 0f 1f 84 00 00 00 00 00 nop DWORD PTR [rax+rax*1+0x0] ; aligne la boucle sur 16 octets
  10: 0f b6 07             movzx  eax,BYTE PTR [rdi]    ; lit *p (rdi sert de curseur p)
  13: 8d 50 9f             lea    edx,[rax-0x61]        ; edx = *p - 'a' (0x9f = -97 sur 8 bits)
  16: 80 fa 19             cmp    dl,0x19               ; compare non signe avec 25 ('z' - 'a')
  19: 77 05                ja     20 <en_majuscules_c+0x20> ; si > 25, hors ['a'..'z']
  1b: 83 e8 20             sub    eax,0x20              ; sinon eax -= 32
  1e: 88 07                mov    BYTE PTR [rdi],al     ; *p = al
  20: 48 83 c7 01          add    rdi,0x1               ; p++
  24: 48 39 f7             cmp    rdi,rsi               ; compare p et tampon + n
  27: 75 e7                jne    10 <en_majuscules_c+0x10> ; tant que p != fin, boucle
  29: c3                   ret                          ; retour
```

### 3.4 `compter_lignes` — Version manuelle NASM (`lib.o`)

```asm
00000000000000e8 <compter_lignes>:
  e8: 48 31 c0             xor    rax,rax               ; total = 0 (rax)
  eb: 48 31 c9             xor    rcx,rcx               ; i = 0 (rcx)
  ee: 48 39 f1             cmp    rcx,rsi               ; compare i et n (rsi)
  f1: 73 0e                jae    101 <compter_lignes.fin> ; si i >= n, termine
  f3: 80 3c 0f 0a          cmp    BYTE PTR [rdi+rcx*1],0xa ; compare tampon[i] avec '\n' (10)
  f7: 75 03                jne    fc <compter_lignes.suivant> ; si != '\n', saute
  f9: 48 ff c0             inc    rax                   ; total++
  fc: 48 ff c1             inc    rcx                   ; i++
  ff: eb ed                jmp    ee <compter_lignes.boucle> ; tour suivant
 101: c3                   ret                          ; retourne total dans rax
```

### 3.5 `compter_lignes_c` — Version GCC `-O0` (`reference-O0.o`)

```asm
000000000000006d <compter_lignes_c>:
  6d: 55                   push   rbp                   ; sauvegarde l'ancien rbp
  6e: 48 89 e5             mov    rbp,rsp               ; etablit le cadre de pile
  71: 48 89 7d e8          mov    QWORD PTR [rbp-0x18],rdi ; stocke tampon sur la pile
  75: 48 89 75 e0          mov    QWORD PTR [rbp-0x20],rsi ; stocke n sur la pile
  79: 48 c7 45 f8 00 00 00 00 mov QWORD PTR [rbp-0x8],0x0 ; size_t total = 0
  81: 48 c7 45 f0 00 00 00 00 mov QWORD PTR [rbp-0x10],0x0 ; size_t i = 0
  89: eb 1c                jmp    a7 <compter_lignes_c+0x3a> ; saute au test i < n
  8b: 48 8b 55 e8          mov    rdx,QWORD PTR [rbp-0x18] ; recharge tampon et i depuis la pile
  8f: 48 8b 45 f0          mov    rax,QWORD PTR [rbp-0x10] ; pour obtenir &tampon[i]
  93: 48 01 d0             add    rax,rdx
  96: 0f b6 00             movzx  eax,BYTE PTR [rax]    ; lit tampon[i]
  99: 3c 0a                cmp    al,0xa                ; compare avec '\n' (10)
  9b: 75 05                jne    a2 <compter_lignes_c+0x35> ; si != '\n', saute
  9d: 48 83 45 f8 01       add    QWORD PTR [rbp-0x8],0x1 ; total++ en pile
  a2: 48 83 45 f0 01       add    QWORD PTR [rbp-0x10],0x1 ; i++ en pile
  a7: 48 8b 45 f0          mov    rax,QWORD PTR [rbp-0x10] ; recharge i
  ab: 48 3b 45 e0          cmp    rax,QWORD PTR [rbp-0x20] ; compare i avec n en pile
  af: 72 da                jb     8b <compter_lignes_c+0x1e> ; si i < n, boucle
  b1: 48 8b 45 f8          mov    rax,QWORD PTR [rbp-0x8] ; charge total dans rax
  b5: 5d                   pop    rbp                   ; restaure rbp
  b6: c3                   ret                          ; retour
```

### 3.6 `compter_lignes_c` — Version GCC `-O2` (`reference-O2.o`)

```asm
0000000000000030 <compter_lignes_c>:
  30: 48 85 f6             test   rsi,rsi               ; teste si n == 0
  33: 74 23                je     58 <compter_lignes_c+0x28> ; si n == 0, saute au retour 0
  35: 48 01 fe             add    rsi,rdi               ; rsi = tampon + n (pointeur de fin)
  38: 31 c0                xor    eax,eax               ; total = 0
  3a: 66 0f 1f 44 00 00    nop    WORD PTR [rax+rax*1+0x0] ; aligne la boucle
  40: 31 d2                xor    edx,edx               ; met edx a 0 (bits 8..63 propres)
  42: 80 3f 0a             cmp    BYTE PTR [rdi],0xa    ; compare *p avec '\n'
  45: 0f 94 c2             sete   dl                    ; dl = 1 si egal, 0 sinon (sans saut)
  48: 48 83 c7 01          add    rdi,0x1               ; p++
  4c: 48 01 d0             add    rax,rdx               ; total += dl
  4f: 48 39 f7             cmp    rdi,rsi               ; compare p et tampon + n
  52: 75 ec                jne    40 <compter_lignes_c+0x10> ; tant que p != fin, boucle
  54: c3                   ret                          ; retour total dans rax
  55: 0f 1f 00             nop    DWORD PTR [rax]
  58: 31 c0                xor    eax,eax               ; retourne 0 quand n == 0
  5a: c3                   ret
```

### 3.7 Analyse des différences

**Trois différences entre `-O0` et `-O2` :**
1. **Cadre de pile et accès mémoire vs registres** : en `-O0`, chaque fonction ouvre un cadre (`push rbp; mov rbp, rsp`) et relit/réécrit `tampon`, `n`, `i` et `total` dans `[rbp-0x18]`, `[rbp-0x20]`, `[rbp-0x8]` et `[rbp-0x10]` à chaque test et incrément (jusqu'à quatre lectures de `tampon` et `i` dans un même tour de `en_majuscules_c`). En `-O2`, toutes les variables restent en registres (`rdi`, `rsi`, `rax`, `rdx`) et `rbp` n'est même pas touché.
2. **Test d'appartenance à `'a'..'z'`** : en `-O0`, GCC émet deux comparaisons distinctes sur un caractère rechargé deux fois (`cmp al, 0x60; jle` puis `cmp al, 0x7a; jg`). En `-O2`, il fusionne les deux bornes par arithmétique non signée : `lea edx, [rax-0x61]` puis `cmp dl, 0x19; ja` (car `'z' - 'a' = 25 = 0x19`, et les valeurs `< 'a'` deviennent `>= 159` en non signé).
3. **Comptage des `'\n'` sans branchement et avancée du pointeur** : en `-O0`, `compter_lignes_c` recalcule `tampon + i` et exécute un saut conditionnel `jne` à chaque octet. En `-O2`, GCC remplace l'indice `i` par l'incrément direct du pointeur (`add rdi, 1` comparé à `rsi = tampon + n`), et élimine le branchement conditionnel interne grâce à `cmp BYTE PTR [rdi], 0xa` suivi de `sete dl` et `add rax, rdx`.

**Deux différences entre la version manuelle NASM et GCC `-O2` :**
1. **Test d'intervalle dans `en_majuscules`** : le code NASM teste explicitement les deux bornes (`cmp al, 0x61; jb` puis `cmp al, 0x7a; ja`), soit deux branchements conditionnels par caractère, là où `-O2` n'utilise qu'un seul saut `ja` après `lea edx, [rax-0x61]; cmp dl, 0x19`.
2. **Branchement conditionnel vs instruction `sete` dans `compter_lignes`** : la version NASM saute avec `jne` lorsque l'octet diffère de `0xa` et conserve deux opérations de boucle (`inc rcx` + `jmp` vers `cmp rcx, rsi`), tandis que `-O2` remplace le `if` par `sete dl; add rax, rdx` (flux linéaire sans erreur de prédiction de branchement sur `'\n'`) et avance directement `rdi` vers la borne de fin précalculée `rsi`.

*(Remarque : contrairement à `longueur_c` en `-O2` où GCC reconnaît le motif et appelle `strlen` de la `libc`, `en_majuscules_c` et `compter_lignes_c` restent ici des boucles compilées sans appel externe, ce qui rend la comparaison directe pertinente.)*

---

## 4. Chronométrage (`chrono.c`)

### Protocole

`chrono.c` alloue un tampon de **16 Mio** (`16 777 216` octets) rempli de façon déterministe avec le motif `"AbCdEfGhIjKlMnOpQrStUvWxYz 0123456789\n"` (`441 505` sauts de ligne). Pour chaque fonction et chaque version, 7 essais sont chronométrés via `clock_gettime(CLOCK_MONOTONIC, ...)` et la **médiane** en millisecondes est affichée. Avant chaque essai de `en_majuscules` et `en_majuscules_c`, le tampon est rerempli hors de la zone chronométrée afin que le texte contienne toujours des minuscules.

Commandes lancées :

```bash
make mesures
```

### Résultats (médianes sur 7 essais)

| Fonction | Version NASM (`libtexte.a`) | Version C `-O0` (`chrono-O0`) | Version C `-O2` (`chrono-O2`) |
| --- | --- | --- | --- |
| `en_majuscules` (16 Mio) | 13,417 ms (`chrono-O0`) / 14,697 ms (`chrono-O2`) | 19,771 ms | 10,607 ms |
| `compter_lignes` (16 Mio) | 11,543 ms (`chrono-O0`) / 9,446 ms (`chrono-O2`) | 12,566 ms | 4,150 ms |

### Explication des écarts

En `-O0`, `en_majuscules_c` (19,771 ms) et `compter_lignes_c` (12,566 ms) sont les plus lents car GCC recharge `tampon`, `i`, `n` et `total` depuis la pile (`[rbp-0x18]`, `[rbp-0x8]`, etc.) à chaque itération. La version NASM écrite à la main évite la pile et travaille uniquement en registres (`rdi`, `rcx`, `rax`), ce qui réduit sensiblement le temps par rapport à `-O0` (13,4–14,7 ms et 9,4–11,5 ms). En `-O2`, GCC rattrape puis dépasse le code NASM : sur `en_majuscules_c` (10,607 ms), il fusionne les deux bornes en un seul saut (`lea edx, [rax-0x61]; cmp dl, 0x19; ja`) et supprime le `jmp` supplémentaire en fin de boucle. L'écart est encore plus net sur `compter_lignes_c` (4,150 ms contre ~9,4–11,5 ms en NASM, soit plus de 2 fois plus rapide) : `cmp BYTE PTR [rdi], 0xa` suivi de `sete dl` et `add rax, rdx` supprime tout branchement conditionnel sur le caractère lu, évitant les pénalités de prédiction et améliorant le débit du pipeline.

### Limites des mesures

Ces chiffres ne permettent pas de généraliser un classement absolu : ils proviennent d'une seule machine (conteneur Linux), restent sensibles au bruit d'exécution (ordonnanceur, variation de fréquence CPU, état initial des caches entre deux lancements, visible sur la variation de `en_majuscules` NASM entre `chrono-O0` et `chrono-O2`), et sur un poste ARM64 exécuté via `qemu-x86_64`, les temps mesureraient la traduction dynamique de QEMU plutôt qu'un processeur x86-64 réel.

---

## 5. Localité mémoire (`matrice.c`)

`matrice.c` parcourt une matrice statique de `4 096 × 4 096` entiers `int` (`64 Mio`), compilée nativement par `gcc -Wall -Wextra -O2 matrice.c -o matrice`, puis exécutée trois fois :

```bash
./matrice
./matrice
./matrice
```

### Mesures sur 3 exécutions

| Essai | Parcours par lignes | Parcours par colonnes | Rapport colonnes / lignes | Somme vérifiée |
| --- | --- | --- | --- | --- |
| Essai 1 | 4,773 ms | 338,846 ms | 70,99 × | `2139095040` |
| Essai 2 | 4,700 ms | 304,841 ms | 64,86 × | `2139095040` |
| Essai 3 | 6,295 ms | 321,194 ms | 51,02 × | `2139095040` |

### Informations matérielles obtenues

```text
$ getconf LEVEL1_DCACHE_LINESIZE
64

$ lscpu | grep -E "Model name|Architecture|CPU\(s\)|cache|Cache"
Architecture:                         x86_64
CPU(s):                               12
On-line CPU(s) list:                  0-11
Model name:                           13th Gen Intel(R) Core(TM) i7-1355U
L1d cache:                            288 KiB (6 instances)
L2 cache:                             7.5 MiB (6 instances)
L3 cache:                             12 MiB (1 instance)
```

### Explication par la hiérarchie mémoire

Une ligne de cache mesure **64 octets**, soit `16` entiers `int` de 4 octets contigus en mémoire (disposée en C par lignes, *row-major*). Lors du **parcours par lignes**, l'accès à `matrice[i][0]` charge une ligne de 64 octets qui sert ensuite aux 15 éléments suivants (`[i][1]` à `[i][15]`), offrant une excellente **localité spatiale** complétée par le préchargement matériel séquentiel : 15 accès sur 16 touchent le cache L1d. À l'inverse, lors du **parcours par colonnes**, deux éléments consécutifs `matrice[i][j]` et `matrice[i+1][j]` sont séparés de `4 096 × 4 = 16 384` octets (`16 Kio`). Chaque lecture provoque un défaut de cache pour n'utiliser que 4 octets sur les 64 chargés, et comme la matrice (`64 Mio`) dépasse largement le cache L3 (`12 Mio`), les lignes chargées lors d'une colonne sont évincées avant le passage à la colonne suivante. De plus, un saut de `16 Kio` change de page mémoire (`4 Kio` par page, soit 4 pages sautées à chaque itération), multipliant les défauts du **TLB** (*Translation Lookaside Buffer*) et expliquant le facteur `~51× à 71×`.

---

## 6. Option AArch64 (`arm/`)

La fonction `compter_lignes` a été réécrite pour ARM 64 bits dans `arm/compter_lignes.s` selon l'ABI **AAPCS64** et testée via `arm/test_arm.c`.

Commandes exécutées (compilation croisée et émulation depuis x86-64) :

```bash
make arm
# soit :
aarch64-linux-gnu-gcc -Wall -Wextra arm/test_arm.c arm/compter_lignes.s -o arm/test_arm
qemu-aarch64 -L /usr/aarch64-linux-gnu ./arm/test_arm
```

Sortie obtenue :

```text
test 1 (vide)    : 0 (attendu 0)
test 2 (sans LF) : 0 (attendu 0)
test 3 (4 LF)    : 4 (attendu 4)
Option AArch64 OK.
```

Trois différences principales avec la version x86-64 :
1. **Registres de la convention d'appel** : AAPCS64 passe les deux arguments dans `x0` (`tampon`) et `x1` (`n`) et retourne le résultat dans `x0` (avec `w4` sur 32 bits pour l'octet lu), tandis que System V AMD64 utilise `rdi`, `rsi` et `rax` (`al`).
2. **Architecture Load/Store (RISC vs CISC)** : en AArch64, la lecture mémoire doit passer par une instruction dédiée (`ldrb w4, [x2, x3]`) avant de comparer (`cmp w4, #10`), alors qu'en x86-64 une seule instruction compare directement la mémoire et une constante (`cmp BYTE PTR [rdi+rcx*1], 0xa`).
3. **Jeu d'instructions et syntaxe** : AArch64 utilise des instructions de taille fixe à 3 opérandes (`add x0, x0, #1`, `add x3, x3, #1`) et des branchements conditionnels suffixés (`b.hs`, `b.ne`), contre des instructions à longueur variable à 1 ou 2 opérandes (`inc rax`, `jae`, `jne`) en syntaxe Intel NASM.

---

## 7. Pertinence d'un GPU pour `en_majuscules` et `compter_lignes`

Bien que `en_majuscules` (transformation indépendante de chaque octet, type `map`) et `compter_lignes` (somme parallèle, type `reduce`) possèdent un fort **parallélisme de données**, un GPU n'accélérerait pas ces traitements sur un fichier de quelques dizaines de mégaoctets. L'intensité arithmétique par octet est minuscule (une ou deux comparaisons), si bien que le **coût du transfert** du tampon entre la RAM du processeur et la mémoire du GPU via le bus PCIe (aller, puis retour pour `en_majuscules`) dépasse largement les quelques millisecondes nécessaires au CPU pour traiter les données sur place. En pratique, le processeur dispose déjà d'un accès direct à la mémoire centrale et d'unités **SIMD** (SSE2/AVX2) capables de traiter 16 à 32 octets en une seule instruction vectorielle. Un GPU ne devient rentable que lorsque les données résident déjà dans sa mémoire dédiée (chaîne de traitements en VRAM) ou pour des calculs à très forte densité d'opérations par octet transféré, comme les multiplications de matrices, l'entraînement de réseaux de neurones, les simulations physiques ou le rendu graphique.
