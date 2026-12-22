#include "kernel/types.h"
#include "kernel/stat.h"
#include "user/user.h"
#include "kernel/riscv.h"

void
print_pgtbl_test(void)
{
  uint64 va;
  pte_t pte;

  for (va = 0; va < 10 * PGSIZE; va += PGSIZE) {
    pte = pgpte((void *)va);

    uint64 pa = (pte != 0) ? PTE2PA(pte) : 0;
    uint perm = (pte != 0) ? PTE_FLAGS(pte) : 0;

    printf("va %lx pte 0x%lx pa 0x%lx perm 0x%x\n", va, pte, pa, perm);
  }

  for (va = MAXVA - 10 * PGSIZE; va != 0 && va < MAXVA; va += PGSIZE) {
    pte = pgpte((void *)va);

    uint64 pa = (pte != 0) ? PTE2PA(pte) : 0;
    uint perm = (pte != 0) ? PTE_FLAGS(pte) : 0;

    printf("va 0x%lx pte 0x%lx pa 0x%lx perm 0x%x\n", va, pte, pa, perm);
  }
}

int
main(int argc, char *argv[])
{

  print_pgtbl_test();
  printf("\n\nThis is the pid of the process %d == %d\n", ugetpid(), getpid());
  print_pgtbl();
  exit(0);
}