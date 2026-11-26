# MiniComp - Projeto Prático 2 de Compiladores
# Integrantes:
#   Francisco Eduardo Fontenele Ramos Neto (15452569)
#   Guilherme Borges de Pádua Barbosa (15653045)
#   Vinicius Botte (15522900)
#
# Alvos: all (padrão), test, conflicts, zip, clean.

# O make do MSYS2 não repassa a variável OS, por isso o uname também é olhado.
UNAME := $(shell uname -s 2>/dev/null)
ifneq ($(OS)$(findstring MINGW,$(UNAME))$(findstring MSYS,$(UNAME))$(findstring CYGWIN,$(UNAME)),)
  WINDOWS := 1
endif

# No macOS o bison do sistema é o 2.3, velho demais; se o do Homebrew estiver
# instalado, ele é usado automaticamente.
ifeq ($(origin BISON),undefined)
  BISON := bison
  ifeq ($(UNAME),Darwin)
    BREW_BISON := $(firstword $(wildcard /opt/homebrew/opt/bison/bin/bison /usr/local/opt/bison/bin/bison))
    ifneq ($(BREW_BISON),)
      BISON := $(BREW_BISON)
    endif
  endif
endif
FLEX   ?= flex
CC     ?= cc
CFLAGS ?= -std=c99 -O2 -Wall -Wextra

ifdef WINDOWS
  EXE := .exe
  # Sem -static o .exe depende das DLLs do MSYS2 e falha fora do terminal dele.
  LDFLAGS += -static
endif

MINICOMP := minicomp$(EXE)
QUIMICA  := quimica$(EXE)
B        := build
INC      := -Isrc -I$(B)

OBJ_MINICOMP := $(B)/minicomp.tab.o $(B)/minicomp.yy.o $(B)/ast.o $(B)/erros.o $(B)/fonte.o $(B)/main.o
OBJ_QUIMICA  := $(B)/quimica.tab.o $(B)/quimica.yy.o $(B)/fonte.o

DIST     := projeto2-minicomp
DIST_SRC := README.md Makefile relatorio.pdf .gitattributes tests/run_tests.sh \
            $(wildcard src/*.l src/*.y src/*.c src/*.h)
DIST_TST := $(wildcard tests/*/*.mc tests/*/*.txt tests/*/*.out)

.PHONY: all test conflicts zip clean

all: $(MINICOMP) $(QUIMICA)

$(MINICOMP): $(OBJ_MINICOMP)
	$(CC) $(CFLAGS) -o $@ $(OBJ_MINICOMP) $(LDFLAGS)

$(QUIMICA): $(OBJ_QUIMICA)
	$(CC) $(CFLAGS) -o $@ $(OBJ_QUIMICA) $(LDFLAGS)

$(B):
	mkdir -p $(B)

# parse.error custom precisa do Bison 3.6 ou mais novo. Sem esta checagem o
# erro de um Bison velho seria pouco claro.
define CHECA_BISON
	@v=`$(BISON) --version | sed -n '1s/.* \([0-9][0-9]*\.[0-9][0-9]*\).*/\1/p'`; \
	maj=$${v%%.*}; min=$${v#*.}; \
	if [ -z "$$v" ] || [ "$$maj" -lt 3 ] || { [ "$$maj" -eq 3 ] && [ "$$min" -lt 6 ]; }; then \
	  echo "Erro: é preciso o Bison 3.6 ou mais novo; encontrado: `$(BISON) --version | head -1`"; \
	  echo "No macOS: brew install bison (o Makefile acha o do Homebrew sozinho)"; \
	  exit 1; \
	fi
endef

$(B)/minicomp.tab.c: src/minicomp.y | $(B)
	$(CHECA_BISON)
	$(BISON) -Wall -d -o $@ $<
$(B)/minicomp.tab.h: $(B)/minicomp.tab.c

$(B)/quimica.tab.c: src/quimica.y | $(B)
	$(CHECA_BISON)
	$(BISON) -Wall -d -o $@ $<
$(B)/quimica.tab.h: $(B)/quimica.tab.c

$(B)/minicomp.yy.c: src/minicomp.l $(B)/minicomp.tab.h | $(B)
	$(FLEX) -o $@ $<

$(B)/quimica.yy.c: src/quimica.l $(B)/quimica.tab.h | $(B)
	$(FLEX) -o $@ $<

# O código gerado pelo Flex tem funções que não usamos; o aviso é só ruído.
$(B)/%.yy.o: $(B)/%.yy.c
	$(CC) $(CFLAGS) -Wno-unused-function $(INC) -c -o $@ $<

$(B)/%.tab.o: $(B)/%.tab.c
	$(CC) $(CFLAGS) $(INC) -c -o $@ $<

$(B)/minicomp.yy.o $(B)/minicomp.tab.o: src/ast.h src/erros.h src/lexico.h src/fonte.h
$(B)/quimica.yy.o $(B)/quimica.tab.o: src/quimica.h src/fonte.h

$(B)/ast.o: src/ast.c src/ast.h | $(B)
	$(CC) $(CFLAGS) $(INC) -c -o $@ $<
$(B)/fonte.o: src/fonte.c src/fonte.h | $(B)
	$(CC) $(CFLAGS) $(INC) -c -o $@ $<
$(B)/erros.o: src/erros.c src/erros.h src/lexico.h src/fonte.h $(B)/minicomp.tab.h | $(B)
	$(CC) $(CFLAGS) $(INC) -c -o $@ $<
$(B)/main.o: src/main.c src/ast.h src/erros.h src/lexico.h src/fonte.h $(B)/minicomp.tab.h | $(B)
	$(CC) $(CFLAGS) $(INC) -c -o $@ $<

test: all
	sh tests/run_tests.sh ./$(MINICOMP) ./$(QUIMICA)

# Mostra contraexemplos caso a gramática passe a ter conflitos.
conflicts: | $(B)
	$(BISON) -Wall -Wcounterexamples -d -o $(B)/conflitos-minicomp.tab.c src/minicomp.y
	$(BISON) -Wall -Wcounterexamples -d -o $(B)/conflitos-quimica.tab.c src/quimica.y

zip:
	rm -rf $(B)/dist $(DIST).zip
	mkdir -p $(B)/dist/$(DIST)
	for f in $(DIST_SRC) $(DIST_TST); do \
	  mkdir -p $(B)/dist/$(DIST)/`dirname $$f` && cp $$f $(B)/dist/$(DIST)/$$f || exit 1; \
	done
	cd $(B)/dist && if command -v zip >/dev/null 2>&1; then \
	  zip -qr ../../$(DIST).zip $(DIST); \
	else \
	  python3 -m zipfile -c ../../$(DIST).zip $(DIST) || python -m zipfile -c ../../$(DIST).zip $(DIST); \
	fi
	@echo "Gerado $(DIST).zip"

clean:
	rm -rf $(B) minicomp minicomp.exe quimica quimica.exe $(DIST).zip
