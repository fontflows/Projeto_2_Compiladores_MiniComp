// Uma constante maior que o maior int gera um aviso, mas o programa
// continua sintaticamente correto.
int main() {
    int maximo = 2147483647;
    int grande = 2147483648;
    return maximo + grande;
}
