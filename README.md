# MiniComp: analisador léxico e sintático

Projeto Prático 2 de Compiladores. Integrantes:

- Francisco Eduardo Fontenele Ramos Neto (15452569)
- Guilherme Borges de Pádua Barbosa (15653045)
- Vinicius Botte (15522900)

O projeto tem dois programas, ambos feitos com Flex, Bison e C:

- **`minicomp`** faz a análise léxica e sintática de programas MiniComp (o subconjunto de C do enunciado: `int`, funções com parâmetros, `if`/`else`, `while`, `return`, `print`, expressões e comentários) e diz se o programa está sintaticamente correto. Em caso de erro, mostra a linha e a coluna, o token inesperado, o que era esperado, uma dica com a causa provável e o trecho do código marcado. Também mostra a árvore sintática (`--arvore`) e a lista de tokens (`--tokens`).
- **`quimica`** é o desafio adicional: reconhece fórmulas e equações químicas (`H2O`, `K4[Fe(CN)6]`, `CH4 + 2O2 -> CO2 + 2H2O`), mostra a composição de cada fórmula e diz se cada equação está balanceada.

O relatório com as escolhas de projeto está em `relatorio.pdf`.

## Dependências

Flex (2.5.35 ou mais novo), **Bison 3.6 ou mais novo**, um compilador C99 e GNU make.

- **Debian/Ubuntu:** `sudo apt install build-essential flex bison`
- **Fedora:** `sudo dnf install gcc make flex bison`
- **macOS:** `xcode-select --install` (traz clang, make e flex) e `brew install bison`. O bison do sistema é o 2.3, velho demais; o Makefile encontra sozinho o do Homebrew.
- **Windows:** instale o [MSYS2](https://www.msys2.org), abra o terminal "MSYS2 UCRT64" e rode `pacman -S mingw-w64-ucrt-x86_64-gcc make flex bison`. Os executáveis são linkados com `-static`, então rodam fora do terminal do MSYS2 também.

## Compilar

```sh
make
```

Gera `minicomp` e `quimica` (`.exe` no Windows). Os arquivos gerados pelo Flex e pelo Bison ficam em `build/`; `make clean` apaga tudo.

## Testar

```sh
make test
```

O script `tests/run_tests.sh` roda os dois programas em todos os casos de teste e compara a saída e o código de saída com o `.out` ao lado de cada caso. O resultado esperado é:

```text
80 casos passaram, 0 falharam.
```

| Pasta | Como é rodado | O que cobre |
|---|---|---|
| `tests/validos/` (16) | `minicomp arq.mc` | exemplo do enunciado, funções sem parâmetros e com até 6, chamadas aninhadas e recursivas, precedência, estruturas de controle aninhadas, `else if`, blocos vazios, unários, comentários, CRLF, código numa linha só |
| `tests/invalidos/` (53) | `minicomp arq.mc` | os 4 exemplos de erro do enunciado (`ex1` a `ex4`) e mais 49 erros léxicos e sintáticos, inclusive arquivos com vários erros |
| `tests/arvore/` (5) | `minicomp --arvore arq.mc` | precedência e associatividade de todos os operadores, as expressões da seção 4.4 |
| `tests/tokens/` (2) | `minicomp --tokens arq.mc` | todos os tokens e os erros léxicos |
| `tests/quimica/` (4) | `quimica arq.txt` | exemplos válidos e inválidos do desafio e recursos extras |

Para rodar um caso à mão:

```sh
./minicomp tests/validos/exemplo_enunciado.mc
./minicomp tests/invalidos/ex4_bloco_sem_fechar.mc
./minicomp --arvore tests/arvore/expressoes_enunciado.mc
./quimica tests/quimica/enunciado_invalidos.txt
./quimica -e "CH4 + 2O2 -> CO2 + 2H2O"
```

## Usar o `minicomp`

```text
minicomp [--arvore] [--tokens] [arquivo.mc ...]
```

Sem arquivos (ou com `-`), lê da entrada padrão. O código de saída é 0 se todos os arquivos estão corretos, 1 se algum tem erro e 2 em opção inválida. Os erros vão para a saída de erro.

Programa correto:

```text
$ ./minicomp tests/validos/exemplo_enunciado.mc
Arquivo: exemplo_enunciado.mc
Resultado: programa sintaticamente correto.
Funções reconhecidas (4):
  linha   1: int soma(int a, int b)
  linha   5: int fatorial(int n)
  linha  16: int maior(int x, int y)
  linha  24: int main()
```

Os quatro exemplos de erro do enunciado:

```text
$ ./minicomp tests/invalidos/ex1_falta_ponto_virgula.mc
Arquivo: ex1_falta_ponto_virgula.mc
Erro sintático na linha 3, coluna 5:
  Token inesperado: PRINT ('print')
  Esperado: ';' ou um operador
  Dica: falta ';' no fim da linha 2, depois de '10'.
    2 |     int x = 10
      |               ^ falta ';'?
    3 |     print(x);
      |     ^~~~~

Resultado: programa sintaticamente incorreto (1 erro).
```

```text
Erro sintático na linha 1, coluna 20:
  Token inesperado: ')'
  Esperado: um identificador
  Dica: parâmetro sem nome na função 'soma': cada parâmetro deve ter a forma 'int nome'.
    1 | int soma(int a, int) {
      |                    ^
```

```text
Erro sintático na linha 2, coluna 22:
  Token inesperado: ')'
  Esperado: uma expressão
  Dica: argumento faltando depois da vírgula na chamada de 'soma'.
    2 |     int x = soma(10, );
      |                      ^
```

```text
Erro sintático na linha 8, coluna 2:
  Token inesperado: fim do arquivo
  Esperado: 'else', '}' ou um comando
  Dica: falta '}': o bloco do 'if' aberto na linha 4 não foi fechado (pela indentação, o '}' da linha 8 é o da função 'main', da linha 1).
    4 |     if (x > 5) {
      |                ^ bloco aberto aqui
      :
    8 | }
      |  ^
```

Árvore sintática, que mostra como a precedência agrupou cada expressão:

```text
$ ./minicomp --arvore prog.mc        (prog.mc: int main() { return a + b * 3; })
Arquivo: prog.mc
Resultado: programa sintaticamente correto.

Árvore sintática:
programa (1 função)
└── função int main()  [linha 1]
    └── bloco
        └── return
            └── +
                ├── a
                └── *
                    ├── b
                    └── 3
```

## Usar o `quimica` (desafio adicional)

```text
quimica [arquivo ...]
quimica -e "2H2 + O2 -> 2H2O" [-e ...]
```

Cada linha é uma fórmula ou uma equação; linhas vazias e comentários (`#`) são ignorados. Um erro numa linha não impede a análise das outras.

```text
$ ./quimica tests/quimica/enunciado_invalidos.txt
Arquivo: enunciado_invalidos.txt
linha 2: H2O)
  Erro sintático na coluna 4: token inesperado: ')'.
  Dica: ')' sem '(' correspondente.
    2 | H2O)
      |    ^
linha 3: Ca(OH2
  Erro sintático na coluna 7: token inesperado: fim da linha.
  Dica: o '(' aberto na coluna 3 não foi fechado.
    3 | Ca(OH2
      |       ^
      |   ^ aberto aqui
linha 4: 2H2 + -> H2O
  Erro sintático na coluna 7: token inesperado: seta '->'.
  Dica: falta um composto entre '+' e a seta.
    4 | 2H2 + -> H2O
      |       ^~
linha 5: Na++Cl -> NaCl
  Erro sintático na coluna 4: token inesperado: '+'.
  Dica: '+' repetido: falta um composto entre os dois '+'.
    5 | Na++Cl -> NaCl
      |    ^
Resumo: 0 linhas válidas, 4 com erro.
```

```text
$ ./quimica -e "K4[Fe(CN)6]" -e "H2 + O2 -> H2O"
...
linha 1: K4[Fe(CN)6]
  fórmula válida: K: 4, Fe: 1, C: 6, N: 6 (17 átomos)
...
linha 1: H2 + O2 -> H2O
  reação válida: 2 reagentes → 1 produto; NÃO balanceada (O: 2 → 1)
```

Além do enunciado, aceita íons (`SO4^2-`, `Fe^3+`), elétrons (`e^-`), estado físico (`NaCl(aq)`), hidratos (`CuSO4·5H2O`) e setas `→`, `<->`, `<=>` e `⇌`. Só os 118 símbolos de elementos existentes são aceitos. `./quimica --help` mostra a notação completa.

## Decisões de interpretação

- **Gramática.** Segue a da seção 4 do enunciado. As expressões usam uma regra ambígua (`expressao OP expressao`) com a precedência e a associatividade declaradas no Bison, iguais às do C: `||` < `&&` < `==` `!=` < `<` `>` `<=` `>=` < `+` `-` < `*` `/` `%` < unários `!` e `-`. Todos os binários associam à esquerda. A gramática não tem conflitos, e o `%expect 0` faz o build falhar se aparecer algum.
- **`else if`** é aceito, como em C (`ELSE condicional`, além de `ELSE bloco`). Não há ambiguidade do else pendente porque os corpos são sempre blocos.
- **Sem análise semântica**, como pede o enunciado: chamar uma função que não existe, usar variável não declarada ou passar o número errado de argumentos não é erro. Uma função sem `return` também é aceita (a gramática permite bloco vazio).
- **`++`, `--`, `+=` etc.** são lidos como um só token, pela regra do maior casamento do C, e geram um erro léxico com a sugestão `x = x + 1`. Por isso `a--b` é erro, como em C.
- **Constante maior que 2147483647** gera um aviso, sem deixar o programa incorreto.
- **Um erro por linha.** Depois de um erro o analisador se recupera (no próximo `;` ou `}`, ou aceitando o comando como se o `;` faltante estivesse lá) e continua, para relatar os outros erros do arquivo. Um segundo erro na mesma linha não é relatado, porque quase sempre é consequência do primeiro.
- **Linha do erro.** É a do token inesperado, como no formato do enunciado. Quando o problema está antes (o `;` que falta no fim da linha anterior), a dica diz a linha certa e o trecho mostra as duas.
- **Química.** Espaços separam compostos mas não podem aparecer dentro de uma fórmula: `H2 O2` é erro, e não `H2O2`. A carga vem depois de `^` (`Na^+`), para não se confundir com o `+` que separa compostos.

## Arquivos

```text
src/minicomp.l   analisador léxico do MiniComp (Flex)
src/minicomp.y   gramática do MiniComp (Bison) e montagem da árvore
src/erros.c      mensagens de erro: token, esperados, dicas e trecho do código
src/ast.c        árvore sintática e sua impressão
src/fonte.c      leitura do arquivo e impressão de trechos com marcador
src/main.c       opções de linha de comando do minicomp
src/quimica.l    analisador léxico de fórmulas químicas (Flex)
src/quimica.y    gramática das fórmulas e equações (Bison) e programa quimica
tests/           casos de teste e o script que os executa
relatorio.pdf    relatório do trabalho
```

`make zip` gera o arquivo de entrega `projeto2-minicomp.zip` com fontes, testes, README e relatório. `make conflicts` roda o Bison com `-Wcounterexamples` para depurar a gramática caso ela passe a ter conflitos.
