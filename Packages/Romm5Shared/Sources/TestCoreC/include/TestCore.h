#ifndef TEST_CORE_H
#define TEST_CORE_H

#include <stdint.h>

typedef struct {
    uint8_t up;
    uint8_t down;
    uint8_t left;
    uint8_t right;
    uint8_t primary;
    uint8_t secondary;
} TestCoreInput;

enum {
    TestCoreWidth = 160,
    TestCoreHeight = 144
};

void test_core_reset(void);
void test_core_step(TestCoreInput input);
const uint32_t *test_core_framebuffer(void);
uint64_t test_core_frame_count(void);
uint64_t test_core_checksum(void);

#endif
