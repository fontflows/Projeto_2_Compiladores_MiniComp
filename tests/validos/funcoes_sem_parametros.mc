// Funções sem parâmetros, chamadas como comando e dentro de expressões.
int zero() {
    return 0;
}

int um() {
    return 1;
}

int aviso() {
    print(42);
    return zero();
}

int main() {
    aviso();
    print(um() + um());
    return zero();
}
