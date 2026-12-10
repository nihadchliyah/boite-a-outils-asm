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
else
	CC := x86_64-linux-gnu-gcc
	AR := x86_64-linux-gnu-ar
	OBJDUMP := x86_64-linux-gnu-objdump
	LD := $(shell command -v x86_64-linux-gnu-ld 2>/dev/null || echo "ld -m elf_x86_64")
	RUN := qemu-x86_64 -L /usr/x86_64-linux-gnu
endif

FILTERS := majuscules compte inverse
ASM_BINS := $(FILTERS) test_lib
BINS := $(ASM_BINS) demo tests_c
OBJS := $(ASM_BINS:=.o) lib.o

.PHONY: all test clean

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

test: all
	$(RUN) ./test_lib
	RUN="$(RUN)" bash ./tests.sh
	$(RUN) ./tests_c

clean:
	rm -f $(OBJS) libtexte.a $(BINS)
