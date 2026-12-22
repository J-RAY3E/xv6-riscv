#include "kernel/param.h"
#include "kernel/fcntl.h"
#include "kernel/types.h"
#include "kernel/riscv.h"
#include "user/user.h"
#include "kernel/vm.h"

#define SZ (2 * SPGSIZE)

void superpg_fork(void);
void superpg_free(void);
void superpg_align(void);
void superpg_split(void);
void superpg_fallback(void);
void superpg_fork_fallback(void);
void superpg_copy(void);

int
main(int argc, char *argv[])
{
  superpg_fork();
  superpg_free();
  superpg_align();
  superpg_split();
  superpg_fallback();
  superpg_fork_fallback();
  superpg_copy();
  printf("pgtbltest: all tests succeeded\n");
  exit(0);
}

char *testname = "???";

void
err(char *why)
{
  printf("pgtbltest: %s failed: %s, pid=%d\n", testname, why, getpid());
  exit(1);
}

void
supercheck(char *end)
{
  pte_t last_pte = 0;
  uint64 a = (uint64)end;
  uint64 s = SPGROUNDUP(a);

  for (; a < s; a += PGSIZE) {
    pte_t pte = (pte_t)pgpte((void *)a);
    if (pte == 0) {
      err("no pte");
    }
  }

  for (uint64 p = s; p < s + 512 * PGSIZE; p += PGSIZE) {
    pte_t pte = (pte_t)pgpte((void *)p);
    if (pte == 0)
      err("no pte");
    if ((uint64)last_pte != 0 && pte != last_pte) {
      err("pte different");
    }
    if ((pte & PTE_V) == 0 || (pte & PTE_R) == 0 || (pte & PTE_W) == 0) {
      err("pte wrong");
    }
    last_pte = pte;
  }

  for (int i = 0; i < 512 * PGSIZE; i += PGSIZE) {
    *(int *)(s + i) = i;
  }

  for (int i = 0; i < 512 * PGSIZE; i += PGSIZE) {
    if (*(int *)(s + i) != i)
      err("wrong value");
  }
}

void
superpg_fork()
{
  int pid;

  printf("superpg_fork starting\n");
  testname = "superpg_fork";

  char *end = sbrk(SZ);
  if (end == 0 || end == SBRK_ERROR)
    err("sbrk failed");

  // check if parent has super pages
  supercheck(end);
  if ((pid = fork()) < 0) {
    err("fork");
  } else if (pid == 0) {
    // check if child's address space has super pages
    supercheck(end);
    exit(0);
  } else {
    int status;
    wait(&status);
    if (status != 0) {
      err("child failed");
    }
  }

  // free super pages
  sbrk(-SZ);
  if ((pid = fork()) < 0) {
    err("fork");
  } else if (pid == 0) {
    // reference freed memory; this should result in page fault and
    // the kernel should kill the child.
    *(end + 1) = '9';
  } else {
    int status;
    wait(&status);
    if (status == 0) {
      err("child was able to reference free memory\n");
      exit(1);
    }
  }
  printf("superpg_fork: OK\n");
}

void
superpg_free()
{
  int pid;

  printf("superpg_free starting\n");
  testname = "superpg_free";

  uint64 orig = (uint64)sbrk(0);
  char *end = sbrk(SZ);
  if (end == 0 || end == SBRK_ERROR)
    err("sbrk failed");

  // free pages beyond a super page
  char *a = sbrk(0);
  uint64 s = SPGROUNDDOWN((uint64)a);
  sbrk(-((uint64)a - s));
  a = sbrk(0);

  pte_t pte1 = (pte_t)pgpte((void *)a - PGSIZE);
  pte_t pte2 = (pte_t)pgpte((void *)a - 2 * PGSIZE);
  if (pte1 != pte2) {
    err("not a super page");
  }

  // write to the last 8192-byte section of a super page
  *(a - PGSIZE + 1) = '8';
  *(a - 2 * PGSIZE + 1) = '9';

  // free last 4096 bytes of a super page
  sbrk(-PGSIZE);
  a = sbrk(0);

  if (*(a - PGSIZE + 1) != '9') {
    err("lost content after freeing part of super page");
  }

  if ((pid = fork()) < 0) {
    err("fork");
  } else if (pid == 0) {
    // the memory at address a shouldn't be in the child's address
    // space, since the parent freed it. The following reference
    // should result in page fault and the kernel should kill the
    // child.
    if (*(a + 1) == '9') {
      exit(0);
    }
  } else {
    int status;
    wait(&status);
    if (status == 0) {
      err("child was able to reference free memory\n");
      exit(1);
    }
  }

  pte1 = (pte_t)pgpte((void *)a);
  if (pte1 != 0) {
    err("pte for freed memory is valid");
  }

  s = SPGROUNDDOWN((uint64)a);
  for (; (uint64)a > s; a -= PGSIZE) {
    a = sbrk(-PGSIZE);
    pte1 = (pte_t)pgpte(sbrk(0));
    if (pte1 != 0) {
      err("page hasn't been freed");
    }
  }

  uint64 cur = (uint64)sbrk(0);
  if (cur > orig)
    sbrk(-(int)(cur - orig));
  if ((uint64)sbrk(0) != orig)
    err("failed to restore break");

  printf("superpg_free: OK\n");
}

static uint64
align_break(void)
{
  uint64 cur = (uint64)sbrk(0);
  uint64 aligned = SPGROUNDUP(cur);

  if (aligned != cur) {
    if (sbrk((int)(aligned - cur)) == SBRK_ERROR)
      err("sbrk align failed");
  }
  return (uint64)sbrk(0);
}

static void
restore_break(uint64 orig)
{
  uint64 cur = (uint64)sbrk(0);

  if (cur > orig) {
    if (sbrk(-(int)(cur - orig)) == SBRK_ERROR)
      err("sbrk restore failed");
  }
  if ((uint64)sbrk(0) != orig)
    err("failed to restore break");
}

void
superpg_align(void)
{
  printf("superpg_align starting\n");
  testname = "superpg_align";

  uint64 orig = (uint64)sbrk(0);

  // Create a non-empty 4 KiB prefix before the next 2 MiB boundary.
  if (sbrk(PGSIZE) == SBRK_ERROR)
    err("sbrk failed");
  uint64 old = (uint64)sbrk(0);
  uint64 boundary = SPGROUNDUP(old);
  if (boundary == old) {
    if (sbrk(PGSIZE) == SBRK_ERROR)
      err("sbrk failed");
    old = (uint64)sbrk(0);
    boundary = SPGROUNDUP(old);
  }

  uint64 total = (boundary - old) + SPGSIZE + PGSIZE;
  if (sbrk((int)total) == SBRK_ERROR)
    err("sbrk failed");

  // Prefix pages must be ordinary 4 KiB pages.
  uint64 first = PGROUNDUP(old);
  pte_t p0 = (pte_t)pgpte((void *)first);
  if (p0 == 0)
    err("no pte in prefix");
  if (first + PGSIZE < boundary) {
    pte_t p1 = (pte_t)pgpte((void *)(first + PGSIZE));
    if (p1 == 0)
      err("no pte in prefix");
    if (p0 == p1)
      err("prefix is not mapped with 4 KiB pages");
  }

  // The aligned middle block must be one 2 MiB leaf.
  pte_t huge = (pte_t)pgpte((void *)boundary);
  if (huge == 0)
    err("no pte for superpage");
  if ((huge & (PTE_V | PTE_R | PTE_W | PTE_U)) !=
      (PTE_V | PTE_R | PTE_W | PTE_U))
    err("wrong superpage flags");
  if (PTE2PA(huge) % SPGSIZE != 0)
    err("superpage pa is not aligned");
  for (int i = 1; i < 512; i++) {
    if ((pte_t)pgpte((void *)(boundary + (uint64)i * PGSIZE)) != huge)
      err("superpage pte is not shared");
  }

  // Tail page must be a regular page, not part of the superpage.
  pte_t tail = (pte_t)pgpte((void *)(boundary + SPGSIZE));
  if (tail == 0)
    err("no pte for tail page");
  if (tail == huge)
    err("tail page is mapped as superpage");

  char *b = (char *)boundary;
  b[0] = 'A';
  b[PGSIZE - 1] = 'B';
  b[PGSIZE] = 'C';
  b[SPGSIZE - 1] = 'D';
  *(char *)(boundary + SPGSIZE) = 'E';
  if (b[0] != 'A' || b[PGSIZE - 1] != 'B' || b[PGSIZE] != 'C' ||
      b[SPGSIZE - 1] != 'D' || *(char *)(boundary + SPGSIZE) != 'E')
    err("read/write failed");

  restore_break(orig);
  if (pgpte((void *)boundary) != 0)
    err("mapping is still present");
  printf("superpg_align: OK\n");
}

void
superpg_split(void)
{
  printf("superpg_split starting\n");
  testname = "superpg_split";

  uint64 orig = (uint64)sbrk(0);
  uint64 base = align_break();
  if (sbrk(SPGSIZE) == SBRK_ERROR)
    err("sbrk failed");

  pte_t huge = (pte_t)pgpte((void *)base);
  if (huge == 0)
    err("no pte for superpage");
  for (int i = 0; i < 512; i++) {
    if ((pte_t)pgpte((void *)(base + (uint64)i * PGSIZE)) != huge)
      err("not a superpage");
  }
  for (int i = 0; i < 512; i++)
    *(int *)(base + (uint64)i * PGSIZE) = i * 3 + 1;

  // Freeing one page splits the superpage into 512 ordinary pages.
  if (sbrk(-PGSIZE) == SBRK_ERROR)
    err("sbrk shrink failed");

  for (int i = 0; i < 511; i++) {
    if (*(int *)(base + (uint64)i * PGSIZE) != i * 3 + 1)
      err("lost content after split");
  }
  if (pgpte((void *)(base + 511 * PGSIZE)) != 0)
    err("freed page is still mapped");

  pte_t p0 = (pte_t)pgpte((void *)base);
  pte_t p1 = (pte_t)pgpte((void *)(base + PGSIZE));
  if (p0 == 0 || p1 == 0)
    err("missing pte after split");
  if (p0 == p1)
    err("superpage was not split");

  restore_break(orig);
  if (pgpte((void *)base) != 0)
    err("mapping is still present");
  printf("superpg_split: OK\n");
}

void
superpg_fallback(void)
{
  printf("superpg_fallback starting\n");
  testname = "superpg_fallback";

  uint64 orig = (uint64)sbrk(0);
  uint64 base = align_break();
  uint64 total = 5 * SPGSIZE;
  if (sbrk((int)total) == SBRK_ERROR)
    err("sbrk failed");

  // The pool has four 2 MiB blocks: the first four allocations are superpages.
  for (int b = 0; b < 4; b++) {
    uint64 va = base + (uint64)b * SPGSIZE;
    pte_t pte = (pte_t)pgpte((void *)va);
    if (pte == 0)
      err("no pte for superpage");
    if ((pte & (PTE_V | PTE_R | PTE_W | PTE_U)) !=
        (PTE_V | PTE_R | PTE_W | PTE_U))
      err("wrong superpage flags");
    if (PTE2PA(pte) % SPGSIZE != 0)
      err("superpage pa is not aligned");
    for (int i = 0; i < 512; i++) {
      if ((pte_t)pgpte((void *)(va + (uint64)i * PGSIZE)) != pte)
        err("expected superpage");
    }
  }

  // The fifth block cannot get a 2 MiB block and falls back to 4 KiB pages.
  uint64 fallback = base + 4 * SPGSIZE;
  pte_t p0 = (pte_t)pgpte((void *)fallback);
  if (p0 == 0)
    err("no pte for fallback block");
  for (int i = 1; i < 512; i++) {
    pte_t pi = (pte_t)pgpte((void *)(fallback + (uint64)i * PGSIZE));
    if (pi == 0)
      err("no pte in fallback block");
    if (pi == p0)
      err("fallback block is a superpage");
  }

  *(char *)(fallback + PGSIZE + 7) = 'F';
  if (*(char *)(fallback + PGSIZE + 7) != 'F')
    err("fallback read/write failed");

  restore_break(orig);
  if (pgpte((void *)base) != 0)
    err("mapping is still present");
  printf("superpg_fallback: OK\n");
}

void
superpg_fork_fallback(void)
{
  printf("superpg_fork_fallback starting\n");
  testname = "superpg_fork_fallback";

  uint64 orig = (uint64)sbrk(0);
  uint64 base = align_break();
  uint64 total = 4 * SPGSIZE;
  if (sbrk((int)total) == SBRK_ERROR)
    err("sbrk failed");

  // Occupy all four superpage blocks in the parent.
  for (int b = 0; b < 4; b++) {
    uint64 va = base + (uint64)b * SPGSIZE;
    pte_t pte = (pte_t)pgpte((void *)va);
    if (pte == 0)
      err("no pte for superpage");
    if (pte != (pte_t)pgpte((void *)(va + PGSIZE)))
      err("expected superpage");
    *(int *)va = 0x100 + b;
    *(int *)(va + SPGSIZE - PGSIZE) = 0x200 + b;
  }

  int pid = fork();
  if (pid < 0)
    err("fork");
  if (pid == 0) {
    for (int b = 0; b < 4; b++) {
      uint64 va = base + (uint64)b * SPGSIZE;
      if (*(int *)va != 0x100 + b ||
          *(int *)(va + SPGSIZE - PGSIZE) != 0x200 + b)
        err("child lost content");
      pte_t p0 = (pte_t)pgpte((void *)va);
      pte_t p1 = (pte_t)pgpte((void *)(va + PGSIZE));
      if (p0 == 0 || p1 == 0)
        err("child has no pte");
      if (p0 == p1)
        err("child got a superpage instead of fallback");
      if ((pte_t)pgpte((void *)(va + 2 * PGSIZE)) == p0)
        err("child fallback pages share pte");
      *(int *)va = 0x300 + b;
    }
    exit(0);
  }

  int status;
  wait(&status);
  if (status != 0)
    err("child failed");

  for (int b = 0; b < 4; b++) {
    uint64 va = base + (uint64)b * SPGSIZE;
    pte_t pte = (pte_t)pgpte((void *)va);
    if (pte == 0)
      err("parent has no pte");
    if (pte != (pte_t)pgpte((void *)(va + PGSIZE)))
      err("parent lost superpage");
    if (*(int *)va != 0x100 + b || *(int *)(va + SPGSIZE - PGSIZE) != 0x200 + b)
      err("parent content changed");
  }

  restore_break(orig);
  if (pgpte((void *)base) != 0)
    err("mapping is still present");
  printf("superpg_fork_fallback: OK\n");
}

void
superpg_copy(void)
{
  printf("superpg_copy starting\n");
  testname = "superpg_copy";

  uint64 orig = (uint64)sbrk(0);
  uint64 base = align_break();
  if (sbrk(SPGSIZE) == SBRK_ERROR)
    err("sbrk failed");

  if (pgpte((void *)base) != pgpte((void *)(base + PGSIZE)))
    err("not a superpage");

  char *src = (char *)(base + PGSIZE - 100);
  char *dst = (char *)(base + 7 * PGSIZE - 100);
  int len = 300;
  int fds[2];

  if (pipe(fds) != 0)
    err("pipe failed");
  for (int i = 0; i < len; i++)
    src[i] = (char)(i + 1);
  memset(dst, 0, len);

  if (write(fds[1], src, len) != len)
    err("write failed");
  if (read(fds[0], dst, len) != len)
    err("read failed");
  close(fds[0]);
  close(fds[1]);

  for (int i = 0; i < len; i++) {
    if (src[i] != dst[i])
      err("copy mismatch");
  }

  restore_break(orig);
  if (pgpte((void *)base) != 0)
    err("mapping is still present");
  printf("superpg_copy: OK\n");
}