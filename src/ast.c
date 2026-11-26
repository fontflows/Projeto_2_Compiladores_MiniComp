/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Construção e impressão da árvore sintática.
 */
#include "ast.h"

#include <stdlib.h>
#include <string.h>

/* ---- Arena ------------------------------------------------------------ */

typedef struct Bloco {
    struct Bloco *prox;
} Bloco;

static Bloco *arena = NULL;

static void *arena_alocar(size_t n)
{
    Bloco *b = malloc(sizeof(Bloco) + n);
    if (!b) {
        fprintf(stderr, "minicomp: memória insuficiente\n");
        exit(3);
    }
    b->prox = arena;
    arena = b;
    memset(b + 1, 0, n);
    return b + 1;
}

char *arena_texto(const char *s, int tamanho)
{
    char *t = arena_alocar((size_t)tamanho + 1);
    memcpy(t, s, (size_t)tamanho);
    t[tamanho] = '\0';
    return t;
}

void arena_liberar(void)
{
    while (arena) {
        Bloco *prox = arena->prox;
        free(arena);
        arena = prox;
    }
}

/* ---- Nós -------------------------------------------------------------- */

No *no_novo(TipoNo tipo, const char *texto, int linha, int coluna)
{
    No *no = arena_alocar(sizeof(No));
    no->tipo = tipo;
    no->texto = texto;
    no->linha = linha;
    no->coluna = coluna;
    return no;
}

No *no_add(No *pai, No *filho)
{
    if (!pai || !filho)
        return pai;
    if (pai->n == pai->cap) {
        int cap = pai->cap ? pai->cap * 2 : 4;
        No **novo = arena_alocar((size_t)cap * sizeof(No *));
        if (pai->n)
            memcpy(novo, pai->filho, (size_t)pai->n * sizeof(No *));
        pai->filho = novo;
        pai->cap = cap;
    }
    pai->filho[pai->n++] = filho;
    return pai;
}

No *no_papel(No *no, const char *papel)
{
    if (no)
        no->papel = papel;
    return no;
}

No *no_binario(const char *op, No *esq, No *dir, int linha, int coluna)
{
    No *no = no_novo(N_BINARIO, op, linha, coluna);
    no_add(no, esq);
    no_add(no, dir);
    return no;
}

No *no_unario(const char *op, No *operando, int linha, int coluna)
{
    No *no = no_novo(N_UNARIO, op, linha, coluna);
    no_add(no, operando);
    return no;
}

/* ---- Impressão -------------------------------------------------------- */

void ast_assinatura(FILE *saida, const No *f)
{
    int i, primeiro = 1;
    fprintf(saida, "int %s(", f->texto);
    for (i = 0; i < f->n; ++i) {
        if (f->filho[i]->tipo != N_PARAM)
            continue;
        fprintf(saida, "%sint %s", primeiro ? "" : ", ", f->filho[i]->texto);
        primeiro = 0;
    }
    fprintf(saida, ")");
}

static void rotulo(FILE *saida, const No *no)
{
    if (no->papel)
        fprintf(saida, "%s: ", no->papel);
    switch (no->tipo) {
    case N_PROGRAMA:
        fprintf(saida, "programa (%d %s)", no->n, no->n == 1 ? "função" : "funções");
        break;
    case N_FUNCAO:
        fprintf(saida, "função ");
        ast_assinatura(saida, no);
        fprintf(saida, "  [linha %d]", no->linha);
        break;
    case N_PARAM:
        fprintf(saida, "parâmetro int %s", no->texto);
        break;
    case N_BLOCO:
        fprintf(saida, no->n ? "bloco" : "bloco (vazio)");
        break;
    case N_DECL:
        fprintf(saida, "declaração int %s%s", no->texto, no->n ? " =" : "");
        break;
    case N_ATRIB:
        fprintf(saida, "atribuição %s =", no->texto);
        break;
    case N_IF:
        fprintf(saida, no->n > 2 ? "if-else" : "if");
        break;
    case N_WHILE:
        fprintf(saida, "while");
        break;
    case N_PRINT:
        fprintf(saida, "print");
        break;
    case N_RETURN:
        fprintf(saida, "return");
        break;
    case N_CHAMADA:
        if (no->n == 0)
            fprintf(saida, "chamada %s()", no->texto);
        else
            fprintf(saida, "chamada %s (%d %s)", no->texto, no->n, no->n == 1 ? "argumento" : "argumentos");
        break;
    case N_BINARIO:
        fprintf(saida, "%s", no->texto);
        break;
    case N_UNARIO:
        fprintf(saida, "%s (unário)", no->texto);
        break;
    case N_NUM:
    case N_ID:
        fprintf(saida, "%s", no->texto);
        break;
    }
}

/* Filho que aparece na árvore: a função mostra os parâmetros na própria
 * assinatura, então só o corpo desce. */
static int visivel(const No *pai, const No *filho)
{
    return !(pai->tipo == N_FUNCAO && filho->tipo == N_PARAM);
}

/* prefixo guarda o desenho das linhas verticais dos ancestrais. */
static void imprimir(FILE *saida, const No *no, char *prefixo, size_t usado, size_t cap, int ultimo, int raiz)
{
    int i, ultimo_visivel = -1;
    size_t novo = usado;

    if (!raiz)
        fprintf(saida, "%s%s", prefixo, ultimo ? "└── " : "├── ");
    rotulo(saida, no);
    fputc('\n', saida);

    for (i = 0; i < no->n; ++i)
        if (visivel(no, no->filho[i]))
            ultimo_visivel = i;

    if (!raiz) {
        const char *extra = ultimo ? "    " : "│   ";
        size_t len = strlen(extra);
        if (usado + len + 1 > cap)
            return; /* aninhamento absurdo: corta a impressão */
        memcpy(prefixo + usado, extra, len + 1);
        novo = usado + len;
    }
    for (i = 0; i < no->n; ++i)
        if (visivel(no, no->filho[i]))
            imprimir(saida, no->filho[i], prefixo, novo, cap, i == ultimo_visivel, 0);
    prefixo[usado] = '\0';
}

void ast_imprimir(FILE *saida, const No *raiz)
{
    char prefixo[8192] = "";
    if (raiz)
        imprimir(saida, raiz, prefixo, 0, sizeof prefixo, 1, 1);
}
