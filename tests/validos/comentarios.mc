// Comentário de linha no início
/* Comentário de bloco
   em várias linhas, com * e / soltos: 2 * 3 / 4
   e até um // dentro dele */
int main() { // comentário depois do token
    int /* no meio da declaração */ x = 1;
    /**/
    /***/
    /* ** / * */
    x = x /* entre operandos */ + 1;
    // print(x) comentado: não é analisado
    return x; /* comentário no fim da linha */
}
// comentário na última linha, sem quebra de linha no fim