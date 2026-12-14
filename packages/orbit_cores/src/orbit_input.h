#ifndef ORBIT_INPUT_H
#define ORBIT_INPUT_H

#include <stdbool.h>
#include <stdint.h>

enum {
  ORBIT_PAD_SOUTH = 1 << 0,
  ORBIT_PAD_EAST = 1 << 1,
  ORBIT_PAD_WEST = 1 << 2,
  ORBIT_PAD_NORTH = 1 << 3,
  ORBIT_PAD_L1 = 1 << 4,
  ORBIT_PAD_R1 = 1 << 5,
  ORBIT_PAD_L2 = 1 << 6,
  ORBIT_PAD_R2 = 1 << 7,
  ORBIT_PAD_L3 = 1 << 8,
  ORBIT_PAD_R3 = 1 << 9,
  ORBIT_PAD_START = 1 << 10,
  ORBIT_PAD_SELECT = 1 << 11,
  ORBIT_PAD_HOME = 1 << 12,
  ORBIT_PAD_UP = 1 << 13,
  ORBIT_PAD_DOWN = 1 << 14,
  ORBIT_PAD_LEFT = 1 << 15,
  ORBIT_PAD_RIGHT = 1 << 16,
};

int orbit_pad_count(void);
const char *orbit_pad_name(int index);
uint32_t orbit_pad_buttons(int index);
float orbit_pad_axis(int index, int axis);

#endif
