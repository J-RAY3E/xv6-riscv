// ============================================================
// Краткий отчёт по лабораторной работе «Введение в Xv6»
// Pingpong, системные вызовы dump/dump2, trapframe и аргументы.
// ============================================================

#set document(
  title: "Введение в Xv6: pingpong, dump и dump2",
  author: "Жан Карло Кантунья Саласар",
)

#set page(paper: "a4", margin: (left: 15mm, right: 15mm, top: 14mm, bottom: 13mm))
#set text(font: "Noto Serif", size: 10.5pt, lang: "ru")

#set raw(theme: none)
#show raw: set text(font: "Noto Sans Mono")
#show raw.where(block: true): it => block(
  width: 100%,
  fill: luma(245),
  stroke: 0.5pt + luma(190),
  inset: (x: 7pt, y: 5pt),
  radius: 2pt,
  above: 2pt,
  below: 2pt,
)[
  #set text(size: 7.4pt, lang: "en")
  #set par(leading: 0.36em)
  #align(left)[#it]
]

#set par(first-line-indent: 0cm, justify: true, leading: 0.6em, spacing: 0.6em)
#set list(indent: 1.3em, body-indent: 0.5em, spacing: 0.2em)
#set enum(indent: 1.3em, body-indent: 0.5em, spacing: 0.2em)
#set heading(numbering: "1.1")
#show heading.where(level: 1): it => block(above: 14pt, below: 0pt)[
  #set text(size: 12.5pt, weight: "bold")
  #it
  #v(7pt)
]
#show heading.where(level: 2): it => block(above: 9pt, below: 0pt)[
  #set text(size: 10.8pt, weight: "bold")
  #it
  #v(5pt)
]

#set table(inset: 4pt)
#show table: set text(size: 8.2pt)
#show figure.caption: set text(size: 8.2pt)
#show figure.where(kind: "table"): set figure.caption(position: top)
#show figure: set block(above: 7pt, below: 7pt)

// ============================================================
// Вспомогательные функции для рисунков
// ============================================================
#let ARR = luma(30)
#let BRD = luma(90)
#let FIL = luma(238)

#let seg(x1, y1, x2, y2, dashed: false, w: 0.9pt) = {
  let ox = calc.min(x1, x2)
  let oy = calc.min(y1, y2)
  place(top + left, dx: ox, dy: oy)[
    #line(
      start: (x1 - ox, y1 - oy),
      end: (x2 - ox, y2 - oy),
      stroke: (paint: ARR, thickness: w, dash: if dashed { "dashed" } else { none }),
    )
  ]
}

#let headR(x, y) = place(top + left, dx: x - 6pt, dy: y - 3pt)[
  #polygon(fill: ARR, (0pt, 0pt), (6pt, 3pt), (0pt, 6pt))
]
#let headL(x, y) = place(top + left, dx: x, dy: y - 3pt)[
  #polygon(fill: ARR, (6pt, 0pt), (0pt, 3pt), (6pt, 6pt))
]
#let headD(x, y) = place(top + left, dx: x - 3pt, dy: y - 6pt)[
  #polygon(fill: ARR, (0pt, 0pt), (6pt, 0pt), (3pt, 6pt))
]
#let headU(x, y) = place(top + left, dx: x - 3pt, dy: y)[
  #polygon(fill: ARR, (0pt, 6pt), (6pt, 6pt), (3pt, 0pt))
]

#let bbox(x, y, w, h, label, fill: FIL, fs: 8pt, bold: false) = place(top + left, dx: x, dy: y)[
  #rect(width: w, height: h, fill: fill, stroke: 0.55pt + BRD, radius: 2pt)[
    #align(center + horizon)[
      #text(size: fs, weight: if bold { "bold" } else { "regular" })[#label]
    ]
  ]
]

#let lbl(x, y, w, t, fs: 8pt, bold: false) = place(top + left, dx: x, dy: y)[
  #box(width: w)[#align(center)[#text(size: fs, weight: if bold { "bold" } else { "regular" })[#t]]]
]

// ============================================================
// Титульный лист
// ============================================================
#set page(header: none, footer: none)

#v(1.1cm)
#align(center)[
  #text(size: 12pt, weight: "bold")[Федеральное государственное автономное образовательное учреждение высшего образования]
  #v(0.35em)
  #text(size: 12pt, weight: "bold")[«Санкт-Петербургский национальный исследовательский университет]
  #text(size: 12pt, weight: "bold")[информационных технологий, механики и оптики»]
  #v(0.5em)
  #text(size: 12pt, weight: "bold")[Факультет программной инженерии и компьютерной техники]
]

#v(3.1cm)
#align(center)[
  #text(size: 15pt, weight: "bold")[ОТЧЁТ]
  #v(0.5em)
  #text(size: 12pt)[по лабораторной работе № 1]
  #v(0.25em)
  #text(size: 12pt)[«Введение в Xv6»]
  #v(0.25em)
  #text(size: 12pt)[Pingpong, системные вызовы `dump` и `dump2`]
]

#v(3.4cm)
#align(right)[
  #grid(
    columns: (auto, auto),
    column-gutter: 7pt,
    row-gutter: 3pt,
    [Выполнил:], [Жан Карло Кантунья Саласар],
    [Группа:], [P3320],
    [Преподаватель:], [Тюрин Иван Николаевич],
  )
]

#v(3.1cm)
#align(center)[Санкт-Петербург \ 2026]

#pagebreak()

// ============================================================
// Колонтитулы
// ============================================================
#set page(
  header: [
    #set text(size: 8pt, fill: luma(35))
    #grid(
      columns: (1fr, auto),
      [Лабораторная работа № 1 / Введение в Xv6],
      context {
        let hs = query(heading.where(level: 1).before(here()))
        if hs.len() > 0 { hs.last().body } else { [] }
      },
    )
    #v(-3pt)
    #line(length: 100%, stroke: 0.4pt + luma(120))
  ],
  footer: [
    #align(center)[#context counter(page).display()]
  ],
)

// ============================================================
= Введение и задание

#h(1.25cm) Цель работы — освоить обмен данными между процессами xv6 через каналы `pipe` и проследить полный путь системного вызова от пользовательской программы до ядра. Требуется:

- реализовать `user/pingpong.c`: родитель отправляет `ping`, ребёнок читает его, печатает `<pid>: got ping` и отвечает `pong`; родитель печатает ответ. Дополнительно — найти размер буфера канала, временно уменьшить его до 1 байта, проверить программу и вернуть исходное значение;
- добавить системный вызов `dump`, печатающий регистры `s2`—`s11` вызывающего процесса;
- добавить `dump2(pid, reg, value)`, читающий регистр другого процесса с проверкой прав и кодами ошибок `-1`…`-4`.

// ============================================================
= Pingpong: обмен через pipe

#h(1.25cm) Программа создаёт два однонаправленных канала: `ptc` — от родителя к ребёнку, `ctp` — обратно. После `fork()` каждый процесс закрывает ненужные концы, чтобы корректно работали блокировки и EOF. Последовательность обменов показана на рисунке #ref(<fig:pingpong>, supplement: none).

#figure(
  block(width: 460pt, height: 148pt, {
    seg(70pt, 24pt, 70pt, 128pt, dashed: true, w: 0.6pt)
    seg(370pt, 24pt, 370pt, 128pt, dashed: true, w: 0.6pt)
    lbl(5pt, 2pt, 130pt, [родитель], fs: 8.5pt, bold: true)
    lbl(305pt, 2pt, 130pt, [дочерний процесс], fs: 8.5pt, bold: true)

    bbox(110pt, 20pt, 220pt, 19pt, [`pipe`, `pipe`, `fork()`], fs: 7.4pt)

    seg(70pt, 56pt, 370pt, 56pt); headR(370pt, 56pt)
    lbl(86pt, 39pt, 268pt, [`write(len=5); write("ping", 5)`], fs: 7.4pt)
    bbox(300pt, 64pt, 140pt, 26pt, [`read len; read 5 байт` \ `4 got ping`], fs: 7.2pt, fill: luma(248))

    seg(370pt, 104pt, 70pt, 104pt); headL(70pt, 104pt)
    lbl(86pt, 87pt, 268pt, [`write(len=5); write("pong", 5)`], fs: 7.4pt)
    bbox(0pt, 112pt, 140pt, 26pt, [`read len; read 5 байт` \ `3 got pong`], fs: 7.2pt, fill: luma(248))

    lbl(5pt, 140pt, 130pt, [`wait(0)`], fs: 7.4pt)
    lbl(305pt, 140pt, 130pt, [`exit(0)`], fs: 7.4pt)
  }),
  caption: [Обмен сообщениями через каналы `ptc` и `ctp`; PID родителя 3, ребёнка 4],
  kind: "figure",
  supplement: "Рисунок",
) <fig:pingpong>

#figure(
  table(
    columns: (64pt, 78pt, 1fr),
    fill: (x, y) => if y == 0 { luma(235) } else { none },
    stroke: 0.4pt + luma(150),
    align: (left, left, left),
    table.header([Вызов], [Аргументы], [Назначение]),
    [`pipe`], [`int fd[2]`], [создаёт канал: `fd[0]` — чтение, `fd[1]` — запись],
    [`fork`], [—], [создаёт дочерний процесс],
    [`close`], [`int fd`], [закрывает неиспользуемый конец канала],
    [`write`], [`fd, buf, n`], [запись в канал; возвращает число записанных байт (может быть меньше `n`), блокируется при заполнении буфера],
    [`read`], [`fd, buf, n`], [чтение из канала; возвращает число прочитанных байт (может быть меньше `n`), блокируется на пустом канале],
    [`getpid`], [—], [PID для строки вывода],
    [`wait`], [`int *status`], [ожидает завершения ребёнка],
    [`exit`], [`int status`], [завершает процесс],
  ),
  caption: [Системные вызовы программы `pingpong`],
  kind: "table",
  supplement: "Таблица",
) <tab:pingpong-syscalls>

== Программа, протокол сообщений и размер буфера

#h(1.25cm) Канал в xv6 — поток байтов без границ сообщений: `read` и `write` могут вернуть меньше запрошенного числа байт, особенно если буфер канала мал. Поэтому программа сначала передаёт длину сообщения (`int len`, 4 байта), а затем само сообщение вместе с завершающим нулём. Для записи и чтения используются циклы `write_all()` и `read_all()`, которые повторяют системный вызов, пока не переданы все `len` байт; `send_msg()` и `recv_msg()` инкапсулируют этот протокол.

#figure(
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
  ```,
  caption: [Протокол «длина → сообщение» и циклы полного чтения/записи в `user/pingpong.c`],
  kind: "listing",
  supplement: "Листинг",
) <lst:pingpong>

#h(1.25cm) В `main()` родитель вызывает `send_msg(ptc[1], "ping")`, ребёнок — `recv_msg(ptc[0], buf, sizeof(buf))`, печатает `<pid> got ping` и отвечает `send_msg(ctp[1], "pong")`; родитель принимает ответ через `recv_msg(ctp[0], ...)`. При `PIPESIZE = 512` обмен проходит за один вызов на сообщение: длина 4 байта и строка 5 байт помещаются в буфер. При `PIPESIZE = 1` каждый `write`/`read` переносит только один байт: писатель блокируется на заполненном канале, читатель пробуждает его и дочитывает остаток в цикле, поэтому программа по-прежнему выводит `4 got ping` и `3 got pong`. После проверки значение `PIPESIZE` восстановлено в 512.

// ============================================================
= Системные вызовы: путь и аргументы

#h(1.25cm) Пользовательская функция системного вызова генерируется `user/usys.pl` в `usys.S`: она загружает номер в `a7` и выполняет `ecall`. Трамплин `uservec` сохраняет регистры в `p->trapframe`, после чего `usertrap()` вызывает `syscall()`. Диспетчер читает номер из `trapframe->a7`, вызывает обработчик из `syscalls[]` и записывает результат в `trapframe->a0`; `userret` восстанавливает регистры и возвращает управление в пользовательский режим.

#figure(
  block(width: 470pt, height: 130pt, {
    bbox(0pt, 8pt, 96pt, 30pt, [`user.h` \ `dump()`], fs: 7.2pt)
    bbox(121pt, 8pt, 112pt, 30pt, [`usys.S` \ `li a7; ecall`], fs: 7.2pt)
    bbox(258pt, 8pt, 96pt, 30pt, [`uservec` \ `trapframe`], fs: 7.2pt)
    bbox(379pt, 8pt, 90pt, 30pt, [`usertrap` \ `syscall()`], fs: 7.2pt)
    seg(96pt, 23pt, 121pt, 23pt); headR(121pt, 23pt)
    seg(233pt, 23pt, 258pt, 23pt); headR(258pt, 23pt)
    seg(354pt, 23pt, 379pt, 23pt); headR(379pt, 23pt)

    bbox(379pt, 68pt, 90pt, 30pt, [`syscalls[]` \ `sys_dump`], fs: 7.2pt, fill: luma(248))
    bbox(258pt, 68pt, 96pt, 30pt, [`sysproc.c` \ `sys_dump2`], fs: 7.2pt, fill: luma(248))
    bbox(137pt, 68pt, 96pt, 30pt, [`proc.c` \ `dump()`], fs: 7.2pt, fill: luma(248))
    seg(424pt, 38pt, 424pt, 68pt); headD(424pt, 68pt)
    seg(379pt, 83pt, 354pt, 83pt); headL(354pt, 83pt)
    seg(258pt, 83pt, 233pt, 83pt); headL(233pt, 83pt)

    bbox(137pt, 104pt, 332pt, 22pt, [`p->trapframe->a0 = syscalls[num]()` → `userret` → возврат], fs: 7.2pt, fill: luma(248))
    seg(137pt, 98pt, 137pt, 83pt); headU(137pt, 83pt)
  }),
  caption: [Путь вызова `dump`/`dump2`: от заглушки `usys.S` до обработчика и возврата через `a0`],
  kind: "figure",
  supplement: "Рисунок",
) <fig:syscall-chain>

#h(1.25cm) Аргументы системного вызова находятся в регистрах `a0`—`a5`, уже сохранённых в `trapframe` (таблица #ref(<tab:args>, supplement: none)). Ядро читает их через `argraw`, `argint` и `argaddr`; `argaddr` лишь приводит значение к `uint64`, а корректность пользовательского указателя проверяется при `copyin`/`copyout`.

#figure(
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
  ```,
  caption: [Чтение аргументов из `trapframe`],
  kind: "listing",
  supplement: "Листинг",
) <lst:args>

#figure(
  table(
    columns: (44pt, 52pt, 56pt, 1fr),
    fill: (x, y) => if y == 0 { luma(235) } else { none },
    stroke: 0.4pt + luma(150),
    align: (left, left, left, left),
    table.header([№], [Регистр], [Смещение], [Назначение]),
    [0], [`a0`], [112], [первый аргумент; после вызова — результат],
    [1], [`a1`], [120], [второй аргумент],
    [2], [`a2`], [128], [третий аргумент],
    [3], [`a3`], [136], [четвёртый аргумент],
    [4], [`a4`], [144], [пятый аргумент],
    [5], [`a5`], [152], [шестой аргумент],
    [—], [`a7`], [168], [номер системного вызова],
  ),
  caption: [Регистры аргументов в `struct trapframe`],
  kind: "table",
  supplement: "Таблица",
) <tab:args>

#h(1.25cm) Сама страница `trapframe` отображается по адресу `TRAPFRAME` (на страницу ниже `TRAMPOLINE`) и содержит не только пользовательские регистры, но и служебные поля `kernel_satp`, `kernel_sp`, `kernel_trap` и `kernel_hartid`. При входе в ядро `uservec` сохраняет регистры, а `userret` восстанавливает их; благодаря этому обработчик может читать аргументы из сохранённых `a0`—`a5` и записывать результат в `a0`, не вмешиваясь в регистры ядра.

#figure(
  block(width: 460pt, height: 112pt, {
    bbox(0pt, 10pt, 120pt, 40pt, [пользовательские \ регистры `a0`—`a7`, `s0`—`s11`], fs: 7.2pt)
    bbox(165pt, 10pt, 140pt, 40pt, [`p->trapframe` \ страница `TRAPFRAME`], fs: 7.2pt, fill: luma(248))
    bbox(350pt, 10pt, 108pt, 40pt, [ядро \ `usertrap()`, `syscall()`], fs: 7.2pt)
    seg(120pt, 30pt, 165pt, 30pt); headR(165pt, 30pt)
    seg(350pt, 30pt, 305pt, 30pt); headL(305pt, 30pt)
    lbl(112pt, 12pt, 60pt, [`uservec`], fs: 7pt)
    lbl(298pt, 12pt, 60pt, [`argraw`], fs: 7pt)

    bbox(165pt, 72pt, 140pt, 28pt, [`userret`: `ld` регистров], fs: 7.2pt, fill: luma(248))
    seg(235pt, 72pt, 235pt, 50pt); headU(235pt, 50pt)
    bbox(0pt, 72pt, 120pt, 28pt, [`sret` в user mode], fs: 7.2pt)
    seg(165pt, 86pt, 120pt, 86pt); headL(120pt, 86pt)
  }),
  caption: [Сохранение регистров в `trapframe` и восстановление при возврате],
  kind: "figure",
  supplement: "Рисунок",
) <fig:trapframe>

#h(1.25cm) Для `dump` и `dump2` изменены файлы, перечисленные в таблице #ref(<tab:syscall-files>, supplement: none). Номера вызовов — `SYS_dump = 25` и `SYS_dump2 = 26`; в таблице `syscalls[]` им соответствуют `sys_dump` и `sys_dump2`.

#figure(
  table(
    columns: (96pt, 1fr),
    fill: (x, y) => if y == 0 { luma(235) } else { none },
    stroke: 0.4pt + luma(150),
    align: (left, left),
    table.header([Файл], [Изменение]),
    [`user/user.h`], [объявления `void dump(void)` и `int dump2(int, int, uint64 *)`],
    [`user/usys.pl`], [`entry("dump")` и `entry("dump2")`],
    [`kernel/syscall.h`], [номера `SYS_dump = 25`, `SYS_dump2 = 26`],
    [`kernel/syscall.c`], [объявления обработчиков и записи в `syscalls[]`],
    [`kernel/sysproc.c`], [обработчики `sys_dump()` и `sys_dump2()`],
    [`kernel/proc.c`], [функции `dump()` и `proc_get_reg()`],
    [`kernel/defs.h`], [прототипы новых функций],
  ),
  caption: [Файлы, изменённые при интеграции `dump` и `dump2`],
  kind: "table",
  supplement: "Таблица",
) <tab:syscall-files>

// ============================================================
= Системный вызов dump

#h(1.25cm) `dump` не принимает аргументов и возвращает `0`. Вспомогательная функция `dump()` берёт `myproc()->trapframe`, собирает значения `s2`—`s11` в массив и печатает их одним циклом (листинг #ref(<lst:dump>, supplement: none)).

#figure(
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
  ```,
  caption: [Вывод регистров текущего процесса в `dump`],
  kind: "listing",
  supplement: "Листинг",
) <lst:dump>

#h(1.25cm) `user/dumptests.c` выполняет четыре проверки: печать начального состояния и три ассемблерных теста с заранее заданными значениями регистров. Все значения совпали с ожидаемыми; в начальном состоянии часть регистров содержит `0x0505050505050505` — страница `trapframe` заполняется байтом `5` при `kalloc`. Фрагмент вывода:

```text
$ dumptests
dump syscall found. Start testing
...
s2 = 2147483647
s3 = -2147483648
...
4 tests were ran
```

// ============================================================
= Системный вызов dump2

#h(1.25cm) `dump2(int pid, int reg, uint64 *value)` читает регистр `s2`—`s11` процесса `pid`. Разрешены собственные регистры и регистры прямых детей: условие доступа `p == caller || p->parent == caller`. Сначала захватывается `wait_lock`, затем `p->lock`, что защищает связь `p->parent` и исключает гонки. Проверки выполняются в порядке: существование процесса (`-2`), права (`-1`), диапазон регистра (`-3`); только затем читается значение и вызывается `copyout` (`-4`). Коды возврата приведены в таблице #ref(<tab:dump2-errors>, supplement: none).

#figure(
  table(
    columns: (38pt, 1fr),
    fill: (x, y) => if y == 0 { luma(235) } else { none },
    stroke: 0.4pt + luma(150),
    align: (left, left),
    table.header([Код], [Условие]),
    [`0`], [значение прочитано и записано через `copyout`],
    [`-1`], [вызывающий не является целевым процессом или его прямым родителем],
    [`-2`], [процесс с указанным `pid` не существует],
    [`-3`], [номер регистра вне диапазона `2..11`],
    [`-4`], [`copyout` не смог записать значение по адресу],
  ),
  caption: [Коды возврата `dump2`],
  kind: "table",
  supplement: "Таблица",
) <tab:dump2-errors>

#figure(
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
  ```,
  caption: [Проверка прав, чтение регистра и `copyout` в `dump2`],
  kind: "listing",
  supplement: "Листинг",
) <lst:dump2>

#h(1.25cm) `user/dump2tests.c` проверяет чтение регистров ребёнка, собственных регистров и все четыре ошибки: несуществующий PID (`-2`), чтение регистров родителя ребёнком (`-1`), неверный номер регистра (`-3`) и некорректный адрес (`-4`). Все проверки пройдены:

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

#pagebreak()

// ============================================================
= Сборка и итоги

#h(1.25cm) Сборка выполняется целью `make qemu`; программа `pingpong` добавлена в `UPROGS` в `Makefile`, а `dumptests` и `dump2tests` уже входят в образ. Программы запускаются из оболочки xv6 по именам.

#figure(
  table(
    columns: (120pt, 1fr),
    fill: (x, y) => if y == 0 { luma(235) } else { none },
    stroke: 0.4pt + luma(150),
    align: (left, left),
    table.header([Проверка], [Результат]),
    [`pingpong`], [`4 got ping`, `3 got pong`],
    [`pingpong`, `PIPESIZE = 1`], [`4 got ping`, `3 got pong` (передача по одному байту); значение 512 восстановлено],
    [`dumptests`], [4 теста выполнены, значения совпали],
    [`dump2tests`], [4 теста пройдены, коды `-1`…`-4` проверены],
  ),
  caption: [Итоги проверки],
  kind: "table",
  supplement: "Таблица",
) <tab:results>

#h(1.25cm) В работе освоены `fork`, `pipe`, закрытие дескрипторов и полный путь системного вызова. Показано, что `pipe` — поток байтов без границ сообщений, поэтому для корректной работы при `PIPESIZE = 1` используется передача длины сообщения и циклы дочитывания/дозаписи. Также показано, что `trapframe` хранит регистры пользовательского процесса и используется для чтения аргументов и возврата значения через `a0`. Реализованы `dump` и `dump2` с проверкой родства, диапазона регистра и корректности адреса через `copyout`; все тесты пройдены.

#set enum(numbering: "1.", body-indent: 1.1em, spacing: 0.2em)
#set text(size: 9pt)
+ R. Cox, F. Kaashoek, R. Morris. *xv6: a simple, Unix-like teaching operating system*. URL: https://pdos.csail.mit.edu/6.828/2021/xv6/book-riscv-rev2.pdf
+ *The RISC-V Instruction Set Manual, Volume II: Privileged Architecture*. URL: https://riscv.org/technical/specifications/
+ Материалы курса «Операционные системы». Санкт-Петербург: ИТМО, 2026.
