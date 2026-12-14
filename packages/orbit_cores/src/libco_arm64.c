#if !defined(__aarch64__)
#include "libco/libco.c"
#else

#define LIBCO_C
#include "libco/libco.h"

#include <stdlib.h>

static unsigned long co_active_buffer[64];
static cothread_t co_active_handle = 0;

void orbit_co_swap(cothread_t to, cothread_t from);
__asm__(
    ".text\n"
    ".p2align 4\n"
    ".globl _orbit_co_swap\n"
    "_orbit_co_swap:\n"
    "  stp x8,  x9,  [x1]\n"
    "  stp x10, x11, [x1, #16]\n"
    "  stp x12, x13, [x1, #32]\n"
    "  stp x14, x15, [x1, #48]\n"
    "  str x19,      [x1, #72]\n"
    "  stp x20, x21, [x1, #80]\n"
    "  stp x22, x23, [x1, #96]\n"
    "  stp x24, x25, [x1, #112]\n"
    "  stp x26, x27, [x1, #128]\n"
    "  stp x28, x29, [x1, #144]\n"
    "  mov x16, sp\n"
    "  stp x16, x30, [x1, #160]\n"
    "  stp d8,  d9,  [x1, #176]\n"
    "  stp d10, d11, [x1, #192]\n"
    "  stp d12, d13, [x1, #208]\n"
    "  stp d14, d15, [x1, #224]\n"
    "  ldp x8,  x9,  [x0]\n"
    "  ldp x10, x11, [x0, #16]\n"
    "  ldp x12, x13, [x0, #32]\n"
    "  ldp x14, x15, [x0, #48]\n"
    "  ldr x19,      [x0, #72]\n"
    "  ldp x20, x21, [x0, #80]\n"
    "  ldp x22, x23, [x0, #96]\n"
    "  ldp x24, x25, [x0, #112]\n"
    "  ldp x26, x27, [x0, #128]\n"
    "  ldp x28, x29, [x0, #144]\n"
    "  ldp d8,  d9,  [x0, #176]\n"
    "  ldp d10, d11, [x0, #192]\n"
    "  ldp d12, d13, [x0, #208]\n"
    "  ldp d14, d15, [x0, #224]\n"
    "  ldp x16, x17, [x0, #160]\n"
    "  mov sp, x16\n"
    "  br x17\n");

cothread_t co_active(void) {
  if (!co_active_handle) co_active_handle = &co_active_buffer;
  return co_active_handle;
}

cothread_t co_derive(void *memory, unsigned int size, void (*entrypoint)(void)) {
  if (!co_active_handle) co_active_handle = &co_active_buffer;
  unsigned long *handle = (unsigned long *)memory;
  if (handle) {
    for (int i = 0; i < 30; i++) handle[i] = 0;
    unsigned int offset = (size & ~15);
    unsigned long *p = (unsigned long *)((unsigned char *)handle + offset);
    handle[19] = (unsigned long)p;
    handle[20] = (unsigned long)p;
    handle[21] = (unsigned long)entrypoint;
  }
  return handle;
}

cothread_t co_create(unsigned int size, void (*entrypoint)(void)) {
  void *memory = malloc(size);
  if (!memory) return (cothread_t)0;
  return co_derive(memory, size, entrypoint);
}

void co_delete(cothread_t handle) { free(handle); }

void co_switch(cothread_t handle) {
  cothread_t previous = co_active_handle;
  orbit_co_swap(co_active_handle = handle, previous);
}

int co_serializable(void) { return 1; }

#endif
