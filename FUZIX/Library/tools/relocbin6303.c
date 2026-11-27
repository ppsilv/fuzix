#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
#include <unistd.h>

/*
 *	This is a close relative of the kernel binman but produces
 *	user space binaries and doesn't have common packing magic or all
 *	the magic segments in the kernel
 *
 *	Our input is
 *	file 1:	linked at 0x100 DP = 0
 *	file 2: linked at 0x200 DP = 2
 *
 *	A maximum of 255 DP entries is permitted (and most systems can't fit
 *	that). The relocation data is handled in the usual way.
 */

static uint8_t buf[65536];
static uint8_t bufb[65536];

/* The relocation table is written into the BSS area of the image, so a
   pathological input must not be able to run off the end of the buffer. */
static void putrel(uint8_t **pp, uint8_t v)
{
  if (*pp >= buf + sizeof(buf)) {
    fprintf(stderr, "Relocation table overflows the image\n");
    exit(1);
  }
  *(*pp)++ = v;
}
static int32_t bsize, csize, dsize;
static uint16_t numdp;

static void sweep_relocations(void)
{
  /* We link at 0x0100 and 0x0200. Do not relocate the header except for
     the sig vector. In order to identify DP relocations we generate those at
     0 and 2 base. Thus an offset of 2 is a DP ref, an offset of 1 is a 16bit
     high byte ref and any other difference is badness */
  uint8_t *base = buf + 0x10;
  uint8_t *base2 = bufb + 0x10;
  uint8_t *relbase = buf + csize + dsize; /* write relocs into BSS head */
  uint8_t *relptr = relbase;
  int relsize;
  int len = csize + dsize - 0x10;
  int pos = 0x10;
  int lastrel = 0;

  /* Magic fudge. We will patch the relocation base into 0x12/0x13 which is
     currently zero in both cases. We want to relocate it so our loader is
     cleaner */
  bufb[0x12] = 0x01;	/* Force a relocation */

  /* Relocate zero page entries first */
  while(len--) {
    if (*base == *base2) {
      base++;
      base2++;
      pos++;
      continue;
    }
    /* Code/Data reloc - ignore this pass */
    if (*base == *base2 - 1) {
      base++;
      base2++;
      pos++;
      continue;
    }
    if (*base == *base2 - 2) {
      int diff = pos - lastrel;

      /* Track the highest DP reloc we see - it's zero based so this
         in turn gives us the limit. Add one because we can do 16bit
         access to dp and 1 to get size from offset */
      if (numdp < *base)
        numdp = *base + 2;
      /* 1 - 254 skip that many and reloc, 255 move on 254, 0 end */
      while(diff > 254) {
          diff -= 254;
          putrel(&relptr, 255);
      }
      putrel(&relptr, diff);
      lastrel = pos;
      pos++;
      base++;
      base2++;
      continue;
    }
    fprintf(stderr, "Bad relocation at %x (%02X:%02X:%02X v %02X:%02X:%02x)\n", pos,
      base[-1], *base, base[1], base2[-1], *base2, base2[1]);
    fprintf(stderr, "base2 - bufb = %x base-buf = %x\n",
      (unsigned int)(base2-bufb), (unsigned int)(base-buf));
    exit(1);
  }
  /* End marker */
  putrel(&relptr, 0);
  
  pos = 0x10;
  lastrel = 0;
  len = csize + dsize - 0x10;
  base = buf + 0x10;
  base2 = bufb + 0x10;

  /* Relocation table two is the code/data references */
  while(len--) {
    if (*base == *base2) {
      base++;
      base2++;
      pos++;
      continue;
    }
    /* We shift the binary by 0x100 and the DP by two so we can find both */
    if (*base == *base2 - 2) {
      base++;
      base2++;
      pos++;
      continue;
    }
    if (*base == *base2 - 1) {
      int diff = pos - lastrel;
      /* 1 - 254 skip that many and reloc, 255 move on 254, 0 end */
      while(diff > 254) {
          diff -= 254;
          putrel(&relptr, 255);
      }
      putrel(&relptr, diff);
      lastrel = pos;
      pos++;
      (*base)--;	/* 0 base */
      base++;
      base2++;
      continue;
    }
    fprintf(stderr, "Bad relocation at %x (%02X:%02X:%02X v %02X:%02X:%02x)\n", pos,
      base[-1], *base, base[1], base2[-1], *base2, base2[1]);
    fprintf(stderr, "base2 - bufb = %x base-buf = %x\n",
      (unsigned int)(base2-bufb), (unsigned int)(base-buf));
    exit(1);
  }
  putrel(&relptr, 0x00);
  relsize = relptr - relbase;
  /* In effect move the relocations from BSS into DATA */
  dsize += relsize;
  bsize -= relsize;
  /* Corner case - more relocations than data - grow the object size slightly */
  if (bsize < 0)
    bsize = 0;
}

int main(int argc, char *argv[])
{
  FILE *bin;
  size_t n1, n2;
  uint8_t *bp;
  uint16_t relbase;

  if (argc != 4) {
    fprintf(stderr, "%s: <binary1> <binary2> <output>\n", argv[0]);
    exit(1);
  }

  bin = fopen(argv[1], "r");
  if (bin == NULL) {
    perror(argv[1]);
    exit(1);
  }
  n1 = 0;
  if (fseek(bin, 0x100, SEEK_SET) == 0)
    n1 = fread(buf, 1, 0xFF00, bin);
  if (n1 == 0) {
    fprintf(stderr, "%s: read error on %s\n", argv[0], argv[1]);
    exit(1);
  }
  fclose(bin);
  bin = fopen(argv[2], "r");
  if (bin == NULL) {
    perror(argv[2]);
    exit(1);
  }
  n2 = 0;
  if (fseek(bin, 0x200, SEEK_SET) == 0)
    n2 = fread(bufb, 1, 0xFE00, bin);
  if (n2 == 0) {
    fprintf(stderr, "%s: read error on %s\n", argv[0], argv[2]);
    exit(1);
  }
  fclose(bin);
  
  bin = fopen(argv[3], "w");
  if (bin == NULL) {
    perror(argv[3]);
    exit(1);
  }

  /* Work out sizes from the binary */
  csize = buf[7] + 256 * buf[6];
  dsize = buf[9] + 256 * buf[8];
  bsize = buf[11] + 256 * buf[10];

  /* The sizes come from the file, so they cannot be trusted: too small
     and the sweep length underflows, too large and it runs off the
     buffer. A short read is not an error return and is caught here too. */
  if ((buf[0] << 8 | buf[1]) != 0x80A8 ||
      (bufb[0] << 8 | bufb[1]) != 0x80A8 ||
      csize < 0x10 || csize + dsize > (int)sizeof(buf) ||
      n1 < (size_t)csize + dsize || n2 < (size_t)csize + dsize) {
    fprintf(stderr, "%s: bad or truncated image\n", argv[0]);
    exit(1);
  }

  /* Offset to start of BSS before adjustment */
  relbase = csize + dsize;

  /* Compute the relocations */
  sweep_relocations();
  
  /* Modify the existing binary header. We touch only the data/bss size */
  buf[4] = 0;	/* Relocatable */
  buf[8] = dsize >> 8;
  buf[9] = dsize;
  buf[10] = bsize >> 8;
  buf[11] = bsize;
  /* We calculate this as it's not known beforehand */
  buf[15] = numdp;
  /* User 16/17 are reserved already for signal vector */
  buf[18] = relbase >> 8;
  buf[19] = relbase;
  
  /* Write out everything that is data, omit everything that will 
     be zapped */
  if (fwrite(buf, csize + dsize, 1, bin) != 1) {
   perror(argv[3]);
   exit(1);
  }
  if (fclose(bin) != 0) {
   perror(argv[3]);
   exit(1);
  }
//  printf("%s: %d bytes, DP size %d.\n", argv[3], csize + dsize, numdp);
  exit(0);
}
