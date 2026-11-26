/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Árvore sintática abstrata. Não é usada para executar nada: serve para a
 * opção --arvore mostrar como o programa foi entendido (em especial a
 * precedência e a associatividade dos operadores) e para o resumo das
 * funções reconhecidas.
 *
 * Todos os nós e textos ficam numa arena liberada de uma vez no fim de cada
 * arquivo, o que dispensa %destructor no Bison: nós abandonados durante a
 * recuperação de erros também são liberados.
 */
#ifndef AST_H
#define AST_H

#include <stdio.h>

typedef enum {
    N_PROGRAMA,
    N_FUNCAO,    /* texto = nome; filhos = N_PARAM..., N_BLOCO */
    N_PARAM,     /* texto = nome */
    N_BLOCO,
    N_DECL,      /* texto = nome; filho opcional = valor inicial */
    N_ATRIB,     /* texto = nome; filho = expressão */
    N_IF,        /* condição, então, [senão] */
    N_WHILE,     /* condição, corpo */
    N_PRINT,
    N_RETURN,
    N_CHAMADA,   /* texto = nome; filhos = argumentos */
    N_BINARIO,   /* texto = operador */
    N_UNARIO,    /* texto = operador */
    N_NUM,
    N_ID
} TipoNo;

typedef struct No {
    TipoNo tipo;
    const char *texto;
    const char *papel; /* rótulo do filho no pai: "condição", "então"... */
    int linha;
    int coluna;
    int n;
    int cap;
    struct No **filho;
} No;

No *no_novo(TipoNo tipo, const char *texto, int linha, int coluna);
No *no_add(No *pai, No *filho);            /* ignora filho NULL */
No *no_papel(No *no, const char *papel);   /* devolve o próprio nó */
No *no_binario(const char *op, No *esq, No *dir, int linha, int coluna);
No *no_unario(const char *op, No *operando, int linha, int coluna);

char *arena_texto(const char *s, int tamanho);
void arena_liberar(void);

/* Resumo: "int soma(int a, int b)" */
void ast_assinatura(FILE *saida, const No *funcao);
void ast_imprimir(FILE *saida, const No *raiz);

#endif
