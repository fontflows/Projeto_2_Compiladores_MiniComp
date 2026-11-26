#!/bin/sh
# MiniComp - Projeto Prático 2 de Compiladores
# Integrantes:
#   Francisco Eduardo Fontenele Ramos Neto (15452569)
#   Guilherme Borges de Pádua Barbosa (15653045)
#   Vinicius Botte (15522900)
#
# Roda os dois analisadores em todos os casos de teste e compara a saída
# (padrão e de erro, juntas) e o código de saída com o arquivo .out ao lado
# de cada caso:
#
#   tests/validos/*.mc     minicomp arquivo         programas corretos
#   tests/invalidos/*.mc   minicomp arquivo         programas com erro
#   tests/arvore/*.mc      minicomp --arvore arq    precedência e associatividade
#   tests/tokens/*.mc      minicomp --tokens arq    analisador léxico
#   tests/quimica/*.txt    quimica arquivo          desafio adicional
#
# Uso: sh tests/run_tests.sh [minicomp] [quimica] [--update]
#   --update  regrava os .out com a saída atual (conferir o diff antes de commitar)

MINICOMP=${1:-./minicomp}
QUIMICA=${2:-./quimica}
UPDATE=$3

absoluto() {
    case "$1" in
        /*) echo "$1" ;;
        *) echo "$(pwd)/$1" ;;
    esac
}
MINICOMP=$(absoluto "$MINICOMP")
QUIMICA=$(absoluto "$QUIMICA")

cd "$(dirname "$0")" || exit 1

tmp=${TMPDIR:-/tmp}/minicomp-teste.$$
trap 'rm -f "$tmp"' EXIT

pass=0
fail=0

# testa <diretório> <extensão> <nome exibido> <executável> [opção]
testa() {
    dir=$1 ext=$2 nome=$3 exe=$4 opcao=$5
    for entrada in "$dir"/*."$ext"; do
        [ -f "$entrada" ] || continue
        arq=$(basename "$entrada")
        esperado="$dir/${arq%.*}.out"
        {
            printf '$ %s %s%s\n' "$nome" "${opcao:+$opcao }" "$arq"
            (cd "$dir" && "$exe" $opcao "$arq") 2>&1
            printf '[código de saída: %s]\n' "$?"
        } > "$tmp"

        if [ "$UPDATE" = "--update" ]; then
            cp "$tmp" "$esperado"
        elif cmp -s "$tmp" "$esperado"; then
            pass=$((pass + 1))
            echo "ok     $dir/$arq"
        else
            fail=$((fail + 1))
            echo "FALHOU $dir/$arq"
            if [ -f "$esperado" ]; then
                diff -u "$esperado" "$tmp" | head -40
            else
                echo "  (falta o arquivo $esperado)"
            fi
        fi
    done
}

testa validos   mc  minicomp "$MINICOMP"
testa invalidos mc  minicomp "$MINICOMP"
testa arvore    mc  minicomp "$MINICOMP" --arvore
testa tokens    mc  minicomp "$MINICOMP" --tokens
testa quimica   txt quimica  "$QUIMICA"

if [ "$UPDATE" = "--update" ]; then
    echo "Arquivos .out regravados."
    exit 0
fi
echo
echo "$pass casos passaram, $fail falharam."
[ "$fail" -eq 0 ]
