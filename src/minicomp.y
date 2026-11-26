/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Etapa 2: analisador sintático do MiniComp.
 *
 * A gramática segue a da especificação (seção 4). As expressões usam uma
 * única regra ambígua, "expressao: expressao OP expressao", e a ambiguidade
 * é resolvida pelas declarações de precedência abaixo, sem nenhum conflito
 * (%expect 0 faz o build falhar se algum aparecer).
 *
 * As ações montam uma árvore sintática (ast.h), mostrada com --arvore. Ela
 * não é necessária para decidir se o programa está correto; serve para
 * mostrar como cada expressão foi agrupada.
 */

%code requires {
#include "ast.h"
}

%code provides {
int yylex(void);
void yyerror(const char *msg);
extern No *arvore_raiz;
}

%{
#include <stdio.h>

#include "erros.h"
#include "lexico.h"

No *arvore_raiz = NULL;

static No *no_em(TipoNo tipo, const char *texto, YYLTYPE l)
{
    return no_novo(tipo, texto, l.first_line, l.first_column);
}
%}

%locations
/* Mensagens de erro montadas por nós (yyreport_syntax_error, no fim). */
%define parse.error custom
/* LAC: o conjunto de tokens esperados informado no erro é exato, mesmo com
 * as reduções padrão das tabelas LALR. */
%define parse.lac full
%expect 0

%union {
    No *no;
    char *txt;
}

%token <txt> ID NUM
%token INT IF ELSE WHILE RETURN PRINT
%token EQ NE LE GE AND OR
%token ERRO_LEXICO

%type <no> programa lista_funcoes funcao parametros lista_parametros parametro
%type <no> bloco lista_comandos comando declaracao atribuicao condicional
%type <no> repeticao impressao retorno chamada_funcao argumentos lista_argumentos
%type <no> expressao

/* Precedência, da menor para a maior, como no C. Todos os binários são
 * associativos à esquerda: a - b - c = (a - b) - c. */
%left OR
%left AND
%left EQ NE
%left '<' '>' LE GE
%left '+' '-'
%left '*' '/' '%'
%precedence '!' UNARIO

%%

/* ---- 4.1 Estrutura do programa e funções -------------------------------- */

programa
    : lista_funcoes                     { arvore_raiz = $1; $$ = $1; }
    ;

lista_funcoes
    : funcao                            { $$ = no_add(no_novo(N_PROGRAMA, NULL, 1, 1), $1); }
    | lista_funcoes funcao              { $$ = no_add($1, $2); }
    ;

funcao
    : INT ID '(' parametros ')' bloco
        {
            int i;
            $$ = no_em(N_FUNCAO, $2, @2);
            for (i = 0; $4 && i < $4->n; ++i)
                no_add($$, $4->filho[i]);
            no_add($$, $6);
        }
    ;

parametros
    : %empty                            { $$ = NULL; }
    | lista_parametros                  { $$ = $1; }
    ;

/* A lista é um nó temporário; seus filhos passam para o nó da função. */
lista_parametros
    : parametro                         { $$ = no_add(no_novo(N_BLOCO, NULL, 0, 0), $1); }
    | lista_parametros ',' parametro    { $$ = no_add($1, $3); }
    ;

parametro
    : INT ID                            { $$ = no_em(N_PARAM, $2, @2); }
    ;

/* ---- 4.2 Comandos -------------------------------------------------------- */

bloco
    : '{' lista_comandos '}'            { $$ = $2; $$->linha = @1.first_line; $$->coluna = @1.first_column; }
    /* Recuperação: um erro dentro do bloco descarta tokens até o '}'. */
    | '{' lista_comandos error '}'      { $$ = $2; }
    ;

lista_comandos
    : %empty                            { $$ = no_novo(N_BLOCO, NULL, 0, 0); }
    | lista_comandos comando            { $$ = no_add($1, $2); }
    ;

/* Recuperação de erros. Depois de relatar um erro, o parser volta ao
 * estado mais recente que aceita o token especial "error":
 *   - "error ';'": descarta tokens até o próximo ';' e segue no comando
 *     seguinte;
 *   - "... expressao error" (nos comandos que terminam em ';'): se o erro
 *     vem logo depois de um comando completo, o mais provável é que falte o
 *     ';'; o comando é aceito como se o ';' estivesse lá, sem descartar nada,
 *     e o token que causou o erro começa o próximo comando.
 * O Bison só volta a relatar erros depois de 3 tokens lidos com sucesso, o
 * que evita mensagens em cascata. */
comando
    : declaracao
    | atribuicao
    | condicional
    | repeticao
    | impressao
    | retorno
    | chamada_funcao ';'                { $$ = $1; }
    | chamada_funcao error              { $$ = $1; }
    | bloco
    | error ';'                         { $$ = NULL; }
    ;

declaracao
    : INT ID ';'                        { $$ = no_em(N_DECL, $2, @2); }
    | INT ID '=' expressao ';'          { $$ = no_add(no_em(N_DECL, $2, @2), no_papel($4, "valor inicial")); }
    | INT ID '=' expressao error        { $$ = NULL; }
    ;

atribuicao
    : ID '=' expressao ';'              { $$ = no_add(no_em(N_ATRIB, $1, @1), $3); }
    | ID '=' expressao error            { $$ = NULL; }
    ;

/* "else if" é aceito como abreviação de "else { if ... }", como em C. Não
 * há ambiguidade do else pendente porque os corpos são sempre blocos. */
condicional
    : IF '(' expressao ')' bloco
        {
            $$ = no_em(N_IF, NULL, @1);
            no_add($$, no_papel($3, "condição"));
            no_add($$, no_papel($5, "então"));
        }
    | IF '(' expressao ')' bloco ELSE bloco
        {
            $$ = no_em(N_IF, NULL, @1);
            no_add($$, no_papel($3, "condição"));
            no_add($$, no_papel($5, "então"));
            no_add($$, no_papel($7, "senão"));
        }
    | IF '(' expressao ')' bloco ELSE condicional
        {
            $$ = no_em(N_IF, NULL, @1);
            no_add($$, no_papel($3, "condição"));
            no_add($$, no_papel($5, "então"));
            no_add($$, no_papel($7, "senão"));
        }
    ;

repeticao
    : WHILE '(' expressao ')' bloco
        {
            $$ = no_em(N_WHILE, NULL, @1);
            no_add($$, no_papel($3, "condição"));
            no_add($$, no_papel($5, "corpo"));
        }
    ;

impressao
    : PRINT '(' expressao ')' ';'       { $$ = no_add(no_em(N_PRINT, NULL, @1), $3); }
    | PRINT '(' expressao ')' error     { $$ = NULL; }
    ;

retorno
    : RETURN expressao ';'              { $$ = no_add(no_em(N_RETURN, NULL, @1), $2); }
    | RETURN expressao error            { $$ = NULL; }
    ;

/* ---- 4.3 Chamadas de funções -------------------------------------------- */

chamada_funcao
    : ID '(' argumentos ')'
        {
            int i;
            $$ = no_em(N_CHAMADA, $1, @1);
            for (i = 0; $3 && i < $3->n; ++i)
                no_add($$, $3->filho[i]);
        }
    ;

argumentos
    : %empty                            { $$ = NULL; }
    | lista_argumentos                  { $$ = $1; }
    ;

lista_argumentos
    : expressao                         { $$ = no_add(no_novo(N_BLOCO, NULL, 0, 0), $1); }
    | lista_argumentos ',' expressao    { $$ = no_add($1, $3); }
    ;

/* ---- 4.4 Expressões ------------------------------------------------------ */

expressao
    : expressao OR expressao            { $$ = no_binario("||", $1, $3, @2.first_line, @2.first_column); }
    | expressao AND expressao           { $$ = no_binario("&&", $1, $3, @2.first_line, @2.first_column); }
    | expressao EQ expressao            { $$ = no_binario("==", $1, $3, @2.first_line, @2.first_column); }
    | expressao NE expressao            { $$ = no_binario("!=", $1, $3, @2.first_line, @2.first_column); }
    | expressao '<' expressao           { $$ = no_binario("<", $1, $3, @2.first_line, @2.first_column); }
    | expressao '>' expressao           { $$ = no_binario(">", $1, $3, @2.first_line, @2.first_column); }
    | expressao LE expressao            { $$ = no_binario("<=", $1, $3, @2.first_line, @2.first_column); }
    | expressao GE expressao            { $$ = no_binario(">=", $1, $3, @2.first_line, @2.first_column); }
    | expressao '+' expressao           { $$ = no_binario("+", $1, $3, @2.first_line, @2.first_column); }
    | expressao '-' expressao           { $$ = no_binario("-", $1, $3, @2.first_line, @2.first_column); }
    | expressao '*' expressao           { $$ = no_binario("*", $1, $3, @2.first_line, @2.first_column); }
    | expressao '/' expressao           { $$ = no_binario("/", $1, $3, @2.first_line, @2.first_column); }
    | expressao '%' expressao           { $$ = no_binario("%", $1, $3, @2.first_line, @2.first_column); }
    | '!' expressao                     { $$ = no_unario("!", $2, @1.first_line, @1.first_column); }
    | '-' expressao %prec UNARIO        { $$ = no_unario("-", $2, @1.first_line, @1.first_column); }
    | '(' expressao ')'                 { $$ = $2; }
    | NUM                               { $$ = no_em(N_NUM, $1, @1); }
    | ID                                { $$ = no_em(N_ID, $1, @1); }
    | chamada_funcao                    { $$ = $1; }
    ;

%%

/* Converte um símbolo do Bison de volta para o código do token, que é o que
 * o lexer e o módulo de erros usam ('+', ';', INT, ID...). */
static int token_do_simbolo(yysymbol_kind_t s)
{
    static const char simples[] = "+-*/%<>=!(){};,";
    static const int nomeados[] = { INT, IF, ELSE, WHILE, RETURN, PRINT, ID, NUM,
                                    EQ, NE, LE, GE, AND, OR, ERRO_LEXICO };
    size_t i;
    if (s == YYSYMBOL_YYEOF)
        return 0;
    for (i = 0; simples[i]; ++i)
        if (YYTRANSLATE((unsigned char)simples[i]) == s)
            return simples[i];
    for (i = 0; i < sizeof nomeados / sizeof nomeados[0]; ++i)
        if (YYTRANSLATE(nomeados[i]) == s)
            return nomeados[i];
    return -1;
}

static int yyreport_syntax_error(const yypcontext_t *ctx)
{
    yysymbol_kind_t simbolos[YYNTOKENS];
    int tokens[YYNTOKENS];
    int i, n = yypcontext_expected_tokens(ctx, simbolos, YYNTOKENS);
    if (n < 0)
        n = 0;
    for (i = 0; i < n; ++i)
        tokens[i] = token_do_simbolo(simbolos[i]);
    erros_sintatico(tokens, n);
    return 0;
}

/* Só é chamada em situações extremas, como falta de memória na pilha do
 * parser; os erros de sintaxe passam por yyreport_syntax_error. */
void yyerror(const char *msg)
{
    fprintf(stderr, "minicomp: %s\n", msg);
}
