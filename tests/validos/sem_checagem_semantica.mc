// A ordem das funções não importa para a sintaxe, e não há checagem de que
// uma função ou variável exista, nem do número de argumentos: isso seria
// análise semântica, que a especificação dispensa.
int a() {
    return b(1, 2, 3) + variavel_nao_declarada;
}

int main() {
    return a() + funcao_que_nao_existe();
}

int b(int x) {
    return x;
}
