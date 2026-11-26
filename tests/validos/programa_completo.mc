/*
 * Um programa maior, com várias funções que usam todos os recursos da
 * linguagem: números primos, potência, Collatz e soma de dígitos.
 */

int eh_primo(int n) {
    int d;
    if (n < 2) {
        return 0;
    }
    d = 2;
    while (d * d <= n) {
        if (n % d == 0) {
            return 0;
        }
        d = d + 1;
    }
    return 1;
}

int potencia(int base, int expoente) {
    if (expoente == 0) {
        return 1;
    } else if (expoente % 2 == 0) {
        int metade = potencia(base, expoente / 2);
        return metade * metade;
    } else {
        return base * potencia(base, expoente - 1);
    }
}

int passos_collatz(int n) {
    int passos = 0;
    while (n != 1) {
        if (n % 2 == 0) {
            n = n / 2;
        } else {
            n = 3 * n + 1;
        }
        passos = passos + 1;
    }
    return passos;
}

int soma_digitos(int n) {
    int s = 0;
    if (n < 0) {
        n = -n;
    }
    while (n > 0) {
        s = s + n % 10;
        n = n / 10;
    }
    return s;
}

int main() {
    int i = 1;
    int primos = 0;
    while (i <= 100) {
        if (eh_primo(i) && !(i == 2 || i == 5)) {
            primos = primos + 1;
        }
        i = i + 1;
    }
    print(primos);
    print(potencia(2, 10));
    print(passos_collatz(27));
    print(soma_digitos(-12345));
    return 0;
}
