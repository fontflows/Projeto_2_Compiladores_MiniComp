// Identificadores parecidos com palavras reservadas continuam sendo nomes.
int printf(int x) {
    return x;
}

int main() {
    int iff = 1;
    int whilex = 2;
    int int2 = 3;
    int _ = 4;
    int _tmp_9 = 5;
    int Return = 6;
    int PRINT = 7;
    int var_com_nome_bem_comprido_123 = 8;
    print(printf(iff + whilex + int2 + _ + _tmp_9 + Return + PRINT + var_com_nome_bem_comprido_123));
    return 0;
}
