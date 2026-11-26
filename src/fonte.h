/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Texto-fonte em memória. O arquivo inteiro é lido antes da análise para
 * que as mensagens de erro possam mostrar a linha do problema com um
 * marcador embaixo do token, como fazem o gcc e o clang.
 */
#ifndef FONTE_H
#define FONTE_H

#include <stddef.h>
#include <stdio.h>

/* Lê o arquivo (ou a entrada padrão, se o caminho for "-"). Devolve 0 em
 * caso de sucesso. O nome exibido é só o nome do arquivo, sem diretórios. */
int fonte_carregar(const char *caminho);
/* Usa um texto já em memória (por exemplo, vindo da linha de comando). */
int fonte_usar_texto(const char *nome_exibido, const char *conteudo);
void fonte_liberar(void);

const char *fonte_nome(void);
const char *fonte_texto(void);
size_t fonte_tamanho(void);
int fonte_num_linhas(void);

/* Início da linha (1 = primeira) e seu tamanho em bytes, sem "\r\n". */
const char *fonte_linha(int linha, int *tamanho);

/* Largura do recuo da linha (tabulação conta até o próximo múltiplo de 4)
 * e quantos caracteres de espaço há antes do primeiro caractere visível. */
int fonte_recuo(int linha, int *brancos);

/* Colunas contam caracteres, não bytes: um caractere UTF-8 vale 1. */
int fonte_largura_utf8(const char *s, int bytes);

/* Uma marca num trecho: posição (linha/coluna), quantos caracteres
 * sublinhar e um rótulo opcional escrito depois do marcador. */
typedef struct {
    int linha;
    int coluna;
    int largura;
    const char *rotulo;
} Marca;

/* Imprime as linhas das marcas (em ordem) com os marcadores embaixo.
 * A segunda marca é opcional (linha 0 = ausente). */
void fonte_trecho(FILE *saida, Marca principal, Marca secundaria);

#endif
