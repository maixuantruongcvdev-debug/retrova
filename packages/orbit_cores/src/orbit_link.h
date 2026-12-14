#pragma once
#include <stdbool.h>
#include <stdint.h>

#define ORBIT_LINK_VERSION 1

enum {
  ORBIT_LINK_OFF = 0,
  ORBIT_LINK_WAITING = 1,
  ORBIT_LINK_CONNECTED = 2,
  ORBIT_LINK_LOST = 3,
};

int orbit_link_host(int port);
bool orbit_link_join(const char *host, int port);
void orbit_link_close(void);
int orbit_link_state(void);
int orbit_link_port(void);

bool orbit_link_is_parent(void);
bool orbit_link_connected(void);
bool orbit_link_transfer(uint16_t send, uint16_t *recv, int timeout_ms);
void orbit_link_set_child_send(uint16_t word);
bool orbit_link_take_incoming(uint16_t *parent_word, uint16_t *mine);
