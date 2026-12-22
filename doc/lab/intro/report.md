# ОТЧЁТ

**Федеральное государственное автономное образовательное учреждение высшего образования «Санкт-Петербургский национальный исследовательский университет информационных технологий, механики и оптики»**

Факультет программной инженерии и компьютерной техники

по лабораторной работе № 1

## «Введение в Xv6»

Pingpong, системные вызовы `dump` и `dump2`

- **Выполнил:** Жан Карло Кантунья Саласар
- **Группа:** P3320
- **Преподаватель:** Тюрин Иван Николаевич

Санкт-Петербург, 2026

---

## 1. Введение и задание

Цель работы — освоить обмен данными между процессами xv6 через каналы `pipe` и проследить полный путь системного вызова от пользовательской программы до ядра. Требуется:

- реализовать `user/pingpong.c`: родитель отправляет `ping`, ребёнок читает его, печатает `<pid>: got ping` и отвечает `pong`; родитель печатает ответ. Дополнительно — найти размер буфера канала, временно уменьшить его до 1 байта, проверить программу и вернуть исходное значение;
- добавить системный вызов `dump`, печатающий регистры `s2`—`s11` вызывающего процесса;
- добавить `dump2(pid, reg, value)`, читающий регистр другого процесса с проверкой прав и кодами ошибок `-1`…`-4`.

---

## 2. Pingpong: обмен через pipe

Программа создаёт два однонаправленных канала: `ptc` — от родителя к ребёнку, `ctp` — обратно. После `fork()` каждый процесс закрывает ненужные концы, чтобы корректно работали блокировки и EOF. Последовательность обменов показана на рисунке 1.

```mermaid
sequenceDiagram
    participant P as Родитель (PID 3)
    participant C as Дочерний процесс (PID 4)
    P->>P: pipe(ptc), pipe(ctp), fork()
    P->>C: write(len=5), write("ping", 5)
    Note over C: read len, read 5 байт<br/>4 got ping
    C->>P: write(len=5), write("pong", 5)
    Note over P: read len, read 5 байт<br/>3 got pong
    P->>P: wait(0)
    C->>C: exit(0)
```

**Рисунок 1.** Обмен сообщениями через каналы `ptc` и `ctp`; PID родителя 3, ребёнка 4.

**Таблица 1. Системные вызовы программы `pingpong`**

| Вызов | Аргументы | Назначение |
|---|---|---|
| `pipe` | `int fd[2]` | создаёт канал: `fd[0]` — чтение, `fd[1]` — запись |
| `fork` | — | создаёт дочерний процесс |
| `close` | `int fd` | закрывает неиспользуемый конец канала |
| `write` | `fd, buf, n` | запись в канал; возвращает число записанных байт (может быть меньше `n`), блокируется при заполнении буфера |
| `read` | `fd, buf, n` | чтение из канала; возвращает число прочитанных байт (может быть меньше `n`), блокируется на пустом канале |
| `getpid` | — | PID для строки вывода |
| `wait` | `int *status` | ожидает завершения ребёнка |
| `exit` | `int status` | завершает процесс |

### 2.1. Программа, протокол сообщений и размер буфера

Канал в xv6 — поток байтов без границ сообщений: `read` и `write` могут вернуть меньше запрошенного числа байт, особенно если буфер канала мал. Поэтому программа сначала передаёт длину сообщения (`int len`, 4 байта), а затем само сообщение вместе с завершающим нулём. Для записи и чтения используются циклы `write_all()` и `read_all()`, которые повторяют системный вызов, пока не переданы все `len` байт; `send_msg()` и `recv_msg()` инкапсулируют этот протокол.

```c
static int write_all(int fd, const void *buf, int n) {
  const char *p = buf;
  while (n > 0) {
    int w = write(fd, p, n);
    if (w <= 0) return -1;
    p += w; n -= w;
  }
  return 0;
}

static int read_all(int fd, void *buf, int n) {
  char *p = buf;
  while (n > 0) {
    int r = read(fd, p, n);
    if (r <= 0) return -1;
    p += r; n -= r;
  }
  return 0;
}

static int send_msg(int fd, const char *msg) {
  int len = strlen(msg) + 1;
  if (write_all(fd, &len, sizeof(len)) < 0) return -1;
  return write_all(fd, msg, len);
}

static int recv_msg(int fd, char *buf, int bufsize) {
  int len;
  if (read_all(fd, &len, sizeof(len)) < 0) return -1;
  if (len <= 0 || len > bufsize) return -1;
  return read_all(fd, buf, len);
}
```

**Листинг 1.** Протокол «длина → сообщение» и циклы полного чтения/записи в `user/pingpong.c`.

В `main()` родитель вызывает `send_msg(ptc[1], "ping")`, ребёнок — `recv_msg(ptc[0], buf, sizeof(buf))`, печатает `<pid> got ping` и отвечает `send_msg(ctp[1], "pong")`; родитель принимает ответ через `recv_msg(ctp[0], ...)`. При `PIPESIZE = 512` обмен проходит за один вызов на сообщение: длина 4 байта и строка 5 байт помещаются в буфер. При `PIPESIZE = 1` каждый `write`/`read` переносит только один байт: писатель блокируется на заполненном канале, читатель пробуждает его и дочитывает остаток в цикле, поэтому программа по-прежнему выводит `4 got ping` и `3 got pong`. После проверки значение `PIPESIZE` восстановлено в 512.

---

## 3. Системные вызовы: путь и аргументы

Пользовательская функция системного вызова генерируется `user/usys.pl` в `usys.S`: она загружает номер в `a7` и выполняет `ecall`. Трамплин `uservec` сохраняет регистры в `p->trapframe`, после чего `usertrap()` вызывает `syscall()`. Диспетчер читает номер из `trapframe->a7`, вызывает обработчик из `syscalls[]` и записывает результат в `trapframe->a0`; `userret` восстанавливает регистры и возвращает управление в пользовательский режим.

```mermaid
flowchart LR
    A["user.h / dump()"] --> B["usys.S<br/>li a7; ecall"]
    B --> C["uservec<br/>trapframe"]
    C --> D["usertrap / syscall()"]
    D --> E["syscalls[]<br/>sys_dump"]
    E --> F["proc.c<br/>dump()"]
    F -. "a0 = результат" .-> G["userret<br/>возврат в user mode"]
```

**Рисунок 2.** Путь вызова `dump`/`dump2`: от заглушки `usys.S` до обработчика и возврата через `a0`.

Аргументы системного вызова находятся в регистрах `a0`—`a5`, уже сохранённых в `trapframe` (таблица 2). Ядро читает их через `argraw`, `argint` и `argaddr`; `argaddr` лишь приводит значение к `uint64`, а корректность пользовательского указателя проверяется при `copyin`/`copyout`.

**Таблица 2. Регистры аргументов в `struct trapframe`**

| № | Регистр | Смещение | Назначение |
|---|---|---|---|
| 0 | `a0` | 112 | первый аргумент; после вызова — результат |
| 1 | `a1` | 120 | второй аргумент |
| 2 | `a2` | 128 | третий аргумент |
| 3 | `a3` | 136 | четвёртый аргумент |
| 4 | `a4` | 144 | пятый аргумент |
| 5 | `a5` | 152 | шестой аргумент |
| — | `a7` | 168 | номер системного вызова |

```c
static uint64 argraw(int n)
{
  struct proc *p = myproc();
  switch (n) {
  case 0: return p->trapframe->a0;
  case 1: return p->trapframe->a1;
  case 2: return p->trapframe->a2;
  case 3: return p->trapframe->a3;
  case 4: return p->trapframe->a4;
  case 5: return p->trapframe->a5;
  }
  panic("argraw");
}
void argint(int n, int *ip)   { *ip = argraw(n); }
void argaddr(int n, uint64 *ip) { *ip = argraw(n); }
```

**Листинг 2.** Чтение аргументов из `trapframe`.

Сама страница `trapframe` отображается по адресу `TRAPFRAME` (на страницу ниже `TRAMPOLINE`) и содержит не только пользовательские регистры, но и служебные поля `kernel_satp`, `kernel_sp`, `kernel_trap` и `kernel_hartid`. При входе в ядро `uservec` сохраняет регистры, а `userret` восстанавливает их; благодаря этому обработчик может читать аргументы из сохранённых `a0`—`a5` и записывать результат в `a0`, не вмешиваясь в регистры ядра.

**Таблица 3. Файлы, изменённые при интеграции `dump` и `dump2`**

| Файл | Изменение |
|---|---|
| `user/user.h` | объявления `void dump(void)` и `int dump2(int, int, uint64 *)` |
| `user/usys.pl` | `entry("dump")` и `entry("dump2")` |
| `kernel/syscall.h` | номера `SYS_dump = 25`, `SYS_dump2 = 26` |
| `kernel/syscall.c` | объявления обработчиков и записи в `syscalls[]` |
| `kernel/sysproc.c` | обработчики `sys_dump()` и `sys_dump2()` |
| `kernel/proc.c` | функции `dump()` и `proc_get_reg()` |
| `kernel/defs.h` | прототипы новых функций |

---

## 4. Системный вызов dump

`dump` не принимает аргументов и возвращает `0`. Вспомогательная функция `dump()` берёт `myproc()->trapframe`, собирает значения `s2`—`s11` в массив и печатает их одним циклом (листинг 3).

```c
void dump(void)
{
  struct proc *p = myproc();
  struct trapframe *tf = p->trapframe;
  const char *names[] = {"s2","s3","s4","s5","s6","s7","s8","s9","s10","s11"};
  uint64 values[] = {tf->s2,tf->s3,tf->s4,tf->s5,tf->s6,
                     tf->s7,tf->s8,tf->s9,tf->s10,tf->s11};
  for (int i = 0; i < 10; i++)
    printk("%s = %ld\n", names[i], values[i]);
}

uint64 sys_dump(void) { dump(); return 0; }
```

**Листинг 3.** Вывод регистров текущего процесса в `dump`.

`user/dumptests.c` выполняет четыре проверки: печать начального состояния и три ассемблерных теста с заранее заданными значениями регистров. Все значения совпали с ожидаемыми; в начальном состоянии часть регистров содержит `0x0505050505050505` — страница `trapframe` заполняется байтом `5` при `kalloc`. Фрагмент вывода:

```text
$ dumptests
dump syscall found. Start testing
...
s2 = 2147483647
s3 = -2147483648
...
4 tests were ran
```

---

## 5. Системный вызов dump2

`dump2(int pid, int reg, uint64 *value)` читает регистр `s2`—`s11` процесса `pid`. Разрешены собственные регистры и регистры прямых детей: условие доступа `p == caller || p->parent == caller`. Сначала захватывается `wait_lock`, затем `p->lock`, что защищает связь `p->parent` и исключает гонки. Проверки выполняются в порядке: существование процесса (`-2`), права (`-1`), диапазон регистра (`-3`); только затем читается значение и вызывается `copyout` (`-4`).

**Таблица 4. Коды возврата `dump2`**

| Код | Условие |
|---|---|
| `0` | значение прочитано и записано через `copyout` |
| `-1` | вызывающий не является целевым процессом или его прямым родителем |
| `-2` | процесс с указанным `pid` не существует |
| `-3` | номер регистра вне диапазона `2..11` |
| `-4` | `copyout` не смог записать значение по адресу |

```c
int proc_get_reg(int pid, int reg, uint64 *value)
{
  struct proc *caller = myproc(), *p;
  acquire(&wait_lock);
  for (p = proc; p < &proc[NPROC]; p++) {
    acquire(&p->lock);
    if (p->state != UNUSED && p->pid == pid) break;
    release(&p->lock);
  }
  if (p == &proc[NPROC]) { release(&wait_lock); return -2; }
  if (p != caller && p->parent != caller) {
    release(&p->lock); release(&wait_lock); return -1;
  }
  if (reg < 2 || reg > 11) {
    release(&p->lock); release(&wait_lock); return -3;
  }
  struct trapframe *tf = p->trapframe;
  uint64 v[] = {tf->s2,tf->s3,tf->s4,tf->s5,tf->s6,
                tf->s7,tf->s8,tf->s9,tf->s10,tf->s11};
  *value = v[reg - 2];
  release(&p->lock); release(&wait_lock);
  return 0;
}

uint64 sys_dump2(void)
{
  int pid, reg; uint64 dst, value;
  struct proc *caller = myproc();
  argint(0, &pid); argint(1, &reg); argaddr(2, &dst);
  int r = proc_get_reg(pid, reg, &value);
  if (r < 0) return r;
  if (copyout(caller->pagetable, caller->sz, dst,
              (char *)&value, sizeof(value)) < 0) return -4;
  return 0;
}
```

**Листинг 4.** Проверка прав, чтение регистра и `copyout` в `dump2`.

`user/dump2tests.c` проверяет чтение регистров ребёнка, собственных регистров и все четыре ошибки: несуществующий PID (`-2`), чтение регистров родителя ребёнком (`-1`), неверный номер регистра (`-3`) и некорректный адрес (`-4`). Все проверки пройдены:

```text
$ dump2tests
dump2 syscall found. Start testing
test 1 started
[SUCCESS] test 1 passed
test 2 started
[SUCCESS] test 2 passed
test 3 started
[SUCCESS] test 3 passed
test 4 started
[INFO] testing nonexisting proccess
[OK] nonexisting proccess
[INFO] testing illegal access to registers
[OK] illegal access to registers
[INFO] testing incorrect number of register
[OK] incorrect number of register
[INFO] testing invalid memory address
[OK] invalid memory address
[SUCCESS] test 4 passed
4 tests were run. 4 tests passed
```

---

## 6. Сборка и итоги

Сборка выполняется целью `make qemu`; программа `pingpong` добавлена в `UPROGS` в `Makefile`, а `dumptests` и `dump2tests` уже входят в образ. Программы запускаются из оболочки xv6 по именам.

**Таблица 5. Итоги проверки**

| Проверка | Результат |
|---|---|
| `pingpong` | `4 got ping`, `3 got pong` |
| `pingpong`, `PIPESIZE = 1` | `4 got ping`, `3 got pong` (передача по одному байту); значение 512 восстановлено |
| `dumptests` | 4 теста выполнены, значения совпали |
| `dump2tests` | 4 теста пройдены, коды `-1`…`-4` проверены |

В работе освоены `fork`, `pipe`, закрытие дескрипторов и полный путь системного вызова. Показано, что `pipe` — поток байтов без границ сообщений, поэтому для корректной работы при `PIPESIZE = 1` используется передача длины сообщения и циклы дочитывания/дозаписи. Также показано, что `trapframe` хранит регистры пользовательского процесса и используется для чтения аргументов и возврата значения через `a0`. Реализованы `dump` и `dump2` с проверкой родства, диапазона регистра и корректности адреса через `copyout`; все тесты пройдены.

---

## Список литературы

1. R. Cox, F. Kaashoek, R. Morris. *xv6: a simple, Unix-like teaching operating system*. URL: <https://pdos.csail.mit.edu/6.828/2021/xv6/book-riscv-rev2.pdf>
2. *The RISC-V Instruction Set Manual, Volume II: Privileged Architecture*. URL: <https://riscv.org/technical/specifications/>
3. Материалы курса «Операционные системы». Санкт-Петербург: ИТМО, 2026.
