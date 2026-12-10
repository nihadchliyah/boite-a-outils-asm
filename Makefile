# Outils d'assemblage, de compilation C et d'edition de liens
NASM := nasm
NASMFLAGS := -f elf64 -g -F dwarf
CFLAGS := -Wall -Wextra
CC_NATIF := gcc

# Detection de l'architecture hote
ARCH := $(shell uname -m)
ifeq ($(ARCH),x86_64)
	CC := gcc
	AR := ar
	OBJDUMP := objdump
	LD := ld
	RUN :=
	CC_ARM := aarch64-linux-gnu-gcc
	RUN_ARM := qemu-aarch64 -L /usr/aarch64-linux-gnu
else
	CC := x86_64-linux-gnu-gcc
	AR := x86_64-linux-gnu-ar
	OBJDUMP := x86_64-linux-gnu-objdump
	LD := $(shell command -v x86_64-linux-gnu-ld 2>/dev/null || echo "ld -m elf_x86_64")
	RUN := qemu-x86_64 -L /usr/x86_64-linux-gnu
	CC_ARM := gcc
	RUN_ARM :=
endif

FILTERS := majuscules compte inverse
ASM_BINS := $(FILTERS) test_lib
BINS := $(ASM_BINS) demo tests_c chrono-O0 chrono-O2 matrice
OBJS := $(ASM_BINS:=.o) lib.o reference-O0.o reference-O2.o

.PHONY: all test desassemblage mesures arm clean

all: $(FILTERS) test_lib libtexte.a demo tests_c

$(ASM_BINS): %: %.o lib.o
	$(LD) -o $@ $< lib.o

%.o: %.asm
	$(NASM) $(NASMFLAGS) -o $@ $<

libtexte.a: lib.o
	$(AR) rcs $@ $<

demo: main.c libtexte.a texte.h
	$(CC) $(CFLAGS) main.c -L. -ltexte -o $@

tests_c: tests_c.c libtexte.a texte.h
	$(CC) $(CFLAGS) tests_c.c -L. -ltexte -o $@

reference-O0.o: reference.c
	$(CC) $(CFLAGS) -O0 -c $< -o $@

reference-O2.o: reference.c
	$(CC) $(CFLAGS) -O2 -c $< -o $@

chrono-O0: chrono.c reference-O0.o libtexte.a texte.h
	$(CC) $(CFLAGS) -O2 chrono.c reference-O0.o -L. -ltexte -o $@

chrono-O2: chrono.c reference-O2.o libtexte.a texte.h
	$(CC) $(CFLAGS) -O2 chrono.c reference-O2.o -L. -ltexte -o $@

matrice: matrice.c
	$(CC_NATIF) $(CFLAGS) -O2 $< -o $@

mesures: chrono-O0 chrono-O2 matrice
	$(RUN) ./chrono-O0
	$(RUN) ./chrono-O2
	./matrice

arm/test_arm: arm/test_arm.c arm/compter_lignes.s
	$(CC_ARM) $(CFLAGS) arm/test_arm.c arm/compter_lignes.s -o $@

arm: arm/test_arm
	$(RUN_ARM) ./arm/test_arm

desassemblage: lib.o reference-O0.o reference-O2.o
	mkdir -p docs
	$(OBJDUMP) -d -M intel lib.o > docs/desassemblage-lib.txt
	$(OBJDUMP) -d -M intel reference-O0.o > docs/desassemblage-O0.txt
	$(OBJDUMP) -d -M intel reference-O2.o > docs/desassemblage-O2.txt

test: all
	$(RUN) ./test_lib
	RUN="$(RUN)" bash ./tests.sh
	$(RUN) ./tests_c

clean:
	rm -f $(OBJS) libtexte.a $(BINS) arm/test_arm
