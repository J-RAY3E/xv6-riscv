#include "kernel/types.h"
#include "user/user.h"

// Write all n bytes, even if a single write() transfers only part of them.
static int
write_all(int fd, const void *buf, int n)
{
  const char *p = buf;

  while (n > 0) {
    int w = write(fd, p, n);
    if (w <= 0)
      return -1;
    p += w;
    n -= w;
  }
  return 0;
}

// Read exactly n bytes, retrying after partial reads.
static int
read_all(int fd, void *buf, int n)
{
  char *p = buf;

  while (n > 0) {
    int r = read(fd, p, n);
    if (r <= 0)
      return -1;
    p += r;
    n -= r;
  }
  return 0;
}

// Send the message length first, then the message itself (including '\0').
static int
send_msg(int fd, const char *msg)
{
  int len = strlen(msg) + 1;

  if (write_all(fd, &len, sizeof(len)) < 0)
    return -1;
  return write_all(fd, msg, len);
}

static int
recv_msg(int fd, char *buf, int bufsize)
{
  int len;

  if (read_all(fd, &len, sizeof(len)) < 0)
    return -1;
  if (len <= 0 || len > bufsize)
    return -1;
  return read_all(fd, buf, len);
}

int
main(void)
{
  int ptc[2];
  int ctp[2];
  char buf[16];

  if (pipe(ptc) != 0 || pipe(ctp) != 0) {
    printf("pingpong failed to create pipe\n");
    exit(1);
  }

  int pid = fork();
  if (pid < 0) {
    printf("pingpong failed to fork\n");
    exit(1);
  }

  if (pid == 0) {
    close(ptc[1]);
    close(ctp[0]);

    if (recv_msg(ptc[0], buf, sizeof(buf)) < 0) {
      printf("pingpong child failed to read\n");
      exit(1);
    }
    printf("%d got %s\n", getpid(), buf);

    if (send_msg(ctp[1], "pong") < 0) {
      printf("pingpong child failed to write\n");
      exit(1);
    }

    close(ptc[0]);
    close(ctp[1]);
    exit(0);
  }

  close(ptc[0]);
  close(ctp[1]);

  if (send_msg(ptc[1], "ping") < 0) {
    printf("pingpong parent failed to write\n");
    exit(1);
  }

  if (recv_msg(ctp[0], buf, sizeof(buf)) < 0) {
    printf("pingpong parent failed to read\n");
    exit(1);
  }
  printf("%d got %s\n", getpid(), buf);

  close(ptc[1]);
  close(ctp[0]);

  wait(0);
  exit(0);
}
