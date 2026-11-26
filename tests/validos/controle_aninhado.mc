// Estruturas de controle aninhadas: while dentro de if dentro de while etc.
int primo(int n) {
    int d = 2;
    if (n < 2) {
        return 0;
    }
    while (d * d <= n) {
        if (n % d == 0) {
            return 0;
        }
        d = d + 1;
    }
    return 1;
}

int main() {
    int i = 0;
    int j;
    while (i < 5) {
        j = 0;
        while (j < 5) {
            if (i == j) {
                print(1);
            } else {
                if (i < j) {
                    while (j < i + 2) {
                        if (primo(i + j)) {
                            print(i + j);
                        }
                        j = j + 1;
                    }
                } else {
                    print(0);
                }
            }
            j = j + 1;
        }
        i = i + 1;
    }
    return 0;
}
