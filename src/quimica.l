/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Desafio adicional: analisador léxico de fórmulas e reações químicas.
 *
 * Cada linha da entrada é uma fórmula ou uma equação. O lexer reconhece:
 *   ELEMENTO   símbolo de um dos 118 elementos (H, He, ..., Og)
 *   INDICE     número colado depois de um elemento, ')' ou ']'   (H2, (OH)2)
 *   COEF       número no início de um composto                    (2H2O)
 *   CARGA      ^2-, ^3+, ^+, ^-                                   (SO4^2-)
 *   ESTADO     (s), (l), (g), (aq)
 *   ELETRON    e^-
 *   SETA       -> ou →        SETA_REV   <->, <=> ou ⇌
 *   PONTO      ·, . ou * entre as partes de um hidrato            (CuSO4·5H2O)
 *   '+' '(' ')' '[' ']' e FIM_LINHA
 * Espaços separam compostos, mas não podem aparecer dentro de uma fórmula:
 * "H2 O2" é um erro, e não H2O2. Por isso o mesmo dígito vira INDICE ou
 * COEF conforme o que vem antes dele e se há espaço no meio.
 */

%{
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "quimica.h"
#include "quimica.tab.h"

static int linha = 1, coluna = 1;
static int tok_linha, tok_coluna, tok_largura;
static int espaco = 0;           /* houve espaço desde o último token */
static int nova_linha = 1;       /* o próximo token começa uma linha nova */
static int setas = 0;

#define HIST 4
static QToken hist[HIST];
static QAbertura aberturas[64];
static int n_aberturas = 0;
static int ultimo_fechado = 0;

static const char *const SIMBOLOS[NUM_ELEMENTOS + 1] = {
    "",
    "H",  "He", "Li", "Be", "B",  "C",  "N",  "O",  "F",  "Ne",
    "Na", "Mg", "Al", "Si", "P",  "S",  "Cl", "Ar", "K",  "Ca",
    "Sc", "Ti", "V",  "Cr", "Mn", "Fe", "Co", "Ni", "Cu", "Zn",
    "Ga", "Ge", "As", "Se", "Br", "Kr", "Rb", "Sr", "Y",  "Zr",
    "Nb", "Mo", "Tc", "Ru", "Rh", "Pd", "Ag", "Cd", "In", "Sn",
    "Sb", "Te", "I",  "Xe", "Cs", "Ba", "La", "Ce", "Pr", "Nd",
    "Pm", "Sm", "Eu", "Gd", "Tb", "Dy", "Ho", "Er", "Tm", "Yb",
    "Lu", "Hf", "Ta", "W",  "Re", "Os", "Ir", "Pt", "Au", "Hg",
    "Tl", "Pb", "Bi", "Po", "At", "Rn", "Fr", "Ra", "Ac", "Th",
    "Pa", "U",  "Np", "Pu", "Am", "Cm", "Bk", "Cf", "Es", "Fm",
    "Md", "No", "Lr", "Rf", "Db", "Sg", "Bh", "Hs", "Mt", "Ds",
    "Rg", "Cn", "Nh", "Fl", "Mc", "Lv", "Ts", "Og"
};

const char *qlex_simbolo(int z)
{
    return z >= 1 && z <= NUM_ELEMENTOS ? SIMBOLOS[z] : "?";
}

static int numero_atomico(const char *s)
{
    int z;
    for (z = 1; z <= NUM_ELEMENTOS; ++z)
        if (strcmp(SIMBOLOS[z], s) == 0)
            return z;
    return 0;
}

static int largura_utf8(const char *s, int n)
{
    int i, l = 0;
    for (i = 0; i < n; ++i)
        if (((unsigned char)s[i] & 0xC0) != 0x80)
            ++l;
    return l;
}

#define YY_USER_ACTION                                       \
    tok_linha = linha;                                       \
    tok_coluna = coluna;                                     \
    tok_largura = largura_utf8(yytext, (int)yyleng);         \
    coluna += tok_largura;

/* Registra o token no histórico da linha e o devolve. */
static int registrar(int tipo)
{
    int i;
    if (nova_linha) {
        /* Primeiro token de uma linha: zera o contexto da linha anterior. */
        memset(hist, 0, sizeof hist);
        for (i = 0; i < HIST; ++i)
            hist[i].tipo = -1;
        n_aberturas = 0;
        setas = 0;
        ultimo_fechado = 0;
        nova_linha = 0;
    }
    for (i = HIST - 1; i > 0; --i)
        hist[i] = hist[i - 1];
    hist[0].tipo = tipo;
    hist[0].linha = tok_linha;
    hist[0].coluna = tok_coluna;
    hist[0].largura = tok_largura;
    hist[0].sem_par = 0;
    snprintf(hist[0].texto, sizeof hist[0].texto, "%.*s", (int)yyleng, yytext);

    switch (tipo) {
    case '(':
    case '[':
        if (n_aberturas < 64) {
            aberturas[n_aberturas].tipo = (char)tipo;
            aberturas[n_aberturas].coluna = tok_coluna;
            ++n_aberturas;
        }
        break;
    case ')':
    case ']':
        if (n_aberturas == 0)
            hist[0].sem_par = 1;
        else if (aberturas[n_aberturas - 1].tipo != (tipo == ')' ? '(' : '['))
            hist[0].sem_par = 2;
        else
            ultimo_fechado = aberturas[--n_aberturas].tipo;
        break;
    case SETA:
    case SETA_REV:
        ++setas;
        break;
    case FIM_LINHA:
        nova_linha = 1;
        break;
    }
    espaco = 0;
    return tipo;
}

#define TOKEN(t) return registrar(t)

static int anterior(void) { return nova_linha ? -1 : hist[0].tipo; }

/* O último token terminou uma fórmula (um índice pode vir colado a ele). */
static int fim_de_formula(int t) { return t == ELEMENTO || t == ')' || t == ']'; }

static int erro(const char *msg, const char *dica)
{
    q_erro_lexico(tok_linha, tok_coluna, tok_largura, msg, dica);
    TOKEN(ERRO_LEXICO);
}

static char msg[256];

/* Elemento, '(' ou '[' depois de um espaço que vem logo após uma fórmula. */
static int espaco_na_formula(void)
{
    int a = anterior();
    return espaco && (fim_de_formula(a) || a == INDICE);
}
%}

%option noyywrap nounput noinput never-interactive 8bit

%%

[ \t\r]+                    { espaco = 1; }
"#"[^\n]*                   ;
\n                          { yylval.num = linha; ++linha; coluna = 1; TOKEN(FIM_LINHA); }

"("(s|l|g|aq)")"            TOKEN(ESTADO);
"e^-"                       { yylval.num = -1; TOKEN(ELETRON); }

[A-Z][a-z]?                 {
                                int z = numero_atomico(yytext);
                                if (!z) {
                                    snprintf(msg, sizeof msg, "elemento químico desconhecido '%s'", yytext);
                                    return erro(msg, yyleng == 2 ? "o símbolo tem uma maiúscula seguida de no máximo "
                                                                   "uma minúscula, como Na, Cl e Fe"
                                                                 : NULL);
                                }
                                if (espaco_na_formula())
                                    return erro("espaço no meio de uma fórmula",
                                                "para separar compostos use '+'; dentro da fórmula os símbolos vêm juntos, como em H2O2");
                                yylval.num = z;
                                TOKEN(ELEMENTO);
                            }
[a-z]+                      {
                                char maiuscula[3] = { (char)toupper((unsigned char)yytext[0]), 0, 0 };
                                snprintf(msg, sizeof msg, "'%s' não é um símbolo de elemento", yytext);
                                if (yyleng >= 2) {
                                    maiuscula[1] = yytext[1];
                                    if (!numero_atomico(maiuscula))
                                        maiuscula[1] = 0;
                                }
                                if (numero_atomico(maiuscula)) {
                                    static char d[128];
                                    snprintf(d, sizeof d, "os símbolos começam com letra maiúscula: '%s'", maiuscula);
                                    return erro(msg, d);
                                }
                                return erro(msg, "os símbolos dos elementos começam com letra maiúscula, como em H2O e NaCl");
                            }

0[0-9]*                     {
                                snprintf(msg, sizeof msg, "número '%s' inválido", yytext);
                                return erro(msg, "índices e coeficientes são inteiros positivos, sem zeros à esquerda");
                            }
[1-9][0-9]*                 {
                                if (yyleng > 6)
                                    return erro("número grande demais", NULL);
                                yylval.num = atoi(yytext);
                                if (!espaco && fim_de_formula(anterior()))
                                    TOKEN(INDICE);
                                TOKEN(COEF);
                            }

"^"[1-9][0-9]?[+-]          {
                                if (espaco)
                                    return erro("espaço antes da carga", "a carga vem colada à fórmula: SO4^2-");
                                yylval.num = atoi(yytext + 1) * (yytext[yyleng - 1] == '-' ? -1 : 1);
                                TOKEN(CARGA);
                            }
"^"[+-]                     {
                                if (espaco)
                                    return erro("espaço antes da carga", "a carga vem colada à fórmula: Na^+");
                                yylval.num = yytext[1] == '-' ? -1 : 1;
                                TOKEN(CARGA);
                            }
"^"[^ \t\n]*                {
                                snprintf(msg, sizeof msg, "carga malformada '%s'", yytext);
                                return erro(msg, "escreva a carga como ^2-, ^3+, ^+ ou ^-");
                            }

"->"|"→"                    TOKEN(SETA);
"<->"|"<=>"|"⇌"|"⇄"         TOKEN(SETA_REV);
"="                         { return erro("'=' não separa reagentes de produtos", "use a seta '->' (ou '<->' para reações reversíveis)"); }

"·"|"."|"*"                 TOKEN(PONTO);

"("|"["                     {
                                if (espaco_na_formula())
                                    return erro("espaço no meio de uma fórmula", "para separar compostos use '+'");
                                TOKEN(yytext[0]);
                            }
"+"|")"|"]"                 TOKEN(yytext[0]);

[\xC2-\xF4][\x80-\xBF]+     { snprintf(msg, sizeof msg, "caractere inválido '%s'", yytext); return erro(msg, NULL); }
.                           { snprintf(msg, sizeof msg, "caractere inválido '%s'", yytext); return erro(msg, NULL); }

<<EOF>>                     {
                                /* Última linha sem '\n': fecha a linha mesmo assim. */
                                if (!nova_linha) {
                                    tok_linha = linha;
                                    tok_coluna = coluna;
                                    tok_largura = 1;
                                    yylval.num = linha;
                                    TOKEN(FIM_LINHA);
                                }
                                return 0;
                            }

%%

void qlex_iniciar(const char *texto, int tamanho)
{
    linha = 1;
    coluna = 1;
    espaco = 0;
    nova_linha = 1;
    setas = 0;
    n_aberturas = 0;
    yy_scan_bytes(texto, tamanho);
}

void qlex_finalizar(void) { yylex_destroy(); }

const QToken *qlex_token(int recuo)
{
    static QToken inicio = { -1, "", 0, 0, 0, 0 };
    if (recuo < 0 || recuo >= HIST)
        return &inicio;
    return &hist[recuo];
}

int qlex_aberturas(const QAbertura **v)
{
    *v = aberturas;
    return n_aberturas;
}

int qlex_setas_na_linha(void) { return setas; }
int qlex_ultimo_fechado(void) { return ultimo_fechado; }
