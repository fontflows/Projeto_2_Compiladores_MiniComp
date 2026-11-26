/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Desafio adicional: analisador de fórmulas e reações químicas.
 * Tipos e funções compartilhados pelo lexer (quimica.l) e pelo parser
 * (quimica.y).
 */
#ifndef QUIMICA_H
#define QUIMICA_H

#define NUM_ELEMENTOS 118
#define QLEX_TEXTO_MAX 48

/* Quantidade de átomos de cada elemento (índice = número atômico) e carga.
 * A ordem guarda os elementos na ordem em que aparecem, para a impressão. */
typedef struct {
    long long atomos[NUM_ELEMENTOS + 1];
    int ordem[NUM_ELEMENTOS];
    int n_ordem;
    long long carga;
    int especies;  /* quantos compostos foram somados (num lado da reação) */
} Composicao;

/* Símbolo do elemento de número atômico z (1..118). */
const char *qlex_simbolo(int z);

/* ---- Contexto do lexer, usado nas mensagens de erro ---- */

typedef struct {
    int tipo;
    char texto[QLEX_TEXTO_MAX];
    int linha, coluna, largura;
    int sem_par;   /* ')' ou ']' sem abertura (1) ou fechando o tipo errado (2) */
} QToken;

typedef struct {
    char tipo;     /* '(' ou '[' */
    int coluna;
} QAbertura;

void qlex_iniciar(const char *texto, int tamanho);
void qlex_finalizar(void);
/* Tokens da linha atual: 0 = o último lido; tipo -1 = início da linha. */
const QToken *qlex_token(int recuo);
int qlex_aberturas(const QAbertura **v);
int qlex_setas_na_linha(void);
int qlex_ultimo_fechado(void); /* '(' ou '[' do último ')' ou ']' casado */

/* Relato (implementado em quimica.y). */
void q_erro_lexico(int linha, int coluna, int largura, const char *mensagem, const char *dica);

#endif
