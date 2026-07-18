/*
 * A minimal, original libretro core used only as a test fixture. It implements
 * just enough of the libretro C ABI for `romm5_libretro_create` /
 * `romm5_libretro_load_rom` to load it and for the host's battery-SRAM plumbing
 * (retro_get_memory_data / retro_get_memory_size) to be exercised end to end.
 * It renders nothing and plays no audio. No third-party source is copied here;
 * the symbol set is the libretro ABI contract already used by LibretroHost.c.
 */
#include "TestLibretroCore.h"

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>

#define RETRO_API_VERSION 1
#define RETRO_DEVICE_JOYPAD 1
#define RETRO_MEMORY_SAVE_RAM 0
#define RETRO_PIXEL_FORMAT_RGB565 2
#define RETRO_ENVIRONMENT_SET_PIXEL_FORMAT 10

typedef bool (*retro_environment_t)(unsigned, void *);
typedef void (*retro_video_refresh_t)(const void *, unsigned, unsigned, size_t);
typedef void (*retro_audio_sample_t)(int16_t, int16_t);
typedef size_t (*retro_audio_sample_batch_t)(const int16_t *, size_t);
typedef void (*retro_input_poll_t)(void);
typedef int16_t (*retro_input_state_t)(unsigned, unsigned, unsigned, unsigned);

struct retro_game_geometry {
    unsigned base_width;
    unsigned base_height;
    unsigned max_width;
    unsigned max_height;
    float aspect_ratio;
};
struct retro_system_timing {
    double fps;
    double sample_rate;
};
struct retro_system_av_info {
    struct retro_game_geometry geometry;
    struct retro_system_timing timing;
};
struct retro_game_info {
    const char *path;
    const void *data;
    size_t size;
    const char *meta;
};

// A fixed, non-trivial block of battery SRAM the tests can round-trip through.
#define TEST_CORE_SRAM_SIZE 64
static uint8_t sram[TEST_CORE_SRAM_SIZE];

static retro_environment_t environment_cb;
static retro_input_poll_t input_poll_cb;
static retro_input_state_t input_state_cb;

void romm5_test_core_marker(void) {}

unsigned retro_api_version(void) { return RETRO_API_VERSION; }

void retro_set_environment(retro_environment_t cb) {
    environment_cb = cb;
    unsigned format = RETRO_PIXEL_FORMAT_RGB565;
    if (cb) cb(RETRO_ENVIRONMENT_SET_PIXEL_FORMAT, &format);
}
void retro_set_video_refresh(retro_video_refresh_t cb) { (void)cb; }
void retro_set_audio_sample(retro_audio_sample_t cb) { (void)cb; }
void retro_set_audio_sample_batch(retro_audio_sample_batch_t cb) { (void)cb; }
void retro_set_input_poll(retro_input_poll_t cb) { input_poll_cb = cb; }
void retro_set_input_state(retro_input_state_t cb) { input_state_cb = cb; }

void retro_init(void) {
    // Seed a recognizable pattern so a "read without any write" still yields
    // deterministic, non-zero bytes.
    for (unsigned i = 0; i < TEST_CORE_SRAM_SIZE; i++) sram[i] = (uint8_t)i;
}
void retro_deinit(void) {}
void retro_set_controller_port_device(unsigned port, unsigned device) { (void)port; (void)device; }
void retro_reset(void) {}
void retro_run(void) {
    if (input_poll_cb) input_poll_cb();
    if (!input_state_cb) return;
    // Expose a compact snapshot in SRAM so host tests can prove that each
    // libretro player port receives its own controller input.
    for (unsigned port = 0; port < 4; port++) {
        uint8_t value = 0;
        if (input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, 8)) value |= 1; // A
        if (input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, 3)) value |= 2; // Start
        if (input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, 4)) value |= 4; // Up
        sram[port] = value;
    }
}

bool retro_load_game(const struct retro_game_info *game) { (void)game; return true; }
void retro_unload_game(void) {}

size_t retro_serialize_size(void) { return 0; }
bool retro_serialize(void *data, size_t size) { (void)data; (void)size; return false; }
bool retro_unserialize(const void *data, size_t size) { (void)data; (void)size; return false; }

void *retro_get_memory_data(unsigned id) {
    return id == RETRO_MEMORY_SAVE_RAM ? sram : NULL;
}
size_t retro_get_memory_size(unsigned id) {
    return id == RETRO_MEMORY_SAVE_RAM ? TEST_CORE_SRAM_SIZE : 0;
}

void retro_get_system_av_info(struct retro_system_av_info *info) {
    if (!info) return;
    info->geometry.base_width = 1;
    info->geometry.base_height = 1;
    info->geometry.max_width = 1;
    info->geometry.max_height = 1;
    info->geometry.aspect_ratio = 1.0f;
    info->timing.fps = 60.0;
    info->timing.sample_rate = 48000.0;
}
