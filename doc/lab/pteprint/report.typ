// ============================================================
// Краткий отчёт по лабораторной работе «Печать таблицы страниц»
// Sv39, walk_level, vmprint, pgpte, print_pgtbl, USYSCALL.
// ============================================================

#set document(
  title: "Печать таблицы страниц в xv6: vmprint и pgpte",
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
  #text(size: 12pt)[по лабораторной работе № 2]
  #v(0.25em)
  #text(size: 12pt)[«Печать таблицы страниц»]
  #v(0.25em)
  #text(size: 12pt)[Инспекция таблиц страниц Sv39: `vmprint`, `pgpte` и `print_pgtbl`]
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
      [Лабораторная работа № 2 / Печать таблицы страниц],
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

#h(1.25cm) В работе изучаются таблицы страниц RISC-V Sv39 в xv6 и реализуются средства их инспекции: рекурсивная печать дерева таблиц `vmprint(pagetable_t, int)`, системные вызовы `pgpte(va)` и `print_pgtbl()`, а также чтение PID через страницу `USYSCALL` функцией `ugetpid()`. Проверка выполняется программой `user/pgtbltest.c`.

#h(1.25cm) Основная реализация и подробное описание печати таблицы страниц включены в отчёт по лабораторной работе № 3 «Поддержка мегастраниц в xv6-riscv» (`doc/lab/hugepage/`); здесь приведены краткие сведения и результаты проверки.

// ============================================================
= Реализация

== Обход и печать

#h(1.25cm) В Sv39 39-битный виртуальный адрес делится на индексы `VPN[2]`, `VPN[1]`, `VPN[0]` и 12-битное смещение; таблица содержит 512 восьмибайтных PTE. Флаги занимают младшие 10 бит PTE (`V`, `R`, `W`, `X`, `U`, `G`, `A`, `D`, `RSW`), номер физической страницы PPN — биты 10..53. Запись с `V = 1` и `R|W|X = 0` указывает на следующую таблицу, иначе это лист: уровень 0 соответствует странице 4 КиБ, уровень 1 — мегастранице 2 МиБ, лист уровня 2 (1 ГиБ) отвергается. Бит `A` выставляется аппаратно при обращении к странице.

#h(1.25cm) Функция `walk_level(pagetable_t pagetable, uint64 va, int *lvl)` в `kernel/vm.c` проходит уровни 2→1→0, возвращает указатель на листовую PTE и сохраняет её уровень в `*lvl`. На ней основаны `walkaddr`, `ismapped`, `sys_pgpte` и обход смешанных отображений. `vmprint(pagetable, depth)` обходит все 512 записей таблицы, пропускает невалидные, печатает `i: pte ... pa ...` с отступом `" ..."` на каждый уровень и рекурсивно спускается только в нелистовые записи. Корневой вызов — `vmprint(pagetable, 0)`.

== Системные вызовы и USYSCALL

#h(1.25cm) Зарегистрированы `SYS_pgpte = 23` и `SYS_print_pgtbl = 24` (`kernel/syscall.h`, `kernel/syscall.c`, `kernel/sysproc.c`; объявления в `user/user.h`, заглушки в `user/usys.pl`). `sys_pgpte()` читает VA через `argaddr(0, &va)`, находит PTE через `walk_level()` и возвращает `*pte` или `0`. `sys_print_pgtbl()` вызывает `vmprint(myproc()->pagetable, 0)`.

#h(1.25cm) В верхней части адресного пространства расположены специальные страницы `TRAMPOLINE` (`0x3FFFFFF000`, `PTE_R|PTE_X`), `TRAPFRAME` (`0x3FFFFFE000`, `PTE_R|PTE_W`) и `USYSCALL` (`0x3FFFFFC000`, `PTE_R|PTE_U`). `allocproc()` выделяет страницу `struct usyscall` и записывает PID, `proc_pagetable()` отображает её, а `ugetpid()` читает `((struct usyscall *)USYSCALL)->pid` без перехода в ядро. Страница `0x3FFFFFD000` (`TRAPFRAME - PGSIZE`) свободна: её использует тест `lazy_sbrk`, выращивающий кучу до `TRAPFRAME - PGSIZE`.

// ============================================================
= Проверка программой pgtbltest

#h(1.25cm) `print_pgtbl_test()` вызывает `pgpte()` для первых десяти страниц (`0x0`…`0x9000`) и последних десяти перед `MAXVA`, печатает `va`, PTE, `PTE2PA(pte)` и `PTE_FLAGS(pte)`. Затем `main()` сравнивает `ugetpid()` с `getpid()` и вызывает `print_pgtbl()`.

```text
va 0 pte 0x21DC7C5B pa 0x8771F000 perm 0x5B
va 1000 pte 0x21DC7017 pa 0x8771C000 perm 0x17
va 2000 pte 0x21DC6C07 pa 0x8771B000 perm 0x7
va 3000 pte 0x21DC68D7 pa 0x8771A000 perm 0xD7
va 4000 pte 0x0 pa 0x0 perm 0x0
...
va 0x3FFFFFC000 pte 0x21DD4813 pa 0x87752000 perm 0x13
va 0x3FFFFFD000 pte 0x0 pa 0x0 perm 0x0
va 0x3FFFFFE000 pte 0x21DD00C7 pa 0x87740000 perm 0xC7
va 0x3FFFFFF000 pte 0x2000204B pa 0x80008000 perm 0x4B

This is the pid of the process 3 == 3

 ...0: pte 0x21dc7801 pa 0x8771e000
 ... ...0: pte 0x21dc7401 pa 0x8771d000
 ... ... ...0: pte 0x21dc7c5b pa 0x8771f000
 ...
 ...255: pte 0x21dc8401 pa 0x87721000
 ... ...511: pte 0x21dc8001 pa 0x87720000
 ... ... ...508: pte 0x21dd4853 pa 0x87752000
 ... ... ...510: pte 0x21dd00c7 pa 0x87740000
 ... ... ...511: pte 0x2000204b pa 0x80008000
```

#h(1.25cm) Страницы `0x0`—`0x3000` отображены, `0x4000`—`0x9000` и промежуточные верхние страницы не отображены. `USYSCALL`, `TRAPFRAME` и `TRAMPOLINE` имеют ожидаемые флаги; совпадение `ugetpid()` и `getpid()` подтверждает работу `USYSCALL`. Листья `vmprint` совпадают с выводом `pgpte`; запись `USYSCALL` в дереве — `0x21dd4853` вместо `0x21dd4813`, так как после сканирования `ugetpid()` выставила бит `A`. В L0 верхней части дерева индексы 508, 510 и 511 соответствуют `USYSCALL`, `TRAPFRAME` и `TRAMPOLINE`, а индекс 509 (`0x3FFFFFD000`) не отображён.

#figure(
  table(
    columns: (150pt, 1fr),
    fill: (x, y) => if y == 0 { luma(235) } else { none },
    stroke: 0.4pt + luma(150),
    align: (left, left),
    table.header([Проверка], [Результат]),
    [`pgpte` для первых и верхних страниц], [корректные PTE, PA и флаги; неотображённые адреса дают `0`],
    [`ugetpid()` и `getpid()`], [`3 == 3`],
    [`vmprint` / `print_pgtbl`], [дерево согласуется с `pgpte`, все листья и специальные страницы присутствуют],
  ),
  caption: [Итоги проверки],
  kind: "table",
  supplement: "Таблица",
) <tab:results>

// ============================================================
= Ограничения и заключение

#h(1.25cm) `vmprint` использует параметр `depth` и не печатает отдельную строку с адресом корня. `sys_pgpte()` не проверяет `va < MAXVA`, поэтому при недопустимом адресе `walk_level()` вызывает `panic`; возврат сырой PTE с физическим адресом допустим для диагностики, но небезопасен как общий интерфейс. Блокировки при чтении таблицы не используются, поскольку тест однопоточный.

#h(1.25cm) Реализованы `walk_level`, `vmprint`, `pgpte`, `print_pgtbl` и `ugetpid`; `pgtbltest` подтвердил ожидаемые PTE, совпадение PID и согласованность вывода `vmprint` с `pgpte`.

// ============================================================
= Список литературы

#set enum(numbering: "1.", body-indent: 1.1em, spacing: 0.2em)
#set text(size: 9pt)
+ R. Cox, F. Kaashoek, R. Morris. *xv6: a simple, Unix-like teaching operating system*. URL: https://pdos.csail.mit.edu/6.828/2021/xv6/book-riscv-rev2.pdf
+ *The RISC-V Instruction Set Manual, Volume II: Privileged Architecture*. URL: https://riscv.org/technical/specifications/
+ Материалы курса «Операционные системы». Санкт-Петербург: ИТМО, 2026.
