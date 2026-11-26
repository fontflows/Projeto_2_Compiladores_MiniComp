/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Etapa 1: analisador léxico do MiniComp.
 *
 * Reconhece palavras reservadas, identificadores, constantes inteiras,
 * operadores e delimitadores, e descarta espaços e comentários (de linha e
 * de bloco). Cada token leva sua posição (linha e coluna) em yylloc.
 *
 * Erros léxicos são relatados aqui mesmo, com uma mensagem própria, e o
 * token ERRO_LEXICO é devolvido ao parser, que se recupera no próximo ';'
 * sem imprimir uma segunda mensagem para o mesmo problema.
 */

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ast.h"
#include "minicomp.tab.h"
#include "lexico.h"
#include "erros.h"
#include "fonte.h"

static int linha = 1, coluna = 1;
static int silencioso = 0;
static YYLTYPE inicio_comentario;

/* ---- Contexto para as mensagens de erro -------------------------------- */

static Token historico[LEX_HISTORICO];
static int total_tokens = 0;

static Abertura *chaves = NULL, *parenteses = NULL;
static int n_chaves = 0, cap_chaves = 0, n_parenteses = 0, cap_parenteses = 0;
static Abertura ultimo_fechado;
static int limpar_parenteses = 0;
static Suspeita suspeita;

static void empilhar(Abertura **v, int *n, int *cap, Abertura a)
{
    if (*n == *cap) {
        int novo = *cap ? *cap * 2 : 16;
        Abertura *p = realloc(*v, (size_t)novo * sizeof **v);
        if (!p) {
            fprintf(stderr, "minicomp: memória insuficiente\n");
            exit(3);
        }
        *v = p;
        *cap = novo;
    }
    (*v)[(*n)++] = a;
}

static void copiar_texto(char *dest, const char *s, int n)
{
    if (n >= LEX_TEXTO_MAX) {
        memcpy(dest, s, LEX_TEXTO_MAX - 4);
        strcpy(dest + LEX_TEXTO_MAX - 4, "...");
    } else {
        memcpy(dest, s, (size_t)n);
        dest[n] = '\0';
    }
}

/* Chamado para todo token entregue ao parser. */
static void registrar(int tipo)
{
    Token *t;
    Abertura a;
    int i;

    /* ';', '{' e '}' encerram qualquer parêntese: no MiniComp um '(' nunca
     * atravessa um comando. A limpeza fica para o token seguinte para que,
     * se o erro for justamente nesse ';', a pilha ainda mostre o '(' aberto. */
    if (limpar_parenteses) {
        n_parenteses = 0;
        limpar_parenteses = 0;
    }

    for (i = LEX_HISTORICO - 1; i > 0; --i)
        historico[i] = historico[i - 1];
    t = &historico[0];
    memset(t, 0, sizeof *t);
    t->tipo = tipo;
    copiar_texto(t->texto, yytext, (int)yyleng);
    t->linha = yylloc.first_line;
    t->coluna = yylloc.first_column;
    t->linha_fim = yylloc.last_line;
    t->coluna_fim = yylloc.last_column;
    t->largura = t->linha == t->linha_fim ? t->coluna_fim - t->coluna + 1 : 1;
    ++total_tokens;

    memset(&a, 0, sizeof a);
    a.linha = t->linha;
    a.coluna = t->coluna;
    a.recuo = fonte_recuo(t->linha, NULL);

    switch (tipo) {
    case '(': {
        const Token *ant = &historico[1], *ant2 = &historico[2];
        if (ant->tipo == ID) {
            /* "int nome(" fora de qualquer bloco começa uma função */
            a.dono = (n_chaves == 0 && ant2->tipo == INT) ? DONO_FUNCAO : DONO_CHAMADA;
            strcpy(a.nome, ant->texto);
        } else if (ant->tipo == IF) {
            a.dono = DONO_IF;
        } else if (ant->tipo == WHILE) {
            a.dono = DONO_WHILE;
        } else if (ant->tipo == PRINT) {
            a.dono = DONO_PRINT;
        }
        empilhar(&parenteses, &n_parenteses, &cap_parenteses, a);
        break;
    }
    case ')':
        if (n_parenteses > 0)
            ultimo_fechado = parenteses[--n_parenteses];
        else
            t->sem_par = 1;
        break;
    case '{':
        if (historico[1].tipo == ')') {
            a.dono = ultimo_fechado.dono == DONO_CHAMADA ? DONO_NENHUM : ultimo_fechado.dono;
            strcpy(a.nome, ultimo_fechado.nome);
        } else if (historico[1].tipo == ELSE) {
            a.dono = DONO_ELSE;
        }
        empilhar(&chaves, &n_chaves, &cap_chaves, a);
        limpar_parenteses = 1;
        break;
    case '}':
        if (n_chaves > 0) {
            Abertura aberto = chaves[--n_chaves];
            int brancos, recuo = fonte_recuo(t->linha, &brancos);
            /* Só vale quando o '}' é o primeiro caractere visível da linha. */
            if (!suspeita.existe && t->coluna == brancos + 1 && recuo < aberto.recuo) {
                suspeita.existe = 1;
                suspeita.aberto = aberto;
                suspeita.linha_fecha = t->linha;
                suspeita.coluna_fecha = t->coluna;
                for (i = n_chaves - 1; i >= 0; --i)
                    if (chaves[i].recuo == recuo) {
                        suspeita.tem_alvo = 1;
                        suspeita.alvo = chaves[i];
                        break;
                    }
            }
        } else {
            t->sem_par = 1;
        }
        limpar_parenteses = 1;
        break;
    case ';':
        limpar_parenteses = 1;
        break;
    }
}

#define TOKEN(t) do { registrar(t); return (t); } while (0)

static void avancar(const char *s, int n)
{
    int i;
    yylloc.first_line = yylloc.last_line = linha;
    yylloc.first_column = yylloc.last_column = coluna;
    for (i = 0; i < n; ++i) {
        if (((unsigned char)s[i] & 0xC0) == 0x80)
            continue; /* continuação de caractere UTF-8 */
        yylloc.last_line = linha;
        yylloc.last_column = coluna;
        if (s[i] == '\n') {
            ++linha;
            coluna = 1;
        } else {
            ++coluna;
        }
    }
}

#define YY_USER_ACTION avancar(yytext, (int)yyleng);

static int erro_lexico(const char *msg, const char *dica)
{
    if (!silencioso)
        erros_lexico(yylloc, msg, dica);
    TOKEN(ERRO_LEXICO);
}

static char msg[512];
%}

%option noyywrap nounput noinput never-interactive 8bit
%x COMENTARIO

DIGITO      [0-9]
LETRA       [A-Za-z_]
 /* bytes de um caractere UTF-8 com mais de um byte (letras acentuadas etc.) */
UTF8        [\xC2-\xF4][\x80-\xBF]+

%%

[ \t\r\f\v]+                ;
\n                          ;

"//"[^\n]*                  ;
"/*"                        { inicio_comentario = yylloc; BEGIN(COMENTARIO); }
<COMENTARIO>"*/"            { BEGIN(INITIAL); }
<COMENTARIO>[^*\n]+         ;
<COMENTARIO>"*"             ;
<COMENTARIO>\n              ;
<COMENTARIO><<EOF>>         {
                                BEGIN(INITIAL);
                                yylloc = inicio_comentario;
                                yylloc.last_column = yylloc.first_column + 1;
                                snprintf(msg, sizeof msg,
                                         "comentário de bloco aberto na linha %d não foi fechado com '*/'",
                                         inicio_comentario.first_line);
                                return erro_lexico(msg, "feche o comentário com '*/' antes do fim do arquivo");
                            }

"int"                       TOKEN(INT);
"if"                        TOKEN(IF);
"else"                      TOKEN(ELSE);
"while"                     TOKEN(WHILE);
"return"                    TOKEN(RETURN);
"print"                     TOKEN(PRINT);

{LETRA}({LETRA}|{DIGITO})*  { yylval.txt = arena_texto(yytext, (int)yyleng); TOKEN(ID); }

{DIGITO}+                   {
                                /* O valor não é usado (não há execução), mas uma
                                 * constante que não cabe num int merece um aviso. */
                                const char *p = yytext;
                                while (*p == '0' && p[1])
                                    ++p;
                                if (!silencioso && (strlen(p) > 10 || (strlen(p) == 10 && strcmp(p, "2147483647") > 0))) {
                                    snprintf(msg, sizeof msg,
                                             "a constante %s é maior que o maior valor de int (2147483647)", yytext);
                                    erros_aviso(yylloc, msg);
                                }
                                yylval.txt = arena_texto(yytext, (int)yyleng);
                                TOKEN(NUM);
                            }
{DIGITO}+({LETRA}|{DIGITO}|{UTF8})+ {
                                snprintf(msg, sizeof msg, "número malformado '%s'", yytext);
                                return erro_lexico(msg, "um identificador não pode começar com dígito, "
                                                        "e constantes são apenas inteiros decimais");
                            }

"=="                        TOKEN(EQ);
"!="                        TOKEN(NE);
"<="                        TOKEN(LE);
">="                        TOKEN(GE);
"&&"                        TOKEN(AND);
"||"                        TOKEN(OR);

"+"|"-"|"*"|"/"|"%"         TOKEN(yytext[0]);
"<"|">"|"="|"!"             TOKEN(yytext[0]);
"("|")"|"{"|"}"|";"|","     TOKEN(yytext[0]);

 /* Operadores do C que o MiniComp não tem. Pela regra do maior casamento
  * (a mesma do C), "x++" é um "++", e não dois "+". */
"++"|"--"                   {
                                snprintf(msg, sizeof msg, "o operador '%s' não existe no MiniComp", yytext);
                                return erro_lexico(msg, yytext[0] == '+' ? "use a atribuição 'x = x + 1;'"
                                                                         : "use a atribuição 'x = x - 1;'");
                            }
"+="|"-="|"*="|"/="|"%="    {
                                static char dica[128];
                                snprintf(msg, sizeof msg, "o operador '%s' não existe no MiniComp", yytext);
                                snprintf(dica, sizeof dica, "escreva a atribuição completa: 'x = x %c y;'", yytext[0]);
                                return erro_lexico(msg, dica);
                            }
"&"                         { return erro_lexico("o operador '&' não existe no MiniComp", "o E lógico é '&&'"); }
"|"                         { return erro_lexico("o operador '|' não existe no MiniComp", "o OU lógico é '||'"); }
"["|"]"                     { return erro_lexico("o MiniComp não tem vetores: '[' e ']' não fazem parte da linguagem", NULL); }
\"[^"\n]*\"?                {
                                return erro_lexico("o MiniComp não tem strings",
                                                   "print recebe uma expressão inteira, como em print(x + 1)");
                            }
\'[^'\n]*\'?                { return erro_lexico("o MiniComp não tem caracteres nem strings", NULL); }

 /* Palavra com letras acentuadas: só vence a regra de ID quando é mais longa,
  * ou seja, quando tem algum caractere fora do ASCII. Um erro só para ela. */
({LETRA}|{UTF8})({LETRA}|{DIGITO}|{UTF8})* {
                                if (yytext[0] & 0x80 && fonte_largura_utf8(yytext, (int)yyleng) == 1)
                                    snprintf(msg, sizeof msg, "caractere inválido '%s'", yytext);
                                else
                                    snprintf(msg, sizeof msg, "identificador inválido '%s'", yytext);
                                return erro_lexico(msg, "identificadores só podem ter letras sem acento, dígitos e '_'");
                            }
.                           {
                                if ((unsigned char)yytext[0] < 32 || (unsigned char)yytext[0] >= 127)
                                    snprintf(msg, sizeof msg, "caractere inválido (código %u)", (unsigned char)yytext[0]);
                                else
                                    snprintf(msg, sizeof msg, "caractere inválido '%s'", yytext);
                                return erro_lexico(msg, NULL);
                            }

<<EOF>>                     {
                                /* O fim do arquivo é posicionado logo depois do
                                 * último token, onde o parser sentiu falta de algo. */
                                const Token *ult = &historico[0];
                                if (total_tokens > 0) {
                                    yylloc.first_line = yylloc.last_line = ult->linha_fim;
                                    yylloc.first_column = yylloc.last_column = ult->coluna_fim + 1;
                                } else {
                                    yylloc.first_line = yylloc.last_line = 1;
                                    yylloc.first_column = yylloc.last_column = 1;
                                }
                                {
                                    Token *t;
                                    int i;
                                    for (i = LEX_HISTORICO - 1; i > 0; --i)
                                        historico[i] = historico[i - 1];
                                    t = &historico[0];
                                    memset(t, 0, sizeof *t);
                                    strcpy(t->texto, "fim do arquivo");
                                    t->linha = t->linha_fim = yylloc.first_line;
                                    t->coluna = t->coluna_fim = yylloc.first_column;
                                    t->largura = 1;
                                }
                                return 0;
                            }

%%

void lex_iniciar(const char *texto, int tamanho)
{
    linha = 1;
    coluna = 1;
    total_tokens = 0;
    n_chaves = n_parenteses = 0;
    limpar_parenteses = 0;
    memset(historico, 0, sizeof historico);
    memset(&suspeita, 0, sizeof suspeita);
    memset(&ultimo_fechado, 0, sizeof ultimo_fechado);
    BEGIN(INITIAL);
    yy_scan_bytes(texto, tamanho);
}

void lex_finalizar(void)
{
    yylex_destroy();
    free(chaves);
    free(parenteses);
    chaves = parenteses = NULL;
    cap_chaves = cap_parenteses = 0;
}

void lex_silenciar(int sim) { silencioso = sim; }

const Token *lex_token(int recuo)
{
    if (recuo < 0 || recuo >= LEX_HISTORICO)
        recuo = LEX_HISTORICO - 1;
    return &historico[recuo];
}

int lex_total_tokens(void) { return total_tokens; }

int lex_chaves(const Abertura **v)
{
    *v = chaves;
    return n_chaves;
}

int lex_parenteses(const Abertura **v)
{
    *v = parenteses;
    /* Depois de um ';', '{' ou '}' a limpeza ainda pendente já vale para o
     * fim do arquivo, que não passa por registrar(). */
    return limpar_parenteses && historico[0].tipo == 0 ? 0 : n_parenteses;
}

const Abertura *lex_ultimo_fechado(void) { return &ultimo_fechado; }
const Suspeita *lex_suspeita(void) { return &suspeita; }

const char *lex_nome_token(int tipo)
{
    switch (tipo) {
    case 0:           return "FIM";
    case INT:         return "INT";
    case IF:          return "IF";
    case ELSE:        return "ELSE";
    case WHILE:       return "WHILE";
    case RETURN:      return "RETURN";
    case PRINT:       return "PRINT";
    case ID:          return "ID";
    case NUM:         return "NUM";
    case EQ:          return "EQ";
    case NE:          return "NE";
    case LE:          return "LE";
    case GE:          return "GE";
    case AND:         return "AND";
    case OR:          return "OR";
    case ERRO_LEXICO: return "ERRO_LEXICO";
    case '+':         return "MAIS";
    case '-':         return "MENOS";
    case '*':         return "VEZES";
    case '/':         return "DIVIDE";
    case '%':         return "RESTO";
    case '<':         return "LT";
    case '>':         return "GT";
    case '=':         return "ATRIB";
    case '!':         return "NOT";
    case '(':         return "ABRE_PAR";
    case ')':         return "FECHA_PAR";
    case '{':         return "ABRE_CHAVE";
    case '}':         return "FECHA_CHAVE";
    case ';':         return "PONTO_VIRGULA";
    case ',':         return "VIRGULA";
    default:          return "?";
    }
}
