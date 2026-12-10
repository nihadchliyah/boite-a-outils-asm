# Boîte à outils texte en assembleur x86-64

## Présentation

Ce projet regroupe trois filtres de traitement de texte écrits en assembleur x86-64 (syntaxe Intel, NASM) sous Linux, sans aucune dépendance à la bibliothèque C (`libc`). Le code commun est factorisé dans une bibliothèque (`lib.asm`) respectant la convention d'appel System V AMD64 :

- `majuscules` : convertit les lettres ASCII minuscules (`'a'` à `'z'`) en majuscules par blocs de 4096 octets.
- `compte` : compte le nombre total d'octets, de lignes et de mots et affiche le résultat sous la forme `octets lignes mots`.
- `inverse` : lit la première ligne (256 caractères maximum) et l'affiche à l'envers suivie d'un saut de ligne.

Chaque filtre accepte un fichier optionnel en argument (`./filtre FICHIER`) ou lit l'entrée standard sans argument, et signale toute erreur système (`open`, `read`, `write` ou arguments en trop) sur la sortie d'erreur (`fd 2`) avec un code de sortie `1`.

## Prérequis

Les outils suivants sont nécessaires pour assembler, lier, tester et déboguer le projet :

- **NASM** (`nasm`) : assembleur x86-64.
- **GNU Binutils** (`ld`, `file`) : éditeur de liens et inspection des binaires ELF.
- **Make** (`make`) : automatisation de la compilation et des tests.
- **Bash** (`bash`, `tr`, `wc`, `rev`) : exécution du script de tests et oracles de comparaison.
- **GDB** (`gdb`) et **strace** (`strace`) : débogage et trace des appels système.
- **QEMU user-mode** (`qemu-user` / `qemu-user-static`) : requis uniquement sur architecture ARM64 pour exécuter les binaires x86-64, avec `binutils-x86-64-linux-gnu` pour l'édition de liens croisée.

Installation sous Ubuntu / Debian (x86-64) :

```bash
sudo apt-get update
sudo apt-get install -y nasm binutils make bash gdb strace file
```

Sur une machine ARM64 (Ubuntu / Debian), ajouter l'outillage croisé x86-64 et QEMU :

```bash
sudo apt-get install -y binutils-x86-64-linux-gnu qemu-user-static
```

## Structure

- `lib.asm` : bibliothèque de sept fonctions System V AMD64 (`longueur`, `ecrire_chaine`, `afficher_erreur`, `entier_vers_decimal`, `en_majuscules`, `compter_lignes`, `ouvrir_entree`).
- `texte.h` : interface C des cinq fonctions exposées par la bibliothèque statique `libtexte.a`.
- `majuscules.asm`, `compte.asm`, `inverse.asm` : trois filtres texte en assembleur x86-64 utilisant `lib.asm`.
- `test_lib.asm` : programme de tests unitaires de `lib.asm` (vérification des résultats et des six registres préservés `rbx`, `rbp`, `r12`-`r15`).
- `main.c` : démonstration C liée à `libtexte.a` (`demo`).
- `tests_c.c` : suite de 15 tests unitaires en C comparant `libtexte.a` à la `libc` (`strlen`, `toupper`, `snprintf`).
- `reference.c` : implémentations C équivalentes (`en_majuscules_c`, `compter_lignes_c`) pour le désassemblage et le chronométrage.
- `chrono.c` : programme de mesure par médiane sur 7 essais (`chrono-O0` et `chrono-O2`).
- `matrice.c` : mesure de localité mémoire sur matrice `4096 × 4096 int` (lignes vs colonnes).
- `arm/` : implémentation AArch64 (`compter_lignes.s` et `test_arm.c`) selon l'ABI AAPCS64.
- `Makefile` : cibles `all`, `test`, `desassemblage`, `mesures`, `arm` et `clean` avec détection d'architecture (`uname -m`).
- `tests.sh` : suite de 22 tests shell comparant chaque filtre aux oracles Unix (`tr`, `wc`, `rev`) et vérifiant les cas d'erreur.
- `docs/rapport.md` : rapport technique complet (listings annotés, chronométrages, localité mémoire, option AArch64 et analyse GPU).
- `README.md` : présentation générale, usage et traces `strace` / `gdb`.
- `.gitignore` : exclusion des fichiers objets (`.o`), archives (`.a`), exécutables et fichiers temporaires.

## Bibliothèque `lib.asm` (convention System V AMD64)

Toutes les fonctions respectent la convention System V AMD64 : arguments dans `rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9`, retour dans `rax`, préservation des registres `rbx`, `rbp`, `r12` à `r15`, et alignement de `rsp` sur 16 octets avant chaque `call`.

| Fonction | Prototype C | Registres d'entrée | Retour dans `rax` |
| --- | --- | --- | --- |
| `longueur` | `size_t longueur(const char *chaine)` | `rdi` : adresse d'une chaîne terminée par `\0` | Nombre d'octets avant `\0` |
| `ecrire_chaine` | `long ecrire_chaine(int fd, const char *chaine)` | `edi` : descripteur ; `rsi` : adresse de la chaîne | Retour de `write` (octets écrits ou `-errno`) |
| `entier_vers_decimal` | `size_t entier_vers_decimal(unsigned long valeur, char *tampon)` | `rdi` : entier non signé ; `rsi` : tampon (>= 21 octets) | Nombre de chiffres écrits (suivis de `\0`) |
| `en_majuscules` | `void en_majuscules(char *tampon, size_t n)` | `rdi` : adresse du tampon ; `rsi` : nombre d'octets | Aucun (conversion sur place) |
| `compter_lignes` | `size_t compter_lignes(const char *tampon, size_t n)` | `rdi` : adresse du tampon ; `rsi` : nombre d'octets | Nombre d'octets `LF` (`10`) |
| `ouvrir_entree` | `long ouvrir_entree(long argc, char **argv)` | `rdi` : `argc` ; `rsi` : adresse de `argv[0]` | `0` si aucun argument, sinon retour de `open(argv[1], O_RDONLY)` |
| `afficher_erreur` | `void afficher_erreur(const char *programme, const char *message)` | `rdi` : nom du filtre ; `rsi` : message | Aucun (écrit `<programme> : <message>` sur `fd 2`) |

## Compilation

Lancer la compilation complète avec :

```bash
make
```

`Makefile` assemble `lib.asm` une seule fois en `lib.o` avec `nasm -f elf64 -g -F dwarf`, crée `libtexte.a` via `ar rcs`, puis lie les exécutables assembleur (`majuscules`, `compte`, `inverse`, `test_lib`) et les programmes C (`demo`, `tests_c`) en exécutables PIE sans `-no-pie`.

## Tests, désassemblage et mesures

```bash
make test           # lance test_lib, tests.sh (22 cas) et tests_c (15 cas)
make desassemblage  # ecrit objdump -d -M intel dans docs/
make mesures        # lance chrono-O0, chrono-O2 et matrice
make arm            # compile et execute l'option AArch64 (AAPCS64)
```

Les analyses détaillées sont regroupées dans [docs/rapport.md](docs/rapport.md).

## Utilisation

### Lecture sur l'entrée standard

```bash
echo "Le Lab 42" | ./majuscules       # -> LE LAB 42
printf 'un deux trois\n' | ./compte    # -> 14 1 3
echo "bonjour" | ./inverse             # -> ruojnob
```

### Lecture depuis un fichier

```bash
./majuscules rapport.txt
./compte rapport.txt
./inverse rapport.txt
```

### Gestion des erreurs

Si l'ouverture, la lecture ou l'écriture échoue, ou si plus d'un fichier est passé en argument, le filtre affiche un message commençant par son nom sur `stderr` (descripteur `2`), n'écrit rien sur `stdout` et termine avec le code `1` :

```bash
./compte absent.txt                    # stderr: compte : impossible d'ouvrir le fichier ; code 1
./majuscules /tmp                      # stderr: majuscules : erreur de lecture ; code 1
echo "test" | ./inverse > /dev/full    # stderr: inverse : erreur d'ecriture ; code 1
```

## Nettoyage

Supprimer les fichiers objets et les exécutables générés avec :

```bash
make clean
```

## Trace des appels système avec `strace`

Les deux traces suivantes ont été capturées sur le filtre `compte` sous Linux x86-64 (sur un poste ARM64, les traces équivalentes s'obtiennent avec `qemu-x86_64 -strace ./compte ...`).

### 1. Lecture réussie d'un fichier (`exemple.txt` contenant `un deux trois\n`)

```text
execve("./compte", ["./compte", "exemple.txt"], 0x7ffc8b69ad48 /* 8 vars */) = 0
open("exemple.txt", O_RDONLY)           = 3
read(3, "un deux trois\n", 4096)        = 14
read(3, "", 4096)                       = 0
write(1, "14 1 3\n", 7)                 = 7
close(3)                                = 0
exit(0)                                 = ?
+++ exited with 0 +++
```

Explication ligne par ligne :

1. `execve(...) = 0` : le noyau charge le binaire statique `compte` avec les arguments `["./compte", "exemple.txt"]`.
2. `open("exemple.txt", O_RDONLY) = 3` : `ouvrir_entree` ouvre `argv[1]` en lecture seule et reçoit le descripteur `3`.
3. `read(3, "un deux trois\n", 4096) = 14` : premier bloc lu (14 octets).
4. `read(3, "", 4096) = 0` : la lecture suivante retourne `0` (fin de fichier `EOF`).
5. `write(1, "14 1 3\n", 7) = 7` : `ecrire_chaine` écrit les 7 octets du résultat formaté sur la sortie standard (`fd 1`).
6. `close(3) = 0` : le descripteur `3` du fichier d'entrée est proprement fermé.
7. `exit(0)` / `+++ exited with 0 +++` : le programme termine avec le code de sortie `0`.

### 2. Fichier inexistant (`absent.txt`)

```text
execve("./compte", ["./compte", "absent.txt"], 0x7ffc7842a9e8 /* 8 vars */) = 0
open("absent.txt", O_RDONLY)            = -1 ENOENT (No such file or directory)
write(2, "compte : impossible d'ouvrir le "..., 40compte : impossible d'ouvrir le fichier
) = 40
exit(1)                                 = ?
+++ exited with 1 +++
```

Explication ligne par ligne :

1. `execve(...) = 0` : lancement de `compte` avec l'argument `absent.txt`.
2. `open("absent.txt", O_RDONLY) = -1 ENOENT` : `ouvrir_entree` échoue car le fichier n'existe pas (`sys_open` retourne `-2` dans `rax`).
3. `write(2, "compte : impossible d'ouvrir le "..., 40) = 40` : le saut signé `jl` déclenche l'écriture du message d'erreur sur `stderr` (`fd 2`) sans rien écrire sur `stdout`.
4. `exit(1)` / `+++ exited with 1 +++` : le filtre termine immédiatement avec le code d'erreur `1`.

## Débogage avec GDB

La session suivante a été exécutée sur la version actuelle de `majuscules` (liée avec `lib.asm`) et un fichier d'entrée `entree.txt` contenant `Le Lab 42` :

```text
$ echo "Le Lab 42" > entree.txt
$ gdb -q -ex "set pagination off" ./majuscules
Reading symbols from ./majuscules...
(gdb) break _start
Breakpoint 1 at 0x401000: file majuscules.asm, line 22.
(gdb) run < entree.txt
Starting program: /tmp/boite/majuscules < entree.txt
warning: Error disabling address space randomization: Operation not permitted

Breakpoint 1, _start () at majuscules.asm:22
22	    xor r14, r14                ; r14 = descripteur d'entree (0 = stdin)
(gdb) break _start.boucle_lecture
Breakpoint 2 at 0x40103c: file majuscules.asm, line 39.
(gdb) continue
Continuing.

Breakpoint 2, _start.boucle_lecture () at majuscules.asm:39
39	    mov rax, 0                  ; Numero du syscall sys_read
(gdb) stepi
40	    mov rdi, r14                ; Descripteur d'entree
(gdb) stepi
41	    mov rsi, tampon             ; Adresse du tampon
(gdb) stepi
42	    mov rdx, 4096               ; Taille maximale du bloc
(gdb) stepi
43	    syscall
(gdb) stepi
45	    mov rbx, msg_err_read
(gdb) info registers
rax            0xa                 10
rbx            0x40302d            4206637
rcx            0x401055            4198485
rdx            0x1000              4096
rsi            0x403074            4206708
rdi            0x0                 0
rbp            0x0                 0x0
rsp            0x7fff20215a50      0x7fff20215a50
r8             0x0                 0
r9             0x0                 0
r10            0x0                 0
r11            0x346               838
r12            0x0                 0
r13            0x0                 0
r14            0x0                 0
r15            0x0                 0
rip            0x401055            0x401055 <_start.boucle_lecture+25>
eflags         0x246               [ PF ZF IF ]
cs             0x33                51
ss             0x2b                43
ds             0x0                 0
es             0x0                 0
fs             0x0                 0
gs             0x0                 0
(gdb) x/s &tampon
0x403074 <tampon>:	"Le Lab 42\n"
(gdb) break _start.boucle_ecriture
Breakpoint 3 at 0x40107f: file majuscules.asm, line 61.
(gdb) continue
Continuing.

Breakpoint 3, _start.boucle_ecriture () at majuscules.asm:61
61	    cmp r13, r12
(gdb) x/s &tampon
0x403074 <tampon>:	"LE LAB 42\n"
(gdb) disable
(gdb) continue
Continuing.
LE LAB 42
[Inferior 1 (process 492) exited normally]
(gdb) quit
```

Explication des étapes clés :

1. **Lancement de GDB** : `gdb -q -ex "set pagination off" ./majuscules` charge le binaire et ses symboles de débogage DWARF sans pagination.
2. **Point d'arrêt sur `_start`** : `break _start` suspend l'exécution dès l'entrée du programme avant l'appel à `ouvrir_entree`.
3. **Exécution avec fichier d'entrée** : `run < entree.txt` redirige `entree.txt` sur `stdin`, puis un second point d'arrêt sur `_start.boucle_lecture` amène directement à `sys_read`.
4. **Exécution pas à pas (`stepi`)** : cinq `stepi` préparent les arguments de `sys_read` (`r14` vaut `0` pour `stdin`) puis exécutent le `syscall`.
5. **Inspection des registres (`info registers`)** : `rax` vaut `10` (octets lus), `rsi` pointe vers `tampon` (`0x403074`), et `rcx`/`r11` reflètent la modification effectuée par `syscall`.
6. **Tampon avant traitement** : `x/s &tampon` affiche `"Le Lab 42\n"`, c'est-à-dire les données brutes avant l'appel à `en_majuscules`.
7. **Tampon après traitement** : après un arrêt sur `_start.boucle_ecriture`, `x/s &tampon` confirme la conversion en `"LE LAB 42\n"` réalisée par `en_majuscules`.
8. **Fin de session** : `disable` désactive les points d'arrêt pour laisser la boucle lire EOF et terminer avec le code `0`.
