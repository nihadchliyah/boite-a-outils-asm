# Outils d'assemblage et d'edition de liens
NASM := nasm
NASMFLAGS := -f elf64 -g -F dwarf

# Detection de l'architecture hote pour l'edition de liens et l'execution
ARCH := $(shell uname -m)
ifeq ($(ARCH),x86_64)
	LD := ld
	RUN :=
else
	LD := $(shell command -v x86_64-linux-gnu-ld 2>/dev/null || echo "ld -m elf_x86_64")
	RUN := $(shell command -v qemu-x86_64-static 2>/dev/null || command -v qemu-x86_64 2>/dev/null)
endif

FILTERS := majuscules compte inverse
BINS := $(FILTERS) test_lib
OBJS := $(BINS:=.o) lib.o

.PHONY: all test clean

all: $(BINS)

$(BINS): %: %.o lib.o
	$(LD) -o $@ $< lib.o

%.o: %.asm
	$(NASM) $(NASMFLAGS) -o $@ $<

test: all
	$(RUN) ./test_lib
	RUN="$(RUN)" bash ./tests.sh

clean:
	rm -f $(OBJS) $(BINS)
