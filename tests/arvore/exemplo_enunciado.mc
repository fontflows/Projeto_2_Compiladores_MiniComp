int soma(int a, int b) {
    return a + b;
}

int fatorial(int n) {
    int resultado = 1;

    while (n > 1) {
        resultado = resultado * n;
        n = n - 1;
    }

    return resultado;
}

int maior(int x, int y) {
    if (x > y) {
        return x;
    } else {
        return y;
    }
}

int main() {
    int a = 5;
    int b = 3;
    int resultado;

    resultado = soma(a, b);
    print(resultado);

    print(fatorial(a));

    if (a > b) {
        print(maior(a, b));
    }

    return 0;
}
