// Funções com 1 a 6 parâmetros e chamadas com o mesmo número de argumentos.
int id(int a) {
    return a;
}

int soma2(int a, int b) {
    return a + b;
}

int soma3(int a, int b, int c) {
    return a + b + c;
}

int media4(int a, int b, int c, int d) {
    return (a + b + c + d) / 4;
}

int polinomio(int x, int a, int b, int c, int d, int e) {
    return a * x * x * x * x + b * x * x * x + c * x * x + d * x + e;
}

int main() {
    print(id(7));
    print(soma2(1, 2));
    print(soma3(1, 2, 3));
    print(media4(10, 20, 30, 40));
    print(polinomio(2, 1, 0, -3, 5, 8));
    return 0;
}
