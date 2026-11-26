// As expressões da seção 4.4 do enunciado e outras com vários níveis de
// precedência. A forma como cada uma é agrupada aparece com --arvore.
int soma(int a, int b) {
    return a + b;
}

int fatorial(int n) {
    if (n <= 1) {
        return 1;
    }
    return n * fatorial(n - 1);
}

int main() {
    int a = 2;
    int b = 3;
    int n = 4;
    int x = 1;
    int y = 5;
    int r;

    r = a + b * 3;
    r = (a + b) * 3;
    r = x > 0 && y < 10;
    r = soma(a, b) * 2;
    r = soma(2, soma(3, 4));
    r = fatorial(n - 1) + 5;

    r = a - b - x;
    r = a * b / x % y;
    r = a + b * x - y / n % 2;
    r = -a * -b;
    r = !x || y && !(a == b);
    r = a < b == x >= y;
    r = a != b || x <= y && y > n;
    r = ((((a))));
    r = -(-(-a));
    r = !!x;
    return r;
}
