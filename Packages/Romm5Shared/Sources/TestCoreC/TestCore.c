#include "TestCore.h"

static uint32_t frame[TestCoreWidth * TestCoreHeight];
static uint64_t frameCount;
static int cursorX;
static int cursorY;
static uint32_t color;

static uint32_t rgb(uint8_t red, uint8_t green, uint8_t blue) {
    return 0xFF000000u | ((uint32_t)red << 16) | ((uint32_t)green << 8) | blue;
}

void test_core_reset(void) {
    frameCount = 0;
    cursorX = TestCoreWidth / 2;
    cursorY = TestCoreHeight / 2;
    color = rgb(78, 157, 90);
    TestCoreInput input = {0};
    test_core_step(input);
}

void test_core_step(TestCoreInput input) {
    if (input.left && cursorX > 4) cursorX -= 2;
    if (input.right && cursorX < TestCoreWidth - 5) cursorX += 2;
    if (input.up && cursorY > 4) cursorY -= 2;
    if (input.down && cursorY < TestCoreHeight - 5) cursorY += 2;
    if (input.primary) color = rgb(245, 198, 66);
    if (input.secondary) color = rgb(91, 183, 228);

    const uint8_t band = (uint8_t)((frameCount / 3) % 32);
    for (int y = 0; y < TestCoreHeight; y++) {
        for (int x = 0; x < TestCoreWidth; x++) {
            uint8_t shade = (uint8_t)(30 + ((x / 8 + y / 8 + band) % 2) * 12);
            frame[y * TestCoreWidth + x] = rgb(shade, shade + 18, shade + 28);
        }
    }

    for (int y = cursorY - 4; y <= cursorY + 4; y++) {
        for (int x = cursorX - 4; x <= cursorX + 4; x++) {
            if (x >= 0 && x < TestCoreWidth && y >= 0 && y < TestCoreHeight) {
                frame[y * TestCoreWidth + x] = color;
            }
        }
    }

    frameCount++;
}

const uint32_t *test_core_framebuffer(void) { return frame; }
uint64_t test_core_frame_count(void) { return frameCount; }

uint64_t test_core_checksum(void) {
    uint64_t result = 1469598103934665603ULL;
    for (int index = 0; index < TestCoreWidth * TestCoreHeight; index++) {
        result ^= frame[index];
        result *= 1099511628211ULL;
    }
    return result;
}
