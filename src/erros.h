/*
 * MiniComp - Projeto Prático 2 de Compiladores
 * Integrantes:
 *   Francisco Eduardo Fontenele Ramos Neto (15452569)
 *   Guilherme Borges de Pádua Barbosa (15653045)
 *   Vinicius Botte (15522900)
 *
 * Etapa 3: relato de erros léxicos e sintáticos.
 *
 * Toda mensagem indica a linha e a coluna, o token encontrado e o que era
 * esperado. Quando o contexto permite, acrescenta uma dica com a causa
 * provável (falta de ';', '(' ou '{' sem fechar, parâmetro sem nome...) e
 * mostra o trecho do código com um marcador no ponto do erro.
 */
#ifndef ERROS_H
#define ERROS_H

#include "ast.h"
#include "minicomp.tab.h"

/* A partir deste número de erros, os demais deixam de ser impressos. */
#define ERROS_MAXIMO 20

void erros_reiniciar(void);
int erros_total(void);
int erros_avisos(void);

void erros_lexico(YYLTYPE local, const char *mensagem, const char *dica);
void erros_aviso(YYLTYPE local, const char *mensagem);

/* esperados: códigos dos tokens que o parser aceitaria no lugar do atual. */
void erros_sintatico(const int *esperados, int n);

#endif
