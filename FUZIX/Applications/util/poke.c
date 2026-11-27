/*
 *	Sometimes it's useful for working on real hardware to be able
 *	to prod memory directly, at least as root
 */

#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>

static int memfd = -1;

static void open_memfd(int f)
{
    if (memfd == -1) {
        memfd = open("/dev/mem", f);
        if (memfd == -1) {
            perror("/dev/mem");
            exit(1);
        }
    }
}

static void poke(unsigned long addr, uint8_t v)
{
        open_memfd(O_RDWR);
        if (lseek(memfd, addr, SEEK_SET) < 0 ||
            write(memfd, &v, 1) != 1) {
            perror("write");
            exit(1);
        }
        close(memfd);
}

static uint8_t peek(unsigned long addr)
{
    uint8_t v;
    open_memfd(O_RDONLY);
    if (lseek(memfd, addr, SEEK_SET) < 0 ||
        read(memfd, &v, 1) != 1) {
            perror("read");
            exit(1);
    }
    close(memfd);
    return v;
}

void usage()
{
    fprintf(stderr, "poke [addr] [va] ...\npeek [addr]\n");
    exit(1);
}

/* TODO: -x hex out option */
int main(int argc, char *argv[])
{
    char *t = *argv++;
    char *p = strchr(t, '/');
    unsigned long addr;
    uint8_t val;

    if (p == NULL)
        p = t;
    else
        p++;

    if (*argv == NULL)
        usage();

    addr = strtoul(*argv, &t, 0);
    if (t == *argv)
        usage();

    if (strcmp(p, "peek") == 0) {
        if (argv[1])
            usage();
        printf("%u\n", peek(addr));
        return 0;
    }
    if (*t == ',') {
        val = strtoul(p + 1, &t, 0);
        if (*t)
            usage();
        poke(addr, val);
        addr++;
        argv++;
    }
    while(*argv) {
        val = strtoul(*argv++, &t, 0);
        if (*t)
            usage();
        poke(addr, val);
    }
    return 0;
}

