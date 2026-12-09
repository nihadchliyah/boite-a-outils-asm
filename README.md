# Boîte à outils texte en assembleur x86-64

## Présentation

Ce projet regroupe trois filtres de traitement de texte écrits en assembleur x86-64 (syntaxe Intel, NASM) sous Linux, sans aucune dépendance à la bibliothèque C (`libc`). Chaque programme interagit directement avec le noyau via l'instruction `syscall` (`sys_read`, `sys_write`, `sys_exit`) depuis le point d'entrée `_start` :

- `majuscules` : convertit les lettres ASCII minuscules (`'a'` à `'z'`) en majuscules par blocs de 4096 octets.
- `compte` : compte le nombre total d'octets, de lignes et de mots sur l'entrée standard et affiche le résultat sous la forme `octets lignes mots`.
- `inverse` : lit la première ligne de l'entrée standard (256 caractères maximum) et l'affiche à l'envers suivie d'un saut de ligne.

## Prérequis

Les outils suivants sont nécessaires pour assembler, lier, tester et déboguer le projet :

- **NASM** (`nasm`) : assembleur x86-64.
- **GNU Binutils** (`ld`, `file`) : éditeur de liens et inspection des binaires ELF.
- **Make** (`make`) : automatisation de la compilation et des tests.
- **Bash** (`bash`, `tr`, `wc`, `rev`) : exécution du script de tests et oracles de comparaison.
- **GDB** (`gdb`) : débogueur GNU.
- **QEMU user-mode** (`qemu-user` / `qemu-user-static`) : requis uniquement sur architecture ARM64 pour exécuter les binaires x86-64, avec `binutils-x86-64-linux-gnu` pour l'édition de liens croisée.

Installation sous Ubuntu / Debian (x86-64) :

```bash
sudo apt-get update
sudo apt-get install -y nasm binutils make bash gdb file
```

Sur une machine ARM64 (Ubuntu / Debian), ajouter l'outillage croisé x86-64 et QEMU :

```bash
sudo apt-get install -y binutils-x86-64-linux-gnu qemu-user-static
```

## Structure

- `majuscules.asm` : source assembleur du filtre de mise en majuscules.
- `compte.asm` : source assembleur du compteur d'octets, lignes et mots.
- `inverse.asm` : source assembleur du filtre d'inversion de la première ligne.
- `Makefile` : règles de compilation (`all`), de test (`test`) et de nettoyage (`clean`), avec détection d'architecture via `uname -m` (`LD` et `RUN`).
- `tests.sh` : suite de tests automatisés comparant chaque programme aux utilitaires Unix (`tr`, `wc`, `rev`).
- `README.md` : documentation du projet et exemple de session de débogage GDB.
- `.gitignore` : exclusion des fichiers objets (`.o`), des exécutables et des fichiers temporaires.

## Compilation

Lancer la compilation complète avec :

```bash
make
```

`Makefile` assemble chaque fichier `.asm` avec `nasm -f elf64 -g -F dwarf` puis produit les trois exécutables ELF 64-bit x86-64 statiquement liés (`majuscules`, `compte` et `inverse`) à l'aide de `ld`. Il est possible de vérifier le format des binaires générés avec :

```bash
file majuscules compte inverse
```

## Tests

Exécuter la suite de tests automatisés avec :

```bash
make test
```

Le script `tests.sh` compile d'abord les binaires si nécessaire, puis exécute 11 cas de test couvrant les entrées vides, les textes multi-lignes, les gros volumes (> 4096 octets et 25 000 octets), les mots coupés entre deux blocs et les fins de ligne.

## Utilisation

### Filtre `majuscules`

```bash
echo "Le Lab 42" | ./majuscules
```

Résultat attendu : `LE LAB 42` (seules les lettres minuscules ASCII `'a'`-`'z'` sont converties ; les majuscules, espaces et chiffres restent inchangés).

### Filtre `compte`

```bash
printf 'un deux trois\n' | ./compte
```

Résultat attendu : `14 1 3` (14 octets lus au total, 1 caractère saut de ligne, 3 mots).

### Filtre `inverse`

```bash
echo "bonjour" | ./inverse
```

Résultat attendu : `ruojnob` (les caractères de la première ligne sont inversés et suivis d'un saut de ligne final).

## Nettoyage

Supprimer les fichiers objets et les exécutables générés avec :

```bash
make clean
```

## Débogage avec GDB

La session suivante a été exécutée sur `majuscules` avec un fichier d'entrée `entree.txt` contenant `Le Lab 42` :

```text
$ echo "Le Lab 42" > entree.txt
$ gdb -q -ex "set pagination off" ./majuscules
Reading symbols from ./majuscules...
(gdb) break _start
Breakpoint 1 at 0x401000: file majuscules.asm, line 13.
(gdb) run < entree.txt
Starting program: /tmp/boite/majuscules < entree.txt
warning: Error disabling address space randomization: Operation not permitted

Breakpoint 1, _start () at majuscules.asm:13
13	    mov rax, 0                  ; Numero du syscall sys_read
(gdb) stepi
14	    mov rdi, 0                  ; Descripteur 0 : entree standard (stdin)
(gdb) stepi
15	    mov rsi, tampon             ; Adresse du tampon de lecture
(gdb) stepi
16	    mov rdx, 4096               ; Nombre maximal d'octets a lire
(gdb) stepi
17	    syscall
(gdb) stepi
20	    cmp rax, 0
(gdb) info registers
rax            0xa                 10
rbx            0x0                 0
rcx            0x40101b            4198427
rdx            0x1000              4096
rsi            0x402000            4202496
rdi            0x0                 0
rbp            0x0                 0x0
rsp            0x7fffe2f77da0      0x7fffe2f77da0
r8             0x0                 0
r9             0x0                 0
r10            0x0                 0
r11            0x302               770
r12            0x0                 0
r13            0x0                 0
r14            0x0                 0
r15            0x0                 0
rip            0x40101b            0x40101b <_start+27>
eflags         0x202               [ IF ]
cs             0x33                51
ss             0x2b                43
ds             0x0                 0
es             0x0                 0
fs             0x0                 0
gs             0x0                 0
(gdb) x/s &tampon
0x402000 <tampon>:	"Le Lab 42\n"
(gdb) break _start.ecriture
Breakpoint 2 at 0x401047: file majuscules.asm, line 47.
(gdb) continue
Continuing.

Breakpoint 2, _start.ecriture () at majuscules.asm:47
47	    mov rax, 1                  ; Numero du syscall sys_write
(gdb) x/s &tampon
0x402000 <tampon>:	"LE LAB 42\n"
(gdb) disable 1
(gdb) continue
Continuing.
LE LAB 42
[Inferior 1 (process 3838) exited normally]
(gdb) quit
```

Explication des étapes clés :

1. **Lancement de GDB** : `gdb -q -ex "set pagination off" ./majuscules` charge le binaire et ses symboles de débogage DWARF sans pagination.
2. **Point d'arrêt sur `_start`** : `break _start` suspend l'exécution dès la première instruction du programme.
3. **Exécution avec fichier d'entrée** : `run < entree.txt` redirige le contenu de `entree.txt` vers l'entrée standard du programme.
4. **Exécution pas à pas (`stepi`)** : cinq `stepi` préparent les registres de `sys_read` puis exécutent le `syscall` de lecture.
5. **Inspection des registres (`info registers`)** : `rax` vaut `10` (nombre d'octets lus), `rsi` pointe vers `tampon` (`0x402000`), et `rcx`/`r11` reflètent la modification effectuée par `syscall`.
6. **Tampon avant traitement** : `x/s &tampon` affiche `"Le Lab 42\n"`, c'est-à-dire les données brutes lues depuis le fichier.
7. **Tampon après traitement** : après un arrêt sur `_start.ecriture`, `x/s &tampon` confirme la conversion en `"LE LAB 42\n"` avant l'appel à `sys_write`.
8. **Fin de session** : `disable 1` désactive le point d'arrêt sur la boucle de lecture pour laisser le programme lire EOF et se terminer proprement avec le code 0.
