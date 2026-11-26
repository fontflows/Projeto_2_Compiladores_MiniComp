// Operadores unários '-' e '!', inclusive repetidos e combinados.
int neg(int x) {
    return -x;
}

int main() {
    int a = -5;
    int b = - 5;
    int c = - -a;
    int d = -(-a);
    int e = !a;
    int f = !!a;
    int g = !(a > 0 && b < 0);
    int h = -neg(-a);
    int i = -a * -b - -c;
    print(!-!-a);
    return a + b + c + d + e + f + g + h + i;
}
