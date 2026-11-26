// Chamadas dentro de chamadas, recursão e chamadas em condições.
int soma(int a, int b) {
    return a + b;
}

int dobro(int x) {
    return soma(x, x);
}

int fibonacci(int n) {
    if (n < 2) {
        return n;
    }
    return fibonacci(n - 1) + fibonacci(n - 2);
}

int mdc(int a, int b) {
    if (b == 0) {
        return a;
    }
    return mdc(b, a % b);
}

int main() {
    print(soma(2, soma(3, 4)));
    print(soma(soma(1, 2), soma(3, soma(4, 5))));
    print(dobro(dobro(dobro(1))));
    print(mdc(fibonacci(12), fibonacci(9)));
    if (mdc(soma(10, 2), dobro(3)) == 6 && fibonacci(soma(2, 3)) > 1) {
        print(soma(dobro(fibonacci(5)), -mdc(8, 12)));
    }
    return soma(0, 0);
}
