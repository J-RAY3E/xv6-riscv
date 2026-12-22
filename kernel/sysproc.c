#include "types.h"
#include "riscv.h"
#include "defs.h"
#include "param.h"
#include "memlayout.h"
#include "spinlock.h"
#include "proc.h"
#include "vm.h"

uint64
sys_exit(void)
{
  int n;
  argint(0, &n);
  kexit(n);
  return 0; // not reached
}

uint64
sys_getpid(void)
{
  return myproc()->pid;
}

uint64
sys_fork(void)
{
  return kfork();
}

uint64
sys_wait(void)
{
  uint64 p;
  argaddr(0, &p);
  return kwait(p);
}

uint64
sys_sbrk(void)
{
  uint64 addr;
  int t;
  int n;

  argint(0, &n);
  argint(1, &t);
  addr = myproc()->sz;

  if (t == SBRK_EAGER || n < 0) {
    if (growproc(n) < 0) {
      return -1;
    }
  } else {
    // Lazily allocate memory for this process: increase its memory
    // size but don't allocate memory. If the processes uses the
    // memory, vmfault() will allocate it.
    if (addr + n < addr)
      return -1;
    if (addr + n > TRAPFRAME)
      return -1;
    myproc()->sz += n;
  }
  return addr;
}

uint64
sys_pause(void)
{
  int n;
  uint ticks0;

  argint(0, &n);
  if (n < 0)
    n = 0;
  acquire(&tickslock);
  ticks0 = ticks;
  while (ticks - ticks0 < n) {
    if (killed(myproc())) {
      release(&tickslock);
      return -1;
    }
    sleep_prepare(&ticks);
    release(&tickslock);
    sleep();
    acquire(&tickslock);
  }
  release(&tickslock);
  return 0;
}

uint64
sys_kill(void)
{
  int pid;

  argint(0, &pid);
  return kkill(pid);
}

// return how many clock tick interrupts have occurred
// since start.
uint64
sys_uptime(void)
{
  uint xticks;

  acquire(&tickslock);
  xticks = ticks;
  release(&tickslock);
  return xticks;
}

//
uint64
sys_pgpte(void)
{
  uint64 va;
  int level;
  argaddr(0, &va);

  struct proc *p = myproc();

  pte_t *pte = walk_level(p->pagetable, va, &level);

  if (pte == 0 || (*pte & PTE_V) == 0)
    return 0;

  return *pte;
}

uint64
sys_print_pgtbl(void)
{

  struct proc *p = myproc();
  vmprint(p->pagetable, 0);

  return 0;
}

uint64
sys_dump(void)
{
  dump();
  return 0;
}

uint64
sys_dump2(void)
{
  int pid, reg;
  uint64 user_dst, value;
  struct proc *caller = myproc();

  argint(0, &pid);
  argint(1, &reg);
  argaddr(2, &user_dst);

  int result = proc_get_reg(pid, reg, &value);
  if (result < 0)
    return result;

  if (copyout(caller->pagetable, caller->sz, user_dst, (char *)&value,
              sizeof(value)) < 0)
    return -4;

  return 0;
}
