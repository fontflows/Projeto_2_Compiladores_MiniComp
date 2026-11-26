/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Leitura do texto-fonte e impressão de trechos com marcadores.
 */
#include "fonte.h"

#include <stdlib.h>
#include <string.h>

static char *texto = NULL;
static size_t tamanho = 0;
static char nome[512];
static size_t *inicio_linha = NULL; /* deslocamento do início de cada linha */
static int num_linhas = 0;

static const char *nome_curto(const char *caminho)
{
    const char *barra = strrchr(caminho, '/');
    const char *contra = strrchr(caminho, '\\');
    if (contra && (!barra || contra > barra))
        barra = contra;
    return barra ? barra + 1 : caminho;
}

static int indexar(void);

int fonte_carregar(const char *caminho)
{
    FILE *f;
    size_t cap = 4096, lidos;

    fonte_liberar();
    if (strcmp(caminho, "-") == 0) {
        f = stdin;
        strcpy(nome, "(entrada padrão)");
    } else {
        f = fopen(caminho, "rb");
        if (!f)
            return -1;
        snprintf(nome, sizeof nome, "%s", nome_curto(caminho));
    }

    texto = malloc(cap + 1);
    if (!texto)
        return -1;
    while ((lidos = fread(texto + tamanho, 1, cap - tamanho, f)) > 0) {
        tamanho += lidos;
        if (tamanho == cap) {
            char *maior = realloc(texto, cap * 2 + 1);
            if (!maior) {
                if (f != stdin)
                    fclose(f);
                return -1;
            }
            texto = maior;
            cap *= 2;
        }
    }
    texto[tamanho] = '\0';
    if (f != stdin)
        fclose(f);
    return indexar();
}

int fonte_usar_texto(const char *nome_exibido, const char *conteudo)
{
    fonte_liberar();
    snprintf(nome, sizeof nome, "%s", nome_exibido);
    tamanho = strlen(conteudo);
    texto = malloc(tamanho + 1);
    if (!texto)
        return -1;
    memcpy(texto, conteudo, tamanho + 1);
    return indexar();
}

/* Índice das linhas: a linha n começa em inicio_linha[n - 1]. */
static int indexar(void)
{
    {
        size_t i, n = 1;
        for (i = 0; i < tamanho; ++i)
            if (texto[i] == '\n')
                ++n;
        inicio_linha = malloc(n * sizeof *inicio_linha);
        if (!inicio_linha)
            return -1;
        num_linhas = 0;
        inicio_linha[num_linhas++] = 0;
        for (i = 0; i < tamanho; ++i)
            if (texto[i] == '\n')
                inicio_linha[num_linhas++] = i + 1;
    }
    return 0;
}

void fonte_liberar(void)
{
    free(texto);
    free(inicio_linha);
    texto = NULL;
    inicio_linha = NULL;
    tamanho = 0;
    num_linhas = 0;
}

const char *fonte_nome(void) { return nome; }
const char *fonte_texto(void) { return texto ? texto : ""; }
size_t fonte_tamanho(void) { return tamanho; }
int fonte_num_linhas(void) { return num_linhas; }

const char *fonte_linha(int linha, int *tam)
{
    size_t ini, fim;
    if (!texto || linha < 1 || linha > num_linhas) {
        *tam = 0;
        return "";
    }
    ini = inicio_linha[linha - 1];
    fim = ini;
    while (fim < tamanho && texto[fim] != '\n')
        ++fim;
    if (fim > ini && texto[fim - 1] == '\r')
        --fim;
    *tam = (int)(fim - ini);
    return texto + ini;
}

int fonte_recuo(int linha, int *brancos)
{
    int tam, i, largura = 0;
    const char *s = fonte_linha(linha, &tam);
    for (i = 0; i < tam && (s[i] == ' ' || s[i] == '\t'); ++i)
        largura = s[i] == '\t' ? (largura / 4 + 1) * 4 : largura + 1;
    if (brancos)
        *brancos = i;
    return largura;
}

int fonte_largura_utf8(const char *s, int bytes)
{
    int i, n = 0;
    for (i = 0; i < bytes; ++i)
        if (((unsigned char)s[i] & 0xC0) != 0x80)
            ++n;
    return n;
}

/* Escreve em buf o recuo até a coluna col (1 = primeira) da linha s,
 * copiando as tabulações para que o marcador fique alinhado. */
static int alinhar(char *buf, const char *s, int tam, int col)
{
    int i = 0, n = 0, c = 1;
    while (c < col) {
        if (i < tam) {
            buf[n++] = s[i] == '\t' ? '\t' : ' ';
            ++i;
            while (i < tam && ((unsigned char)s[i] & 0xC0) == 0x80)
                ++i;
        } else {
            buf[n++] = ' ';
        }
        ++c;
    }
    return n;
}

static void imprimir_linha(FILE *saida, int largura_num, int linha)
{
    int tam;
    const char *s = fonte_linha(linha, &tam);
    fprintf(saida, "    %*d | %.*s\n", largura_num, linha, tam, s);
}

static void imprimir_marca(FILE *saida, int largura_num, Marca m)
{
    int tam, n, i;
    const char *s = fonte_linha(m.linha, &tam);
    char *buf = malloc((size_t)(tam + m.coluna + m.largura) * 4 + 8);
    if (!buf)
        return;
    n = alinhar(buf, s, tam, m.coluna);
    buf[n++] = '^';
    for (i = 1; i < m.largura; ++i)
        buf[n++] = '~';
    buf[n] = '\0';
    fprintf(saida, "    %*s | %s%s%s\n", largura_num, "", buf,
            m.rotulo ? " " : "", m.rotulo ? m.rotulo : "");
    free(buf);
}

void fonte_trecho(FILE *saida, Marca p, Marca s)
{
    int maior = p.linha > s.linha ? p.linha : s.linha;
    int largura_num = 1;
    while (maior >= 10) {
        maior /= 10;
        ++largura_num;
    }
    if (p.largura < 1)
        p.largura = 1;
    if (s.largura < 1)
        s.largura = 1;

    if (s.linha <= 0 || s.linha > num_linhas) {
        imprimir_linha(saida, largura_num, p.linha);
        imprimir_marca(saida, largura_num, p);
    } else if (s.linha == p.linha) {
        /* Mesma linha: um marcador por linha, o do erro primeiro. */
        imprimir_linha(saida, largura_num, p.linha);
        imprimir_marca(saida, largura_num, p);
        imprimir_marca(saida, largura_num, s);
    } else {
        Marca primeira = s.linha < p.linha ? s : p;
        Marca segunda = s.linha < p.linha ? p : s;
        imprimir_linha(saida, largura_num, primeira.linha);
        imprimir_marca(saida, largura_num, primeira);
        if (segunda.linha - primeira.linha > 1)
            fprintf(saida, "    %*s :\n", largura_num, "");
        imprimir_linha(saida, largura_num, segunda.linha);
        imprimir_marca(saida, largura_num, segunda);
    }
}
