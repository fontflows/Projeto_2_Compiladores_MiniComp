// Corpos vazios e blocos soltos são permitidos pela gramática.
int nada() {
}

int main() {
    int x = 0;
    if (x) {
    }
    if (x) {
    } else {
    }
    while (x) {
    }
    {
        int y = 1;
        {
            {
                print(y);
            }
        }
    }
    {}
    return x;
}
