#include "orbit_input.h"

#include <string.h>

#if defined(__APPLE__)
#include <objc/message.h>
#include <objc/runtime.h>

typedef id (*msg_id)(id, SEL);
typedef BOOL (*msg_bool)(id, SEL);
typedef float (*msg_float)(id, SEL);
typedef unsigned long (*msg_ulong)(id, SEL);
typedef id (*msg_id_ulong)(id, SEL, unsigned long);

static id send(id obj, const char *sel) {
  return obj ? ((msg_id)objc_msgSend)(obj, sel_registerName(sel)) : NULL;
}

static bool responds(id obj, const char *sel) {
  return obj && class_respondsToSelector(object_getClass(obj), sel_registerName(sel));
}

static id controller(int index) {
  Class cls = objc_getClass("GCController");
  if (!cls || index < 0) return NULL;
  id list = ((msg_id)objc_msgSend)((id)cls, sel_registerName("controllers"));
  if (!list || (int)((msg_ulong)objc_msgSend)(list, sel_registerName("count")) <= index) return NULL;
  return ((msg_id_ulong)objc_msgSend)(list, sel_registerName("objectAtIndex:"), (unsigned long)index);
}

static bool pressed(id pad, const char *button) {
  if (!responds(pad, button)) return false;
  id b = send(pad, button);
  return b && ((msg_bool)objc_msgSend)(b, sel_registerName("isPressed"));
}

static float value(id input) {
  return input ? ((msg_float)objc_msgSend)(input, sel_registerName("value")) : 0;
}

int orbit_pad_count(void) {
  Class cls = objc_getClass("GCController");
  if (!cls) return 0;
  id list = ((msg_id)objc_msgSend)((id)cls, sel_registerName("controllers"));
  return list ? (int)((msg_ulong)objc_msgSend)(list, sel_registerName("count")) : 0;
}

const char *orbit_pad_name(int index) {
  static char name[128];
  name[0] = 0;
  id c = controller(index);
  id s = c ? send(c, "vendorName") : NULL;
  const char *utf8 = s ? (const char *)((msg_id)objc_msgSend)(s, sel_registerName("UTF8String")) : NULL;
  strncpy(name, utf8 ? utf8 : "Game Controller", sizeof name - 1);
  return name;
}

uint32_t orbit_pad_buttons(int index) {
  id c = controller(index);
  id pad = c ? send(c, "extendedGamepad") : NULL;
  if (!pad) return 0;
  uint32_t m = 0;
  if (pressed(pad, "buttonA")) m |= ORBIT_PAD_SOUTH;
  if (pressed(pad, "buttonB")) m |= ORBIT_PAD_EAST;
  if (pressed(pad, "buttonX")) m |= ORBIT_PAD_WEST;
  if (pressed(pad, "buttonY")) m |= ORBIT_PAD_NORTH;
  if (pressed(pad, "leftShoulder")) m |= ORBIT_PAD_L1;
  if (pressed(pad, "rightShoulder")) m |= ORBIT_PAD_R1;
  if (pressed(pad, "leftTrigger")) m |= ORBIT_PAD_L2;
  if (pressed(pad, "rightTrigger")) m |= ORBIT_PAD_R2;
  if (pressed(pad, "leftThumbstickButton")) m |= ORBIT_PAD_L3;
  if (pressed(pad, "rightThumbstickButton")) m |= ORBIT_PAD_R3;
  if (pressed(pad, "buttonMenu")) m |= ORBIT_PAD_START;
  if (pressed(pad, "buttonOptions")) m |= ORBIT_PAD_SELECT;
  if (pressed(pad, "buttonHome")) m |= ORBIT_PAD_HOME;
  id dpad = send(pad, "dpad");
  if (pressed(dpad, "up")) m |= ORBIT_PAD_UP;
  if (pressed(dpad, "down")) m |= ORBIT_PAD_DOWN;
  if (pressed(dpad, "left")) m |= ORBIT_PAD_LEFT;
  if (pressed(dpad, "right")) m |= ORBIT_PAD_RIGHT;
  return m;
}

float orbit_pad_axis(int index, int axis) {
  id c = controller(index);
  id pad = c ? send(c, "extendedGamepad") : NULL;
  if (!pad || axis < 0 || axis > 3) return 0;
  id stick = send(pad, axis < 2 ? "leftThumbstick" : "rightThumbstick");
  float v = value(send(stick, axis % 2 ? "yAxis" : "xAxis"));
  return axis % 2 ? -v : v;
}

#else
int orbit_pad_count(void) { return 0; }
const char *orbit_pad_name(int index) { (void)index; return ""; }
uint32_t orbit_pad_buttons(int index) { (void)index; return 0; }
float orbit_pad_axis(int index, int axis) { (void)index; (void)axis; return 0; }
#endif
