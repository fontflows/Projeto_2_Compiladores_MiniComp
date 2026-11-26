// Um comando de cada tipo.
int f(int a, int b) {
    int x;
    int y = a + 1;
    x = f(y, b);
    if (x > 0) {
        print(x);
    } else if (x < 0) {
        print(-x);
    } else {
        {
            g();
        }
    }
    while (x) {
        x = x - 1;
    }
    return x;
}
