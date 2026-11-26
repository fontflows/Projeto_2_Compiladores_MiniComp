// "else if" encadeado, aceito como em C.
int classifica(int nota) {
    if (nota >= 90) {
        return 4;
    } else if (nota >= 70) {
        return 3;
    } else if (nota >= 50) {
        return 2;
    } else if (nota >= 0) {
        return 1;
    } else {
        return 0;
    }
}

int sinal(int x) {
    if (x > 0) {
        return 1;
    } else if (x < 0) {
        return -1;
    }
    return 0;
}

int main() {
    print(classifica(85));
    print(sinal(-7));
    return 0;
}
