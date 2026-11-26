/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Programa principal do analisador do MiniComp: lê as opções, analisa cada
 * arquivo e diz se o programa está sintaticamente correto.
 */
#include <stdio.h>
#include <string.h>

#include "ast.h"
#include "erros.h"
#include "fonte.h"
#include "lexico.h"
#include "minicomp.tab.h"

#ifdef _WIN32
#include <fcntl.h>
#include <io.h>
/* O windows.h não é incluído porque ele define INT, que aqui é um token. */
__declspec(dllimport) int __stdcall SetConsoleOutputCP(unsigned int pagina);
#define CP_UTF8 65001
#endif

static const char *const USO =
    "Uso: minicomp [opções] [arquivo.mc ...]\n"
    "\n"
    "Faz a análise léxica e sintática de programas MiniComp e informa se estão\n"
    "sintaticamente corretos. Em caso de erro, mostra a linha, a coluna, o token\n"
    "inesperado, o que era esperado e, quando possível, a causa provável.\n"
    "Sem arquivos (ou com \"-\"), lê da entrada padrão.\n"
    "\n"
    "Opções:\n"
    "  -a, --arvore   mostra a árvore sintática do programa\n"
    "  -t, --tokens   lista os tokens produzidos pelo analisador léxico\n"
    "  -h, --help     mostra esta ajuda\n"
    "\n"
    "Código de saída: 0 se todos os arquivos estão corretos, 1 se algum tem\n"
    "erro (ou não pôde ser lido) e 2 em caso de opção inválida.\n";

static void listar_tokens(void)
{
    int tipo, n = 0;
    lex_silenciar(1);
    lex_iniciar(fonte_texto(), (int)fonte_tamanho());
    printf("Tokens:\n");
    printf("  %-9s %-14s %s\n", "LIN:COL", "TOKEN", "LEXEMA");
    while ((tipo = yylex()) != 0) {
        const Token *t = lex_token(0);
        char pos[32];
        snprintf(pos, sizeof pos, "%d:%d", t->linha, t->coluna);
        printf("  %-9s %-14s %s\n", pos, lex_nome_token(tipo), t->texto);
        ++n;
    }
    printf("  (%d tokens)\n\n", n);
    lex_finalizar();
    lex_silenciar(0);
}

static void resumo(const No *raiz)
{
    int i;
    printf("Funções reconhecidas (%d):\n", raiz->n);
    for (i = 0; i < raiz->n; ++i) {
        printf("  linha %3d: ", raiz->filho[i]->linha);
        ast_assinatura(stdout, raiz->filho[i]);
        putchar('\n');
    }
}

static int analisar(const char *caminho, int arvore, int tokens)
{
    int status, erros, ok;

    if (fonte_carregar(caminho) != 0) {
        fflush(stdout);
        fprintf(stderr, "minicomp: não foi possível ler o arquivo '%s'\n", caminho);
        return 0;
    }
    printf("Arquivo: %s\n", fonte_nome());
    if (tokens)
        listar_tokens();

    erros_reiniciar();
    arvore_raiz = NULL;
    lex_iniciar(fonte_texto(), (int)fonte_tamanho());
    status = yyparse();
    lex_finalizar();

    erros = erros_total();
    ok = status == 0 && erros == 0;
    if (ok) {
        if (erros_avisos() > 0)
            printf("Resultado: programa sintaticamente correto (%d %s).\n", erros_avisos(),
                   erros_avisos() == 1 ? "aviso" : "avisos");
        else
            printf("Resultado: programa sintaticamente correto.\n");
        if (arvore) {
            printf("\nÁrvore sintática:\n");
            ast_imprimir(stdout, arvore_raiz);
        } else {
            resumo(arvore_raiz);
        }
    } else {
        if (erros == 0)
            erros = 1; /* status != 0 sem mensagem: só falta de memória */
        printf("Resultado: programa sintaticamente incorreto (%d %s).\n", erros, erros == 1 ? "erro" : "erros");
    }
    fflush(stdout);
    arena_liberar();
    fonte_liberar();
    return ok;
}

int main(int argc, char **argv)
{
    int i, arvore = 0, tokens = 0, fim_opcoes = 0, n_arquivos = 0, todos_ok = 1;
    const char *arquivos[1024];

#ifdef _WIN32
    /* Acentos corretos no console e "\n" sem virar "\r\n", para a saída ser
     * idêntica à do Linux. */
    SetConsoleOutputCP(CP_UTF8);
    _setmode(_fileno(stdout), _O_BINARY);
    _setmode(_fileno(stderr), _O_BINARY);
    _setmode(_fileno(stdin), _O_BINARY);
#endif

    for (i = 1; i < argc; ++i) {
        const char *a = argv[i];
        if (!fim_opcoes && (strcmp(a, "-a") == 0 || strcmp(a, "--arvore") == 0)) {
            arvore = 1;
        } else if (!fim_opcoes && (strcmp(a, "-t") == 0 || strcmp(a, "--tokens") == 0)) {
            tokens = 1;
        } else if (!fim_opcoes && (strcmp(a, "-h") == 0 || strcmp(a, "--help") == 0)) {
            fputs(USO, stdout);
            return 0;
        } else if (!fim_opcoes && strcmp(a, "--") == 0) {
            fim_opcoes = 1;
        } else if (!fim_opcoes && a[0] == '-' && a[1] != '\0') {
            fprintf(stderr, "minicomp: opção desconhecida '%s'\n\n%s", a, USO);
            return 2;
        } else if (n_arquivos < 1024) {
            arquivos[n_arquivos++] = a;
        }
    }
    if (n_arquivos == 0)
        arquivos[n_arquivos++] = "-";

    for (i = 0; i < n_arquivos; ++i) {
        if (i > 0)
            printf("\n");
        if (!analisar(arquivos[i], arvore, tokens))
            todos_ok = 0;
    }
    return todos_ok ? 0 : 1;
}
