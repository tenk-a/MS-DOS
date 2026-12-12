// patch_vsync.c: copy DOS .exe files without the wait for the VGA vertical
// blank (IN 3DAh).  usage: patch_vsync SRC_DIR DST_DIR
#include <dirent.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

static void die(char const* msg, char const* arg)
{
    fprintf(stderr, "patch_vsync: %s %s\n", msg, arg);
    exit(1);
}

static char* join(char const* dir, char const* name)
{
    char* p = (char*)malloc(strlen(dir) + strlen(name) + 2);

    if (!p)
        die("no memory", "");
    strcpy(p, dir);
    strcat(p, "/");
    strcat(p, name);
    return p;
}

static int patch(unsigned char* b, long n)
{
    long i = 0;
    int c = 0;

    while (i + 10 <= n) {
        if (b[i] == 0xB8 && b[i + 1] == 0xDA && b[i + 2] == 0x03 && b[i + 3] == 0xE8 && b[i + 6] == 0xA8 &&
            b[i + 7] == 0x08 && (b[i + 8] == 0x74 || b[i + 8] == 0x75) && b[i + 9] == 0xF6) {
            b[i + 8] = 0x90;
            b[i + 9] = 0x90;
            c++;
            i += 10;
        } else {
            i++;
        }
    }
    return c;
}

static void copy(char const* src, char const* dst, char const* name)
{
    char* in = join(src, name);
    char* out = join(dst, name);
    FILE* fp = fopen(in, "rb");
    unsigned char* b;
    long n;

    if (!fp)
        die("cannot open", in);
    fseek(fp, 0, SEEK_END);
    n = ftell(fp);
    fseek(fp, 0, SEEK_SET);
    b = (unsigned char*)malloc(n + 1);
    if (!b || (long)fread(b, 1, n, fp) != n)
        die("cannot read", in);
    fclose(fp);
    printf("%s %d\n", name, patch(b, n));
    fp = fopen(out, "wb");
    if (!fp || (long)fwrite(b, 1, n, fp) != n)
        die("cannot write", out);
    fclose(fp);
    free(b);
    free(in);
    free(out);
}

int main(int argc, char** argv)
{
    DIR* d;
    struct dirent* e;
    size_t n;

    if (argc != 3) {
        fprintf(stderr, "usage: patch_vsync SRC_DIR DST_DIR\n");
        return 1;
    }
    mkdir(argv[2], 0777);
    d = opendir(argv[1]);
    if (!d)
        die("cannot open", argv[1]);
    while ((e = readdir(d)) != NULL) {
        n = strlen(e->d_name);
        if (n > 4 && strcmp(e->d_name + n - 4, ".exe") == 0)
            copy(argv[1], argv[2], e->d_name);
    }
    closedir(d);
    return 0;
}
