/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Mensagens de erro. O parser informa só o conjunto de tokens esperados (o
 * Bison o calcula com LAC, então ele é exato); o resto vem do contexto que
 * o lexer guardou (lexico.h). As dicas são heurísticas: cada regra olha o
 * token inesperado, os anteriores e os parênteses e chaves ainda abertos.
 * A primeira regra que se aplica vence; se nenhuma se aplica, a mensagem
 * fica só com o token inesperado e a lista do que era esperado.
 */
#include "erros.h"

#include <stdarg.h>
#include <stdio.h>
#include <string.h>

#include "fonte.h"
#include "lexico.h"

static int num_erros = 0;
static int num_avisos = 0;
static int linha_ultimo_erro = 0;

void erros_reiniciar(void)
{
    num_erros = 0;
    num_avisos = 0;
    linha_ultimo_erro = 0;
}

int erros_total(void) { return num_erros; }
int erros_avisos(void) { return num_avisos; }

/* Erros vão para a saída de erro; o stdout é esvaziado antes para que a
 * ordem fique certa quando as duas saídas vão para o mesmo lugar.
 *
 * Só um erro por linha é relatado: um segundo erro na mesma linha quase
 * sempre é consequência do primeiro (por exemplo, "int v[10];" daria um
 * erro para '[' e outro para ']'). */
static int pode_relatar(int linha)
{
    if (linha == linha_ultimo_erro)
        return 0;
    linha_ultimo_erro = linha;
    fflush(stdout);
    ++num_erros;
    if (num_erros == ERROS_MAXIMO + 1)
        fprintf(stderr, "Muitos erros; os demais não serão mostrados.\n\n");
    return num_erros <= ERROS_MAXIMO;
}

static Marca marca_de(YYLTYPE l)
{
    Marca m;
    m.linha = l.first_line;
    m.coluna = l.first_column;
    m.largura = l.first_line == l.last_line ? l.last_column - l.first_column + 1 : 1;
    m.rotulo = NULL;
    return m;
}

static const Marca SEM_MARCA = { 0, 0, 0, NULL };

void erros_lexico(YYLTYPE local, const char *mensagem, const char *dica)
{
    if (!pode_relatar(local.first_line))
        return;
    fprintf(stderr, "Erro léxico na linha %d, coluna %d:\n", local.first_line, local.first_column);
    fprintf(stderr, "  %c%s.\n", mensagem[0] >= 'a' && mensagem[0] <= 'z' ? mensagem[0] - 32 : mensagem[0], mensagem + 1);
    if (dica)
        fprintf(stderr, "  Dica: %s.\n", dica);
    fonte_trecho(stderr, marca_de(local), SEM_MARCA);
    fputc('\n', stderr);
}

void erros_aviso(YYLTYPE local, const char *mensagem)
{
    fflush(stdout);
    ++num_avisos;
    fprintf(stderr, "Aviso na linha %d, coluna %d:\n", local.first_line, local.first_column);
    fprintf(stderr, "  %c%s.\n", mensagem[0] >= 'a' && mensagem[0] <= 'z' ? mensagem[0] - 32 : mensagem[0], mensagem + 1);
    fonte_trecho(stderr, marca_de(local), SEM_MARCA);
    fputc('\n', stderr);
}

/* ---- Nomes dos tokens ---------------------------------------------------- */

static int eh_palavra(int t)
{
    return t == INT || t == IF || t == ELSE || t == WHILE || t == RETURN || t == PRINT;
}

static int eh_binario(int t)
{
    switch (t) {
    case '+': case '-': case '*': case '/': case '%': case '<': case '>':
    case EQ: case NE: case LE: case GE: case AND: case OR:
        return 1;
    }
    return 0;
}

/* Grafia do token no código-fonte. */
static const char *grafia(int t)
{
    static char c[2];
    switch (t) {
    case INT:    return "int";
    case IF:     return "if";
    case ELSE:   return "else";
    case WHILE:  return "while";
    case RETURN: return "return";
    case PRINT:  return "print";
    case EQ:     return "==";
    case NE:     return "!=";
    case LE:     return "<=";
    case GE:     return ">=";
    case AND:    return "&&";
    case OR:     return "||";
    }
    c[0] = (char)t;
    c[1] = '\0';
    return c;
}

/* "PRINT ('print')", "ID ('soma')", "';'", "fim do arquivo" */
static void descrever_token(char *buf, size_t n, const Token *t)
{
    if (t->tipo == 0)
        snprintf(buf, n, "fim do arquivo");
    else if (t->tipo == ID || t->tipo == NUM || eh_palavra(t->tipo))
        snprintf(buf, n, "%s ('%s')", lex_nome_token(t->tipo), t->texto);
    else
        snprintf(buf, n, "'%s'", t->texto);
}

/* Como o token aparece no meio de uma frase: "'10'", "o fim do arquivo". */
static const char *citar(const Token *t)
{
    static char buf[2][LEX_TEXTO_MAX + 4];
    static int qual = 0;
    qual = !qual;
    if (t->tipo == 0)
        return "o fim do arquivo";
    snprintf(buf[qual], sizeof buf[qual], "'%s'", t->texto);
    return buf[qual];
}

static const char *nome_esperado(int t)
{
    static char buf[16];
    switch (t) {
    case 0:   return "fim do arquivo";
    case ID:  return "um identificador";
    case NUM: return "um número";
    }
    snprintf(buf, sizeof buf, "'%s'", grafia(t));
    return buf;
}

/* ---- Conjunto de esperados ----------------------------------------------- */

#define MAX_TOKEN 512

typedef struct {
    unsigned char tem[MAX_TOKEN];
    int ordem[MAX_TOKEN];
    int n;
} Esperados;

static int E(const Esperados *e, int t) { return t >= 0 && t < MAX_TOKEN && e->tem[t]; }

static const int INICIO_COMANDO[] = { INT, ID, IF, WHILE, PRINT, RETURN, '{' };
static const int INICIO_EXPRESSAO[] = { ID, NUM, '(', '-', '!' };
static const int BINARIOS[] = { '+', '-', '*', '/', '%', '<', '>', EQ, NE, LE, GE, AND, OR };
#define TAM(v) ((int)(sizeof(v) / sizeof((v)[0])))

static int contem_todos(const Esperados *e, const int *v, int n)
{
    int i;
    for (i = 0; i < n; ++i)
        if (!E(e, v[i]))
            return 0;
    return 1;
}

static int espera_expressao(const Esperados *e) { return contem_todos(e, INICIO_EXPRESSAO, TAM(INICIO_EXPRESSAO)); }
static int espera_operador(const Esperados *e) { return contem_todos(e, BINARIOS, TAM(BINARIOS)); }
static int espera_comando(const Esperados *e) { return contem_todos(e, INICIO_COMANDO, TAM(INICIO_COMANDO)); }

/* Monta "';' ou um operador", agrupando conjuntos grandes em categorias. */
static void listar_esperados(char *buf, size_t n, const Esperados *e)
{
    char partes[64][32];
    unsigned char agrupado[MAX_TOKEN];
    int k = 0, i;
    int cmd = espera_comando(e), expr = espera_expressao(e), op = espera_operador(e);
    size_t pos = 0;

    memset(agrupado, 0, sizeof agrupado);
    for (i = 0; cmd && i < TAM(INICIO_COMANDO); ++i)
        agrupado[INICIO_COMANDO[i]] = 1;
    for (i = 0; expr && i < TAM(INICIO_EXPRESSAO); ++i)
        agrupado[INICIO_EXPRESSAO[i]] = 1;
    for (i = 0; op && i < TAM(BINARIOS); ++i)
        agrupado[BINARIOS[i]] = 1;

    for (i = 0; i < e->n && k < 60; ++i)
        if (!agrupado[e->ordem[i]] && e->ordem[i] != ERRO_LEXICO)
            snprintf(partes[k++], sizeof partes[0], "%s", nome_esperado(e->ordem[i]));
    if (cmd)
        snprintf(partes[k++], sizeof partes[0], "um comando");
    if (expr)
        snprintf(partes[k++], sizeof partes[0], "uma expressão");
    if (op)
        snprintf(partes[k++], sizeof partes[0], "um operador");

    buf[0] = '\0';
    for (i = 0; i < k; ++i) {
        const char *sep = i == 0 ? "" : (i == k - 1 ? " ou " : ", ");
        int w = snprintf(buf + pos, n - pos, "%s%s", sep, partes[i]);
        if (w < 0 || (size_t)w >= n - pos)
            break;
        pos += (size_t)w;
    }
}

/* ---- Contexto ------------------------------------------------------------ */

/* " do 'if'", " da função 'main'", " da chamada de 'soma'"... (com o espaço
 * inicial, para que o dono vazio não deixe dois espaços na frase). */
static const char *dono_de(const Abertura *a, int chave)
{
    static char buf[2][LEX_TEXTO_MAX + 48];
    static int qual = 0;
    qual = !qual;
    switch (a->dono) {
    case DONO_FUNCAO:
        snprintf(buf[qual], sizeof buf[qual], chave ? " da função '%s'" : " da lista de parâmetros de '%s'", a->nome);
        return buf[qual];
    case DONO_CHAMADA:
        snprintf(buf[qual], sizeof buf[qual], " da chamada de '%s'", a->nome);
        return buf[qual];
    case DONO_IF:    return " do 'if'";
    case DONO_WHILE: return " do 'while'";
    case DONO_ELSE:  return " do 'else'";
    case DONO_PRINT: return " do 'print'";
    default:         return "";
    }
}

/* Palavras de C que não existem no MiniComp (são lidas como identificadores). */
static const char *dica_palavra_c(const char *s)
{
    static const char *const tipos[] = { "void", "char", "float", "double", "long", "short",
                                         "unsigned", "signed", "bool", "const", "static", "struct" };
    int i;
    for (i = 0; i < TAM(tipos); ++i)
        if (strcmp(s, tipos[i]) == 0)
            return "o MiniComp só tem o tipo 'int': variáveis, parâmetros e retornos são todos int";
    if (strcmp(s, "for") == 0 || strcmp(s, "do") == 0)
        return "o MiniComp não tem 'for' nem 'do'; a única repetição é 'while (condição) { ... }'";
    if (strcmp(s, "switch") == 0 || strcmp(s, "case") == 0 || strcmp(s, "default") == 0)
        return "o MiniComp não tem 'switch'; use 'if' e 'else'";
    if (strcmp(s, "break") == 0 || strcmp(s, "continue") == 0 || strcmp(s, "goto") == 0)
        return "o MiniComp não tem 'break', 'continue' nem 'goto'; controle o laço pela condição do 'while'";
    if (strcmp(s, "printf") == 0 || strcmp(s, "puts") == 0)
        return "a saída do MiniComp é 'print(expressão);'";
    return NULL;
}

typedef struct {
    char texto[512];
    Marca extra;
    char rotulo[128];
    int linha_causa; /* linha onde está o problema, se não for a do token */
} Dica;

static void dica(Dica *d, const char *fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(d->texto, sizeof d->texto, fmt, ap);
    va_end(ap);
}

/* Marca adicional no trecho mostrado, além da do token inesperado. */
static void marcar(Dica *d, int linha, int coluna, const char *rotulo)
{
    d->extra.linha = linha;
    d->extra.coluna = coluna;
    d->extra.largura = 1;
    snprintf(d->rotulo, sizeof d->rotulo, "%s", rotulo);
    d->extra.rotulo = d->rotulo;
}

static void marcar_depois(Dica *d, const Token *t, const char *rotulo)
{
    marcar(d, t->linha_fim, t->coluna_fim + 1, rotulo);
}

static void marcar_abertura(Dica *d, const Abertura *a, const char *rotulo)
{
    marcar(d, a->linha, a->coluna, rotulo);
}

/* ---- Regras ------------------------------------------------------------- */

static void diagnosticar(Dica *d, const Esperados *e)
{
    const Token *la = lex_token(0), *ant = lex_token(1), *ant2 = lex_token(2);
    const Abertura *chaves, *pars, *par = NULL;
    int n_chaves = lex_chaves(&chaves);
    int n_pars = lex_parenteses(&pars);
    const char *c;

    /* O '(' que envolve o ponto do erro. Se o token inesperado é o próprio
     * ')', ele já desempilhou seu par, que é o último fechado. */
    if (la->tipo == ')' && !la->sem_par)
        par = lex_ultimo_fechado();
    else if (n_pars > 0)
        par = &pars[n_pars - 1];

    /* Fim do arquivo antes da hora. */
    if (la->tipo == 0) {
        const Suspeita *s = lex_suspeita();
        if (lex_total_tokens() == 0) {
            dica(d, "o arquivo %s; um programa MiniComp precisa de pelo menos uma função, "
                    "como 'int main() { return 0; }'",
                 fonte_tamanho() == 0 ? "está vazio" : "não tem código, só comentários e espaços");
        } else if (n_chaves > 0 && s->existe) {
            if (s->tem_alvo && s->alvo.dono != DONO_NENHUM)
                dica(d, "falta '}': o bloco%s aberto na linha %d não foi fechado "
                        "(pela indentação, o '}' da linha %d é o%s, da linha %d)",
                     dono_de(&s->aberto, 1), s->aberto.linha, s->linha_fecha,
                     dono_de(&s->alvo, 1), s->alvo.linha);
            else
                dica(d, "falta '}': o bloco%s aberto na linha %d provavelmente nunca foi fechado "
                        "(o '}' da linha %d tem recuo menor que o da linha %d)",
                     dono_de(&s->aberto, 1), s->aberto.linha, s->linha_fecha, s->aberto.linha);
            marcar_abertura(d, &s->aberto, "bloco aberto aqui");
        } else if (n_chaves > 0) {
            const Abertura *a = &chaves[n_chaves - 1];
            if (n_chaves > 1)
                dica(d, "falta '}': há %d blocos sem fechar; o mais interno é o bloco%s, aberto na linha %d",
                     n_chaves, dono_de(a, 1), a->linha);
            else
                dica(d, "falta '}' para fechar o bloco%s aberto na linha %d", dono_de(a, 1), a->linha);
            marcar_abertura(d, a, "bloco aberto aqui");
        } else if (n_pars > 0) {
            dica(d, "o '('%s aberto na linha %d não foi fechado", dono_de(par, 0), par->linha);
            marcar_abertura(d, par, "aberto aqui");
        } else if (E(e, ';')) {
            dica(d, "falta ';' no fim do comando, depois de %s", citar(ant));
        }
        return;
    }

    /* ')' ou '}' a mais. */
    if (la->sem_par && la->tipo == ')') {
        dica(d, "')' sem '(' correspondente");
        return;
    }
    if (la->sem_par && la->tipo == '}') {
        dica(d, "'}' sem '{' correspondente: há mais '}' do que '{' até aqui");
        return;
    }

    /* 'else' perdido. */
    if (la->tipo == ELSE && !E(e, ELSE)) {
        if (ant->tipo == ';' && ant2->tipo == '}')
            dica(d, "o ';' depois do '}' separa o 'else' do seu 'if'; apague esse ';'");
        else
            dica(d, "'else' sem 'if' correspondente: o 'else' deve vir logo depois do bloco do 'if'");
        return;
    }

    /* "int" sem nome depois. */
    if (ant->tipo == INT && E(e, ID) && !E(e, NUM) && la->tipo != ID) {
        if (eh_palavra(la->tipo))
            dica(d, "'%s' é palavra reservada e não pode ser usada como nome", la->texto);
        else if (par && par->dono == DONO_FUNCAO)
            dica(d, "parâmetro sem nome na função '%s': cada parâmetro deve ter a forma 'int nome'", par->nome);
        else if (n_chaves == 0)
            dica(d, "falta o nome da função depois de 'int'");
        else
            dica(d, "falta o nome da variável depois de 'int'");
        return;
    }
    if (eh_palavra(la->tipo) && E(e, ID) && !E(e, NUM) && !espera_comando(e) && !E(e, la->tipo)) {
        dica(d, "'%s' é palavra reservada e não pode ser usada como nome", la->texto);
        return;
    }
    if (la->tipo == '=' && eh_palavra(ant->tipo)) {
        dica(d, "'%s' é palavra reservada e não pode receber atribuição", ant->texto);
        return;
    }

    /* Vírgulas em listas de parâmetros e de argumentos. */
    if (par && (par->dono == DONO_FUNCAO || par->dono == DONO_CHAMADA)) {
        int func = par->dono == DONO_FUNCAO;
        if (ant->tipo == ',' && la->tipo == ')') {
            if (func)
                dica(d, "vírgula sobrando na lista de parâmetros de '%s': falta um parâmetro depois de ','", par->nome);
            else
                dica(d, "argumento faltando depois da vírgula na chamada de '%s'", par->nome);
            return;
        }
        if (ant->tipo == '(' && la->tipo == ',') {
            dica(d, func ? "parâmetro faltando antes da vírgula na função '%s'"
                         : "argumento faltando antes da vírgula na chamada de '%s'", par->nome);
            return;
        }
        if (ant->tipo == ',' && la->tipo == ',') {
            dica(d, func ? "parâmetro faltando entre duas vírgulas na função '%s'"
                         : "argumento faltando entre duas vírgulas na chamada de '%s'", par->nome);
            return;
        }
    }

    /* ';' sobrando. */
    if (la->tipo == ';' && !E(e, ';')) {
        if (ant->tipo == '}')
            dica(d, "não se usa ';' depois de '}'");
        else if (ant->tipo == ';')
            dica(d, "';' sobrando: o MiniComp não tem comando vazio");
        else if (ant->tipo == RETURN)
            dica(d, "'return' precisa de uma expressão: toda função do MiniComp retorna um int");
        else if (E(e, '=') && E(e, '(') && ant->tipo == ID && (c = dica_palavra_c(ant->texto)) != NULL)
            dica(d, "%s", c);
        else if (E(e, '=') && E(e, '(') && ant->tipo == ID)
            dica(d, "'%s' sozinho não é um comando: use uma atribuição ('%s = ...;') ou uma chamada ('%s(...);')",
                 ant->texto, ant->texto, ant->texto);
        else if (eh_binario(ant->tipo) || ant->tipo == '!')
            dica(d, "expressão incompleta: falta o operando à direita de '%s'", ant->texto);
        else if (ant->tipo == '=')
            dica(d, "falta o valor depois de '='");
        else if (par)
            dica(d, "o '('%s aberto na linha %d não foi fechado", dono_de(par, 0), par->linha);
        if (par && d->texto[0] && strstr(d->texto, "não foi fechado"))
            marcar_abertura(d, par, "aberto aqui");
        if (d->texto[0])
            return;
    }

    /* print, if e while sem parênteses. */
    if (E(e, '(') && e->n == 1 && (ant->tipo == PRINT || ant->tipo == IF || ant->tipo == WHILE)) {
        if (ant->tipo == PRINT)
            dica(d, "'print' exige parênteses: print(expressão);");
        else
            dica(d, "a condição do '%s' deve estar entre parênteses: %s (condição) { ... }", ant->texto, ant->texto);
        return;
    }

    /* Parênteses vazios onde deveria haver uma expressão. */
    if (la->tipo == ')' && ant->tipo == '(' && par) {
        if (par->dono == DONO_PRINT)
            dica(d, "'print' precisa de uma expressão entre os parênteses");
        else if (par->dono == DONO_IF || par->dono == DONO_WHILE)
            dica(d, "a condição%s está vazia", dono_de(par, 0));
        else
            dica(d, "parênteses vazios: falta uma expressão entre '(' e ')'");
        return;
    }

    /* Corpo de if/while/else/função sem chaves. */
    if (E(e, '{') && la->tipo != '{') {
        const Abertura *f = lex_ultimo_fechado();
        if (ant->tipo == ')' && (f->dono == DONO_IF || f->dono == DONO_WHILE)) {
            dica(d, "o corpo do '%s' precisa estar entre chaves: %s (...) { ... }",
                 f->dono == DONO_IF ? "if" : "while", f->dono == DONO_IF ? "if" : "while");
            return;
        }
        if (ant->tipo == ELSE) {
            dica(d, "depois de 'else' deve vir um bloco '{ ... }' ou outro 'if'");
            return;
        }
        if (ant->tipo == ')' && f->dono == DONO_FUNCAO) {
            if (la->tipo == ';')
                dica(d, "o MiniComp não tem protótipos: toda função precisa de um corpo '{ ... }'");
            else
                dica(d, "o corpo da função '%s' deve começar com '{'", f->nome);
            return;
        }
    }

    /* Fora das funções. */
    if (n_chaves == 0 && !par) {
        if (E(e, '(') && ant->tipo == ID && ant2->tipo == INT && (la->tipo == '=' || la->tipo == ';' || la->tipo == ',')) {
            dica(d, "variáveis globais não são permitidas: fora das funções só pode haver definições "
                    "de funções 'int nome(parâmetros) { ... }'");
            return;
        }
        if (E(e, INT) && !E(e, ID)) {
            if (la->tipo == ID && (c = dica_palavra_c(la->texto)) != NULL)
                dica(d, "%s", c);
            else
                dica(d, "fora das funções só pode haver definições de funções: int nome(parâmetros) { ... }");
            return;
        }
    }

    /* Parâmetro sem tipo. */
    if (E(e, INT) && par && par->dono == DONO_FUNCAO && la->tipo == ID) {
        if ((c = dica_palavra_c(la->texto)) != NULL)
            dica(d, "%s", c);
        else
            dica(d, "cada parâmetro precisa do tipo: escreva 'int %s'", la->texto);
        return;
    }

    /* Comando começando por identificador que não virou atribuição nem chamada. */
    if (E(e, '=') && E(e, '(') && ant->tipo == ID) {
        if ((c = dica_palavra_c(ant->texto)) != NULL)
            dica(d, "%s", c);
        else if (la->tipo == EQ)
            dica(d, "'==' compara valores; para atribuir use '='");
        else if (eh_binario(la->tipo) || la->tipo == ';')
            dica(d, "uma expressão sozinha não é um comando: use uma atribuição ('%s = ...;') ou uma chamada ('%s(...);')",
                 ant->texto, ant->texto);
        else
            dica(d, "depois de '%s' o comando deve continuar com '=' (atribuição) ou '(' (chamada de função)", ant->texto);
        return;
    }

    /* Dentro de parênteses que não foram fechados. */
    if (par && la->tipo != ')' && E(e, ')')) {
        if (par->dono == DONO_CHAMADA && (c = dica_palavra_c(par->nome)) != NULL) {
            dica(d, "%s", c);
            return;
        }
        if (la->tipo == '=') {
            dica(d, "'=' é atribuição e não pode aparecer dentro de uma expressão; para comparar use '=='");
            return;
        }
        if (la->tipo == ',' && par->dono == DONO_PRINT) {
            dica(d, "'print' recebe uma única expressão; para mostrar vários valores use um 'print' para cada um");
            return;
        }
        if (la->tipo == ',' && (par->dono == DONO_IF || par->dono == DONO_WHILE)) {
            dica(d, "a condição%s deve ser uma única expressão; combine condições com '&&' ou '||'", dono_de(par, 0));
            return;
        }
        if ((la->tipo == ID || la->tipo == NUM || la->tipo == '(') &&
            (ant->tipo == ID || ant->tipo == NUM || ant->tipo == ')') && la->linha == ant->linha_fim) {
            dica(d, "falta um operador entre %s e %s", citar(ant), citar(la));
            return;
        }
        dica(d, "o '('%s aberto na linha %d, coluna %d não foi fechado", dono_de(par, 0), par->linha, par->coluna);
        marcar_abertura(d, par, "aberto aqui");
        return;
    }

    /* Falta de ';'. */
    if (E(e, ';') && (la->linha > ant->linha_fim || eh_palavra(la->tipo) || la->tipo == '}')) {
        if (la->linha > ant->linha_fim) {
            dica(d, "falta ';' no fim da linha %d, depois de %s", ant->linha_fim, citar(ant));
            d->linha_causa = ant->linha_fim;
        }
        else
            dica(d, "falta ';' antes de %s", citar(la));
        marcar_depois(d, ant, "falta ';'?");
        return;
    }

    /* Uma expressão era esperada. */
    if (espera_expressao(e)) {
        if (la->tipo == '+') {
            dica(d, "o MiniComp não tem '+' unário; os operadores unários são '-' e '!'");
            return;
        }
        if (eh_binario(la->tipo)) {
            if (eh_binario(ant->tipo) || ant->tipo == '!')
                dica(d, "dois operadores seguidos: falta um operando entre '%s' e '%s'", ant->texto, la->texto);
            else
                dica(d, "falta o operando à esquerda de '%s'", la->texto);
            return;
        }
        if (la->tipo == '=') {
            dica(d, "'=' só aparece em atribuições 'x = expressão;'; para comparar use '=='");
            return;
        }
        if (eh_binario(ant->tipo) || ant->tipo == '!') {
            dica(d, "expressão incompleta: falta o operando à direita de '%s'", ant->texto);
            return;
        }
        if (ant->tipo == '=') {
            dica(d, "falta o valor depois de '='");
            return;
        }
    }

    /* Dois operandos seguidos. */
    if (espera_operador(e) && (la->tipo == ID || la->tipo == NUM || la->tipo == '(') &&
        (ant->tipo == ID || ant->tipo == NUM || ant->tipo == ')')) {
        dica(d, "falta um operador entre %s e %s", citar(ant), citar(la));
        return;
    }

    /* "int a, b;" */
    if (la->tipo == ',' && ant->tipo == ID && ant2->tipo == INT && n_chaves > 0) {
        dica(d, "declare uma variável por vez: 'int a; int b;'");
        return;
    }

    if (la->tipo == '=') {
        dica(d, "'=' só aparece em atribuições 'x = expressão;'; para comparar use '=='");
        return;
    }

    if (la->tipo == ID && (c = dica_palavra_c(la->texto)) != NULL) {
        dica(d, "%s", c);
        return;
    }
}

void erros_sintatico(const int *esperados, int n)
{
    const Token *la = lex_token(0);
    Esperados e;
    Dica d;
    char token[LEX_TEXTO_MAX + 32], lista[1024];
    int i;
    Marca principal;

    /* O lexer já relatou o erro léxico que gerou este token. */
    if (la->tipo == ERRO_LEXICO)
        return;

    memset(&e, 0, sizeof e);
    for (i = 0; i < n; ++i)
        if (esperados[i] >= 0 && esperados[i] < MAX_TOKEN && !e.tem[esperados[i]]) {
            e.tem[esperados[i]] = 1;
            e.ordem[e.n++] = esperados[i];
        }
    memset(&d, 0, sizeof d);
    diagnosticar(&d, &e);
    if (!pode_relatar(d.linha_causa ? d.linha_causa : la->linha))
        return;

    descrever_token(token, sizeof token, la);
    listar_esperados(lista, sizeof lista, &e);

    fprintf(stderr, "Erro sintático na linha %d, coluna %d:\n", la->linha, la->coluna);
    fprintf(stderr, "  Token inesperado: %s\n", token);
    if (lista[0])
        fprintf(stderr, "  Esperado: %s\n", lista);
    if (d.texto[0])
        fprintf(stderr, "  Dica: %s.\n", d.texto);

    principal.linha = la->linha;
    principal.coluna = la->coluna;
    principal.largura = la->tipo == 0 ? 1 : la->largura;
    principal.rotulo = NULL;
    if (fonte_num_linhas() > 0 && fonte_tamanho() > 0)
        fonte_trecho(stderr, principal, d.extra);
    fputc('\n', stderr);
}
