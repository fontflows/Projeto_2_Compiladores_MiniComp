/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Desafio adicional: analisador sintático de fórmulas e reações químicas.
 *
 * Cada linha é analisada de forma independente: uma fórmula (H2O, K4[Fe(CN)6],
 * SO4^2-, CuSO4·5H2O) ou uma equação (CH4 + 2O2 -> CO2 + 2H2O). Um erro numa
 * linha é relatado e a análise continua na linha seguinte.
 *
 * O valor semântico de cada fórmula é a sua composição (átomos de cada
 * elemento e carga). Com ela, além de validar a sintaxe, o programa mostra a
 * composição das fórmulas e diz se cada equação está balanceada.
 */

%code requires {
#include "quimica.h"
}

%code provides {
int yylex(void);
void yyerror(const char *msg);
}

%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "fonte.h"
#include "quimica.h"

#ifdef _WIN32
#include <fcntl.h>
#include <io.h>
__declspec(dllimport) int __stdcall SetConsoleOutputCP(unsigned int pagina);
#endif

static int linhas_validas = 0, linhas_erro = 0;
static int linha_ultimo_erro = 0, linha_cabecalho = 0;

static Composicao *comp_nova(void);
static Composicao *comp_elemento(int z);
static Composicao *comp_somar(Composicao *a, Composicao *b, long long fator);
static Composicao *comp_multiplicar(Composicao *a, long long fator);
static void relatar_composto(const Composicao *c, int coeficiente, int linha);
static void relatar_reacao(const Composicao *r, const Composicao *p, int reversivel, int linha);
%}

%define parse.error custom
%define parse.lac full
%expect 0

%union {
    int num;
    Composicao *comp;
}

%token <num> ELEMENTO INDICE COEF CARGA ELETRON FIM_LINHA
%token SETA SETA_REV ESTADO PONTO ERRO_LEXICO

%type <comp> lado composto especie molecula formula unidade
%type <num> indice carga seta

/* Composições descartadas durante a recuperação de erros são liberadas. */
%destructor { free($$); } <comp>

%%

entrada
    : %empty
    | entrada linha
    ;

linha
    : FIM_LINHA                                 /* linha vazia ou só comentário */
    | composto FIM_LINHA                        { relatar_composto($1, $1->especies, $2); free($1); }
    | lado seta lado FIM_LINHA                  { relatar_reacao($1, $3, $2, $4); free($1); free($3); }
    /* Recuperação: o erro descarta o resto da linha; a próxima é analisada
     * normalmente (yyerrok libera o relato de erros na mesma hora). */
    | error FIM_LINHA                           { yyerrok; }
    ;

seta
    : SETA                                      { $$ = 0; }
    | SETA_REV                                  { $$ = 1; }
    ;

/* Um lado da equação: compostos separados por '+'. */
lado
    : composto                                  { $$ = $1; $$->especies = 1; }
    | lado '+' composto                         { $$ = comp_somar($1, $3, 1); $$->especies++; free($3); }
    ;

/* Composto com coeficiente opcional. O campo especies guarda o coeficiente
 * até o composto entrar num lado. */
composto
    : especie                                   { $$ = $1; $$->especies = 1; }
    | COEF especie                              { $$ = comp_multiplicar($2, $1); $$->especies = $1; }
    ;

especie
    : molecula carga estado                     { $$ = $1; $$->carga = $2; }
    | ELETRON estado                            { $$ = comp_nova(); $$->carga = $1; }
    ;

carga
    : %empty                                    { $$ = 0; }
    | CARGA                                     { $$ = $1; }
    ;

estado
    : %empty
    | ESTADO
    ;

/* Hidratos: CuSO4·5H2O. */
molecula
    : formula
    | molecula PONTO formula                    { $$ = comp_somar($1, $3, 1); free($3); }
    | molecula PONTO COEF formula               { $$ = comp_somar($1, $4, $3); free($4); }
    ;

/* A recursão de unidade em formula é o que permite grupos aninhados como
 * K4[Fe(CN)6], do mesmo jeito que parênteses em expressões. */
formula
    : unidade
    | formula unidade                           { $$ = comp_somar($1, $2, 1); free($2); }
    ;

unidade
    : ELEMENTO indice                           { $$ = comp_multiplicar(comp_elemento($1), $2); }
    | '(' formula ')' indice                    { $$ = comp_multiplicar($2, $4); }
    | '[' formula ']' indice                    { $$ = comp_multiplicar($2, $4); }
    ;

indice
    : %empty                                    { $$ = 1; }
    | INDICE                                    { $$ = $1; }
    ;

%%

/* ---- Composições -------------------------------------------------------- */

static Composicao *comp_nova(void)
{
    Composicao *c = calloc(1, sizeof *c);
    if (!c) {
        fprintf(stderr, "quimica: memória insuficiente\n");
        exit(3);
    }
    return c;
}

static Composicao *comp_elemento(int z)
{
    Composicao *c = comp_nova();
    c->atomos[z] = 1;
    c->ordem[c->n_ordem++] = z;
    return c;
}

/* Contas que saturam em vez de estourar: com grupos aninhados os índices se
 * multiplicam, e (((H999999)999999)999999)... passaria de qualquer inteiro. */
#define LIMITE 1000000000000000000LL

static long long mult(long long a, long long b)
{
    long long sa = a < 0 ? -1 : 1, sb = b < 0 ? -1 : 1;
    long long ma = a * sa, mb = b * sb;
    if (ma != 0 && mb > LIMITE / ma)
        return LIMITE * sa * sb;
    return a * b;
}

static long long soma(long long a, long long b)
{
    long long r = a + b; /* |a|, |b| <= LIMITE, então não estoura */
    return r > LIMITE ? LIMITE : (r < -LIMITE ? -LIMITE : r);
}

/* a += b * fator; devolve a. */
static Composicao *comp_somar(Composicao *a, Composicao *b, long long fator)
{
    int i;
    for (i = 0; i < b->n_ordem; ++i) {
        int z = b->ordem[i];
        if (a->atomos[z] == 0)
            a->ordem[a->n_ordem++] = z;
        a->atomos[z] = soma(a->atomos[z], mult(b->atomos[z], fator));
    }
    a->carga = soma(a->carga, mult(b->carga, fator));
    return a;
}

static Composicao *comp_multiplicar(Composicao *a, long long fator)
{
    int i;
    for (i = 0; i < a->n_ordem; ++i)
        a->atomos[a->ordem[i]] = mult(a->atomos[a->ordem[i]], fator);
    a->carga = mult(a->carga, fator);
    return a;
}

/* "H 2, O 1" */
static void imprimir_composicao(const Composicao *c)
{
    int i;
    for (i = 0; i < c->n_ordem; ++i)
        printf("%s%s: %lld", i ? ", " : "", qlex_simbolo(c->ordem[i]), c->atomos[c->ordem[i]]);
}

static long long total_atomos(const Composicao *c)
{
    long long t = 0;
    int i;
    for (i = 0; i < c->n_ordem; ++i)
        t = soma(t, c->atomos[c->ordem[i]]);
    return t;
}

/* ---- Saída -------------------------------------------------------------- */

static void cabecalho(int linha)
{
    int tam;
    const char *s;
    if (linha == linha_cabecalho)
        return;
    linha_cabecalho = linha;
    s = fonte_linha(linha, &tam);
    while (tam > 0 && (s[tam - 1] == ' ' || s[tam - 1] == '\t'))
        --tam;
    printf("linha %d: %.*s\n", linha, tam, s);
}

static void relatar_composto(const Composicao *c, int coeficiente, int linha)
{
    ++linhas_validas;
    cabecalho(linha);
    if (c->n_ordem == 0) {
        printf("  elétron válido, carga %+lld\n", c->carga);
        return;
    }
    printf("  %s válid%s", c->carga ? "íon" : "fórmula", c->carga ? "o" : "a");
    if (coeficiente > 1)
        printf(" (coeficiente %d)", coeficiente);
    printf(": ");
    imprimir_composicao(c);
    printf(" (%lld %s)", total_atomos(c), total_atomos(c) == 1 ? "átomo" : "átomos");
    if (c->carga)
        printf(", carga %+lld", c->carga);
    printf("\n");
}

static void relatar_reacao(const Composicao *r, const Composicao *p, int reversivel, int linha)
{
    int i, balanceada = 1, primeiro = 1;
    Composicao todos;

    ++linhas_validas;
    cabecalho(linha);
    printf("  reação %sválida: %d %s → %d %s; ", reversivel ? "reversível " : "",
           r->especies, r->especies == 1 ? "reagente" : "reagentes",
           p->especies, p->especies == 1 ? "produto" : "produtos");

    /* Une a lista de elementos dos dois lados, na ordem em que aparecem. */
    memset(&todos, 0, sizeof todos);
    for (i = 0; i < r->n_ordem; ++i)
        todos.ordem[todos.n_ordem++] = r->ordem[i];
    for (i = 0; i < p->n_ordem; ++i)
        if (r->atomos[p->ordem[i]] == 0)
            todos.ordem[todos.n_ordem++] = p->ordem[i];

    for (i = 0; i < todos.n_ordem; ++i)
        if (r->atomos[todos.ordem[i]] != p->atomos[todos.ordem[i]])
            balanceada = 0;
    if (r->carga != p->carga)
        balanceada = 0;

    if (balanceada) {
        printf("balanceada (");
        imprimir_composicao(r);
        if (r->carga)
            printf(", carga %+lld", r->carga);
        printf(")\n");
        return;
    }
    printf("NÃO balanceada (");
    for (i = 0; i < todos.n_ordem; ++i) {
        int z = todos.ordem[i];
        if (r->atomos[z] == p->atomos[z])
            continue;
        printf("%s%s: %lld → %lld", primeiro ? "" : ", ", qlex_simbolo(z), r->atomos[z], p->atomos[z]);
        primeiro = 0;
    }
    if (r->carga != p->carga)
        printf("%scarga: %+lld → %+lld", primeiro ? "" : ", ", r->carga, p->carga);
    printf(")\n");
}

/* Um erro por linha: o primeiro é o que importa, o resto da linha é
 * descartado pela recuperação. */
static int pode_relatar(int linha)
{
    if (linha == linha_ultimo_erro)
        return 0;
    linha_ultimo_erro = linha;
    ++linhas_erro;
    cabecalho(linha);
    return 1;
}

static void trecho(int linha, int coluna, int largura, int coluna_extra, const char *rotulo)
{
    Marca p, s;
    memset(&s, 0, sizeof s);
    p.linha = linha;
    p.coluna = coluna;
    p.largura = largura;
    p.rotulo = NULL;
    if (coluna_extra) {
        s.linha = linha;
        s.coluna = coluna_extra;
        s.largura = 1;
        s.rotulo = rotulo;
    }
    fonte_trecho(stdout, p, s);
}

void q_erro_lexico(int linha, int coluna, int largura, const char *mensagem, const char *dica)
{
    if (!pode_relatar(linha))
        return;
    printf("  Erro léxico na coluna %d: %s.\n", coluna, mensagem);
    if (dica)
        printf("  Dica: %s.\n", dica);
    trecho(linha, coluna, largura, 0, NULL);
}

/* ---- Erros sintáticos --------------------------------------------------- */

static const char *descrever(const QToken *t)
{
    static char buf[QLEX_TEXTO_MAX + 32];
    switch (t->tipo) {
    case FIM_LINHA: return "fim da linha";
    case ELEMENTO:  snprintf(buf, sizeof buf, "elemento '%s'", t->texto); break;
    case INDICE:    snprintf(buf, sizeof buf, "índice '%s'", t->texto); break;
    case COEF:      snprintf(buf, sizeof buf, "número '%s'", t->texto); break;
    case CARGA:     snprintf(buf, sizeof buf, "carga '%s'", t->texto); break;
    case ESTADO:    snprintf(buf, sizeof buf, "estado '%s'", t->texto); break;
    case ELETRON:   return "elétron 'e^-'";
    case SETA:
    case SETA_REV:  snprintf(buf, sizeof buf, "seta '%s'", t->texto); break;
    default:        snprintf(buf, sizeof buf, "'%s'", t->texto); break;
    }
    return buf;
}

static int esperado(const int *esp, int n, int t)
{
    int i;
    for (i = 0; i < n; ++i)
        if (esp[i] == t)
            return 1;
    return 0;
}

static void erro_sintatico(const int *esp, int n)
{
    const QToken *la = qlex_token(0), *ant = qlex_token(1), *ant2 = qlex_token(2);
    const QAbertura *ab;
    int n_ab = qlex_aberturas(&ab);
    int a = ant->tipo;
    int col_extra = 0;
    const char *rotulo = NULL;
    char dica[256] = "";

    if (la->tipo == ERRO_LEXICO)
        return;
    if (!pode_relatar(la->linha))
        return;
    (void)ant2;

    switch (la->tipo) {
    case ')':
    case ']':
        if (la->sem_par == 1)
            snprintf(dica, sizeof dica, "'%c' sem '%c' correspondente", la->tipo, la->tipo == ')' ? '(' : '[');
        else if (la->sem_par == 2 && n_ab > 0) {
            snprintf(dica, sizeof dica, "o '%c' aberto na coluna %d deve ser fechado com '%c'",
                     ab[n_ab - 1].tipo, ab[n_ab - 1].coluna, ab[n_ab - 1].tipo == '(' ? ')' : ']');
            col_extra = ab[n_ab - 1].coluna;
            rotulo = "aberto aqui";
        } else if (a == '(' || a == '[')
            snprintf(dica, sizeof dica, "grupo vazio: falta uma fórmula entre '%c' e '%c'", a, la->tipo);
        else if (a == COEF)
            snprintf(dica, sizeof dica, "o número dentro do grupo deve vir depois de um elemento");
        break;
    case FIM_LINHA:
        if (n_ab > 0) {
            snprintf(dica, sizeof dica, "o '%c' aberto na coluna %d não foi fechado", ab[n_ab - 1].tipo, ab[n_ab - 1].coluna);
            col_extra = ab[n_ab - 1].coluna;
            rotulo = "aberto aqui";
        } else if (a == '+')
            snprintf(dica, sizeof dica, "falta um composto depois de '+'");
        else if (a == SETA || a == SETA_REV)
            snprintf(dica, sizeof dica, "faltam os produtos depois da seta");
        else if (a == COEF)
            snprintf(dica, sizeof dica, "coeficiente sem fórmula");
        else if (a == PONTO)
            snprintf(dica, sizeof dica, "falta a outra parte do hidrato depois de '%s', como em CuSO4·5H2O", ant->texto);
        else if (esperado(esp, n, SETA))
            snprintf(dica, sizeof dica, "falta a seta '->' entre os reagentes e os produtos");
        break;
    case SETA:
    case SETA_REV:
        if (qlex_setas_na_linha() > 1)
            snprintf(dica, sizeof dica, "a equação tem mais de uma seta");
        else if (a == -1)
            snprintf(dica, sizeof dica, "faltam os reagentes antes da seta");
        else if (a == '+')
            snprintf(dica, sizeof dica, "falta um composto entre '+' e a seta");
        else if (a == COEF)
            snprintf(dica, sizeof dica, "coeficiente sem fórmula antes da seta");
        break;
    case '+':
        if (a == '+')
            snprintf(dica, sizeof dica, "'+' repetido: falta um composto entre os dois '+'");
        else if (a == -1)
            snprintf(dica, sizeof dica, "falta um composto antes de '+'");
        else if (a == SETA || a == SETA_REV)
            snprintf(dica, sizeof dica, "falta um composto entre a seta e '+'");
        else if (a == COEF)
            snprintf(dica, sizeof dica, "coeficiente sem fórmula antes de '+'");
        else if (n_ab > 0) {
            snprintf(dica, sizeof dica, "o '%c' aberto na coluna %d não foi fechado antes do '+'", ab[n_ab - 1].tipo, ab[n_ab - 1].coluna);
            col_extra = ab[n_ab - 1].coluna;
            rotulo = "aberto aqui";
        } else if (a == CARGA)
            snprintf(dica, sizeof dica, "para separar uma carga de outro composto, deixe um espaço: Na^+ + Cl^-");
        break;
    case COEF:
        if (a == '(' || a == '[')
            snprintf(dica, sizeof dica, "número logo depois de '%c': o índice vem depois do elemento ou do grupo, como em (OH)2", a);
        else if (a == ELEMENTO || a == INDICE || a == ')' || a == ']' || a == CARGA || a == ESTADO)
            snprintf(dica, sizeof dica, "número solto depois da fórmula: o índice vem colado ao elemento (H2O) "
                                         "e o coeficiente vem antes do composto (2H2O)");
        else if (a == COEF)
            snprintf(dica, sizeof dica, "dois números seguidos");
        break;
    case CARGA:
        snprintf(dica, sizeof dica, "a carga deve vir colada ao fim de uma fórmula, como em SO4^2-");
        break;
    case ESTADO:
        snprintf(dica, sizeof dica, "o estado físico vem no fim do composto, como em NaCl(aq)");
        break;
    case ELEMENTO:
    case '(':
    case '[':
        if (a == CARGA)
            snprintf(dica, sizeof dica, "a carga deve ser a última coisa do composto, como em SO4^2-");
        else if (a == ESTADO)
            snprintf(dica, sizeof dica, "o estado físico deve ser a última coisa do composto, como em NaCl(aq)");
        break;
    case PONTO:
        snprintf(dica, sizeof dica, "'%s' liga as partes de um hidrato e deve vir entre duas fórmulas, como em CuSO4·5H2O", la->texto);
        break;
    }

    printf("  Erro sintático na coluna %d: token inesperado: %s.\n", la->coluna, descrever(la));
    if (dica[0])
        printf("  Dica: %s.\n", dica);
    trecho(la->linha, la->coluna, la->tipo == FIM_LINHA ? 1 : la->largura, col_extra, rotulo);
}

static int token_do_simbolo(yysymbol_kind_t s)
{
    static const char simples[] = "+()[]";
    static const int nomeados[] = { ELEMENTO, INDICE, COEF, CARGA, ELETRON, FIM_LINHA,
                                    SETA, SETA_REV, ESTADO, PONTO, ERRO_LEXICO };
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
    erro_sintatico(tokens, n);
    return 0;
}

void yyerror(const char *msg)
{
    fprintf(stderr, "quimica: %s\n", msg);
}

/* ---- Programa principal ------------------------------------------------- */

static const char *const USO =
    "Uso: quimica [arquivo ...]\n"
    "     quimica -e \"2H2 + O2 -> 2H2O\" [-e ...]\n"
    "\n"
    "Analisa fórmulas e equações químicas, uma por linha. Para cada linha diz se\n"
    "ela está correta; para fórmulas mostra a composição e para equações diz se\n"
    "estão balanceadas. Linhas vazias e comentários (#) são ignorados.\n"
    "Sem arquivos (ou com \"-\"), lê da entrada padrão.\n"
    "\n"
    "Notação aceita:\n"
    "  H2O  Ca(OH)2  K4[Fe(CN)6]      fórmulas, com grupos ( ) e [ ] aninhados\n"
    "  2H2O                           coeficiente antes do composto\n"
    "  SO4^2-  Fe^3+  Na^+  e^-       íons (carga depois de ^) e elétron\n"
    "  NaCl(aq)  H2O(l)  CO2(g)       estado físico: (s), (l), (g), (aq)\n"
    "  CuSO4·5H2O  CuSO4.5H2O         hidratos ('·', '.' ou '*')\n"
    "  ->  →  <->  <=>  ⇌             seta e seta de reação reversível\n"
    "\n"
    "Código de saída: 0 se todas as linhas estão corretas, 1 se alguma tem erro\n"
    "(ou um arquivo não pôde ser lido) e 2 em caso de opção inválida.\n";

static int analisar(void)
{
    linhas_validas = linhas_erro = 0;
    linha_ultimo_erro = linha_cabecalho = 0;
    qlex_iniciar(fonte_texto(), (int)fonte_tamanho());
    yyparse();
    qlex_finalizar();
    printf("Resumo: %d %s, %d com erro.\n", linhas_validas,
           linhas_validas == 1 ? "linha válida" : "linhas válidas", linhas_erro);
    fflush(stdout);
    return linhas_erro == 0;
}

int main(int argc, char **argv)
{
    int i, ok = 1, primeiro = 1, algum = 0;

#ifdef _WIN32
    SetConsoleOutputCP(65001);
    _setmode(_fileno(stdout), _O_BINARY);
    _setmode(_fileno(stderr), _O_BINARY);
    _setmode(_fileno(stdin), _O_BINARY);
#endif

    for (i = 1; i < argc; ++i) {
        const char *a = argv[i];
        if (strcmp(a, "-h") == 0 || strcmp(a, "--help") == 0) {
            fputs(USO, stdout);
            return 0;
        }
        if (a[0] == '-' && a[1] != '\0' && strcmp(a, "-e") != 0) {
            fprintf(stderr, "quimica: opção desconhecida '%s'\n\n%s", a, USO);
            return 2;
        }
        if (strcmp(a, "-e") == 0 && i + 1 >= argc) {
            fprintf(stderr, "quimica: falta o texto depois de -e\n");
            return 2;
        }
    }

    for (i = 1; i < argc; ++i) {
        int carregado;
        algum = 1;
        if (strcmp(argv[i], "-e") == 0) {
            ++i;
            carregado = fonte_usar_texto("(linha de comando)", argv[i]);
        } else {
            carregado = fonte_carregar(argv[i]);
        }
        if (!primeiro)
            printf("\n");
        primeiro = 0;
        if (carregado != 0) {
            fflush(stdout);
            fprintf(stderr, "quimica: não foi possível ler o arquivo '%s'\n", argv[i]);
            ok = 0;
            continue;
        }
        printf("Arquivo: %s\n", fonte_nome());
        if (!analisar())
            ok = 0;
        fonte_liberar();
    }
    if (!algum) {
        if (fonte_carregar("-") != 0)
            return 1;
        printf("Arquivo: %s\n", fonte_nome());
        ok = analisar();
        fonte_liberar();
    }
    return ok ? 0 : 1;
}
