// Physical memory allocator, for user processes,
// kernel stacks, page-table pages,
// and pipe buffers. Allocates whole 4096-byte pages.

#include "types.h"
#include "param.h"
#include "memlayout.h"
#include "spinlock.h"
#include "riscv.h"
#include "defs.h"

void freerange(void *pa_start, void *pa_end);
void supfreerange(void *pa_start, void *pa_end);

extern char end[]; // first address after kernel.
                   // defined by kernel.ld.

struct run {
  struct run *next;
};

// We define the struct list for normal pages and superpages
struct {
  struct spinlock lock;
  struct run *freelist;
} kmem, supkmem;

void
kinit()
{
  initlock(&kmem.lock, "kmem");
  initlock(&supkmem.lock, "supkmem");

  supfreerange((void *)SPGSTART, (void *)PHYSTOP);
  freerange(end, (void *)SPGSTART);
}

void
freerange(void *pa_start, void *pa_end)
{
  char *p;
  p = (char *)PGROUNDUP((uint64)pa_start);
  for (; p + PGSIZE <= (char *)pa_end; p += PGSIZE)
    kfree(p);
}

void
supfreerange(void *pa_start, void *pa_end)
{
  char *p;
  p = (char *)SPGROUNDUP((uint64)pa_start);
  for (; p + SPGSIZE <= (char *)pa_end; p += SPGSIZE)
    supkfree(p);
}

// Free the page of physical memory pointed at by pa,
// which normally should have been returned by a
// call to kalloc().  (The exception is when
// initializing the allocator; see kinit above.)
void
kfree(void *pa)
{
  struct run *r;

  if (((uint64)pa % PGSIZE) != 0 || (char *)pa < end || (uint64)pa >= SPGSTART)
    panic("kfree");

  // Fill with junk to catch dangling refs.
  memset(pa, 1, PGSIZE);

  r = (struct run *)pa;

  acquire(&kmem.lock);
  r->next = kmem.freelist;
  kmem.freelist = r;
  release(&kmem.lock);
}

void
supkfree(void *pa)
{
  struct run *r;

  if (((uint64)pa % SPGSIZE) != 0 || (uint64)pa < SPGSTART ||
      (uint64)pa >= PHYSTOP)
    panic("kfree");

  // Fill with junk to catch dangling refs.
  memset(pa, 1, SPGSIZE);

  r = (struct run *)pa;

  acquire(&supkmem.lock);
  r->next = supkmem.freelist;
  supkmem.freelist = r;
  release(&supkmem.lock);
}

// Allocate one 4096-byte page of physical memory.
// Returns a pointer that the kernel can use.
// Returns 0 if the memory cannot be allocated.
void *
kalloc(void)
{
  struct run *r;

  acquire(&kmem.lock);
  r = kmem.freelist;
  if (r)
    kmem.freelist = r->next;
  release(&kmem.lock);

  if (r)
    memset((char *)r, 5, PGSIZE); // fill with junk
  return (void *)r;
}

void *
supkalloc(void)
{

  struct run *r;

  acquire(&supkmem.lock);
  r = supkmem.freelist;
  if (r)
    supkmem.freelist = r->next;
  release(&supkmem.lock);
  if (r)
    memset((char *)r, 5, SPGSIZE);
  return (void *)r;
}