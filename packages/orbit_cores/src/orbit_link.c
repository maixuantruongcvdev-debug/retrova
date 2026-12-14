#include "orbit_link.h"

#include <arpa/inet.h>
#include <errno.h>
#include <netdb.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>

enum { MSG_HELLO = 'H', MSG_TRANSFER = 'T', MSG_REPLY = 'R', MSG_BYE = 'B' };

static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_cond = PTHREAD_COND_INITIALIZER;
static pthread_t g_thread;
static bool g_thread_running;
static int g_listen_fd = -1;
static int g_fd = -1;
static int g_port;
static bool g_master;
static atomic_int g_state;
static atomic_bool g_stop;

static bool g_reply_ready;
static uint16_t g_reply;

static atomic_uint g_child_send = 0xFFFF;
static atomic_bool g_incoming;
static atomic_uint g_incoming_word;
static atomic_uint g_incoming_mine;

static bool send_msg(int fd, uint8_t type, uint16_t word) {
  uint8_t m[4] = {type, 0, word & 0xFF, word >> 8};
  return fd >= 0 && send(fd, m, 4, 0) == 4;
}

static bool recv_all(int fd, uint8_t *buf, size_t n) {
  size_t got = 0;
  while (got < n) {
    ssize_t r = recv(fd, buf + got, n - got, 0);
    if (r <= 0) {
      if (r < 0 && errno == EINTR) continue;
      return false;
    }
    got += (size_t)r;
  }
  return true;
}

static void tune(int fd) {
  int one = 1;
  setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
  setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, sizeof one);
}

static void lost(void) {
  pthread_mutex_lock(&g_lock);
  if (atomic_load(&g_state) == ORBIT_LINK_CONNECTED) atomic_store(&g_state, ORBIT_LINK_LOST);
  g_reply_ready = true;
  g_reply = 0xFFFF;
  pthread_cond_broadcast(&g_cond);
  pthread_mutex_unlock(&g_lock);
}

static void *run(void *arg) {
  (void)arg;
  if (g_master) {
    while (!atomic_load(&g_stop)) {
      struct pollfd p = {g_listen_fd, POLLIN, 0};
      if (poll(&p, 1, 200) <= 0) continue;
      int fd = accept(g_listen_fd, NULL, NULL);
      if (fd < 0) {
        if (errno == EINTR) continue;
        if (atomic_load(&g_stop)) return NULL;
        continue;
      }
      tune(fd);
      g_fd = fd;
      break;
    }
    if (atomic_load(&g_stop)) return NULL;
  }
  send_msg(g_fd, MSG_HELLO, ORBIT_LINK_VERSION);
  uint8_t m[4];
  if (!recv_all(g_fd, m, 4) || m[0] != MSG_HELLO || (m[2] | m[3] << 8) != ORBIT_LINK_VERSION) {
    atomic_store(&g_state, ORBIT_LINK_LOST);
    return NULL;
  }
  atomic_store(&g_state, ORBIT_LINK_CONNECTED);
  while (!atomic_load(&g_stop)) {
    if (!recv_all(g_fd, m, 4) || m[0] == MSG_BYE) break;
    uint16_t word = m[2] | m[3] << 8;
    if (m[0] == MSG_TRANSFER && !g_master) {
      uint16_t mine = (uint16_t)atomic_load(&g_child_send);
      send_msg(g_fd, MSG_REPLY, mine);
      atomic_store(&g_incoming_word, word);
      atomic_store(&g_incoming_mine, mine);
      atomic_store(&g_incoming, true);
    } else if (m[0] == MSG_REPLY && g_master) {
      pthread_mutex_lock(&g_lock);
      g_reply = word;
      g_reply_ready = true;
      pthread_cond_broadcast(&g_cond);
      pthread_mutex_unlock(&g_lock);
    }
  }
  lost();
  return NULL;
}

static bool start_thread(void) {
  atomic_store(&g_stop, false);
  if (pthread_create(&g_thread, NULL, run, NULL) != 0) return false;
  g_thread_running = true;
  return true;
}

int orbit_link_host(int port) {
  orbit_link_close();
  int fd = socket(AF_INET6, SOCK_STREAM, 0);
  if (fd < 0) return -1;
  int one = 1, zero = 0;
  setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
  setsockopt(fd, IPPROTO_IPV6, IPV6_V6ONLY, &zero, sizeof zero);
  struct sockaddr_in6 a = {0};
  a.sin6_family = AF_INET6;
  a.sin6_addr = in6addr_any;
  a.sin6_port = htons((uint16_t)port);
  if (bind(fd, (struct sockaddr *)&a, sizeof a) != 0 || listen(fd, 1) != 0) {
    close(fd);
    return -1;
  }
  socklen_t len = sizeof a;
  getsockname(fd, (struct sockaddr *)&a, &len);
  g_listen_fd = fd;
  g_port = ntohs(a.sin6_port);
  g_master = true;
  atomic_store(&g_state, ORBIT_LINK_WAITING);
  if (!start_thread()) {
    orbit_link_close();
    return -1;
  }
  return g_port;
}

bool orbit_link_join(const char *host, int port) {
  orbit_link_close();
  char service[8];
  snprintf(service, sizeof service, "%d", port);
  struct addrinfo hints = {0}, *res = NULL;
  hints.ai_socktype = SOCK_STREAM;
  hints.ai_family = AF_UNSPEC;
  if (getaddrinfo(host, service, &hints, &res) != 0) return false;
  int fd = -1;
  for (struct addrinfo *r = res; r; r = r->ai_next) {
    fd = socket(r->ai_family, r->ai_socktype, r->ai_protocol);
    if (fd < 0) continue;
    struct timeval tv = {5, 0};
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof tv);
    if (connect(fd, r->ai_addr, r->ai_addrlen) == 0) break;
    close(fd);
    fd = -1;
  }
  freeaddrinfo(res);
  if (fd < 0) return false;
  tune(fd);
  g_fd = fd;
  g_master = false;
  atomic_store(&g_state, ORBIT_LINK_WAITING);
  if (!start_thread()) {
    orbit_link_close();
    return false;
  }
  return true;
}

void orbit_link_close(void) {
  atomic_store(&g_stop, true);
  if (g_fd >= 0) {
    send_msg(g_fd, MSG_BYE, 0);
    shutdown(g_fd, SHUT_RDWR);
  }
  if (g_thread_running) {
    pthread_join(g_thread, NULL);
    g_thread_running = false;
  }
  if (g_listen_fd >= 0) {
    close(g_listen_fd);
    g_listen_fd = -1;
  }
  if (g_fd >= 0) {
    close(g_fd);
    g_fd = -1;
  }
  atomic_store(&g_state, ORBIT_LINK_OFF);
  atomic_store(&g_incoming, false);
  atomic_store(&g_child_send, 0xFFFF);
  g_port = 0;
}

int orbit_link_state(void) { return atomic_load(&g_state); }
int orbit_link_port(void) { return g_port; }
bool orbit_link_is_parent(void) { return g_master; }
bool orbit_link_connected(void) { return atomic_load(&g_state) == ORBIT_LINK_CONNECTED; }

bool orbit_link_transfer(uint16_t send, uint16_t *recv, int timeout_ms) {
  *recv = 0xFFFF;
  if (!g_master || !orbit_link_connected()) return false;
  pthread_mutex_lock(&g_lock);
  g_reply_ready = false;
  if (!send_msg(g_fd, MSG_TRANSFER, send)) {
    pthread_mutex_unlock(&g_lock);
    return false;
  }
  struct timeval now;
  gettimeofday(&now, NULL);
  struct timespec until = {now.tv_sec + timeout_ms / 1000,
                           now.tv_usec * 1000 + (long)(timeout_ms % 1000) * 1000000};
  if (until.tv_nsec >= 1000000000) {
    until.tv_sec++;
    until.tv_nsec -= 1000000000;
  }
  while (!g_reply_ready) {
    if (pthread_cond_timedwait(&g_cond, &g_lock, &until) == ETIMEDOUT) break;
  }
  bool ok = g_reply_ready && orbit_link_connected();
  if (ok) *recv = g_reply;
  pthread_mutex_unlock(&g_lock);
  return ok;
}

void orbit_link_set_child_send(uint16_t word) { atomic_store(&g_child_send, word); }

bool orbit_link_take_incoming(uint16_t *parent_word, uint16_t *mine) {
  if (!atomic_exchange(&g_incoming, false)) return false;
  *parent_word = (uint16_t)atomic_load(&g_incoming_word);
  *mine = (uint16_t)atomic_load(&g_incoming_mine);
  return true;
}
