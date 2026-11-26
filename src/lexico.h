/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Contexto que o analisador léxico guarda enquanto entrega os tokens. O
 * parser não precisa dele para reconhecer a linguagem; ele existe para que
 * as mensagens de erro sejam específicas: os últimos tokens lidos, os '{' e
 * '(' ainda abertos e em que linha cada um foi aberto.
 */
#ifndef LEXICO_H
#define LEXICO_H

#define LEX_TEXTO_MAX 64

/* Quem abriu um '(' ou um '{'. */
typedef enum {
    DONO_NENHUM,
    DONO_FUNCAO,   /* '(' da lista de parâmetros ou '{' do corpo de uma função */
    DONO_CHAMADA,  /* '(' de uma chamada: nome guarda a função chamada */
    DONO_IF,
    DONO_WHILE,
    DONO_ELSE,
    DONO_PRINT
} Dono;

typedef struct {
    int tipo;                    /* código do token (0 = fim do arquivo) */
    char texto[LEX_TEXTO_MAX];   /* lexema, truncado se for muito longo */
    int linha, coluna;           /* início */
    int linha_fim, coluna_fim;   /* último caractere */
    int largura;                 /* em caracteres, se couber numa linha */
    int sem_par;                 /* ')' ou '}' sem abertura correspondente */
} Token;

typedef struct {
    int linha, coluna;
    int recuo;                   /* recuo da linha onde está o '{' */
    Dono dono;
    char nome[LEX_TEXTO_MAX];    /* nome da função, quando há */
} Abertura;

/* Prepara o lexer para analisar o texto já carregado em fonte.c. */
void lex_iniciar(const char *texto, int tamanho);
void lex_finalizar(void);

/* Se diferente de zero, erros léxicos não são impressos (usado pela listagem
 * de tokens, que faz uma passada só do lexer antes do parser). */
void lex_silenciar(int sim);

/* Tokens mais recentes: 0 = o último entregue (o lookahead no momento de um
 * erro sintático), 1 = o anterior, e assim por diante até LEX_HISTORICO-1. */
#define LEX_HISTORICO 4
const Token *lex_token(int recuo);
int lex_total_tokens(void);

/* Pilhas de '{' e '(' abertos, do mais externo (0) ao mais interno. */
int lex_chaves(const Abertura **v);
int lex_parenteses(const Abertura **v);
/* O último '(' fechado (útil quando o erro vem logo depois do ')'). */
const Abertura *lex_ultimo_fechado(void);

/* Um '}' cujo recuo é menor que o da linha do '{' que ele fechou é sinal de
 * que algum '}' foi esquecido antes dele. Guarda o primeiro caso. */
typedef struct {
    int existe;
    Abertura aberto;             /* o '{' que esse '}' acabou fechando */
    int linha_fecha, coluna_fecha;
    int tem_alvo;                /* achou um '{' externo com o mesmo recuo */
    Abertura alvo;
} Suspeita;
const Suspeita *lex_suspeita(void);

int yylex(void);
const char *lex_nome_token(int tipo);

#endif
