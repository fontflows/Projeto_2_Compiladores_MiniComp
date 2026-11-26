// Um operador de cada nível, do mais fraco ao mais forte:
// ||  &&  == !=  < > <= >=  + -  * / %  unários
int main() {
    print(a || b && c == d < e + f * -g);
    print(-g * f + e < d == c && b || a);
    print(!a && b);
    print(!(a && b));
    print(-a * b);
    print(-(a * b));
    print(a < b == c > d);
    return 0;
}
