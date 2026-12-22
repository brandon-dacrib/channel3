/*
 * A minimal, original libretro core used only as a test fixture. It implements
 * just enough of the libretro C ABI for `channel3_libretro_create` /
 * `channel3_libretro_load_rom` to load it and for the host's battery-SRAM plumbing
 * (retro_get_memory_data / retro_get_memory_size) to be exercised end to end.
 * It renders nothing; it emits one frame of silent audio per retro_run. No third-party source is copied here;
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
#define RETRO_ENVIRONMENT_GET_VARIABLE 15
#define RETRO_ENVIRONMENT_SET_VARIABLES 16
#define RETRO_ENVIRONMENT_GET_LOG_INTERFACE 27
typedef void (*retro_log_printf_t)(int level, const char *format, ...);
struct retro_log_callback { retro_log_printf_t log; };
static retro_log_printf_t log_cb;

struct retro_variable {
    const char *key;
    const char *value;
};

// Where the core option probe results land in SRAM, past the bytes retro_run
// uses for the controller-port snapshot.
#define TEST_CORE_OPTION_RESULT_BASE 16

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
// Where retro_run records port 0's four analog axes (8 bytes).
#define TEST_CORE_ANALOG_RESULT_BASE 32
static uint8_t sram[TEST_CORE_SRAM_SIZE];

static retro_environment_t environment_cb;
static retro_input_poll_t input_poll_cb;
static retro_input_state_t input_state_cb;

void channel3_test_core_marker(void) {}

unsigned retro_api_version(void) { return RETRO_API_VERSION; }

void retro_set_environment(retro_environment_t cb) {
    environment_cb = cb;
    unsigned format = RETRO_PIXEL_FORMAT_RGB565;
    if (cb) cb(RETRO_ENVIRONMENT_SET_PIXEL_FORMAT, &format);
    // Declare options the way real cores do, including the bare form some
    // cores emit without a description. A frontend that ignores this leaves
    // every option unanswered — the defect that rendered the C64 black.
    static const struct retro_variable variables[] = {
        { "channel3_test_colour", "Colour; bright|dark" },
        { "channel3_test_bare", "plain" },
        { NULL, NULL }
    };
    if (cb) cb(RETRO_ENVIRONMENT_SET_VARIABLES, (void *)variables);
    struct retro_log_callback logging = { NULL };
    if (cb && cb(RETRO_ENVIRONMENT_GET_LOG_INTERFACE, &logging)) log_cb = logging.log;
}

// Asks the host for each declared option and records what came back, so a host
// test can assert on the answers rather than on the core's internals.
static void probe_core_options(void) {
    uint8_t *results = &sram[TEST_CORE_OPTION_RESULT_BASE];
    results[0] = 0;
    results[1] = 0;
    results[2] = 0;
    if (!environment_cb) return;

    struct retro_variable variable = { "channel3_test_colour", NULL };
    if (environment_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &variable) && variable.value) {
        results[0] = (uint8_t)(strcmp(variable.value, "bright") == 0);
    }

    variable.key = "channel3_test_bare";
    variable.value = NULL;
    if (environment_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &variable) && variable.value) {
        results[1] = (uint8_t)(strcmp(variable.value, "plain") == 0);
    }

    // An undeclared key must be declined, not answered with an empty string:
    // cores treat a successful call as "the user chose this".
    variable.key = "channel3_test_undeclared";
    variable.value = NULL;
    results[2] = (uint8_t)(!environment_cb(RETRO_ENVIRONMENT_GET_VARIABLE, &variable));
}
void retro_set_video_refresh(retro_video_refresh_t cb) { (void)cb; }
void retro_set_audio_sample(retro_audio_sample_t cb) { (void)cb; }
static retro_audio_sample_batch_t audio_batch_cb;
void retro_set_audio_sample_batch(retro_audio_sample_batch_t cb) { audio_batch_cb = cb; }
// One video frame of audio at the declared timing (48000 / 50), so a host
// test can watch its queue governing without any audio hardware.
#define TEST_CORE_AUDIO_FRAMES_PER_RUN 960
void retro_set_input_poll(retro_input_poll_t cb) { input_poll_cb = cb; }
void retro_set_input_state(retro_input_state_t cb) { input_state_cb = cb; }

void retro_init(void) {
    // Seed a recognizable pattern so a "read without any write" still yields
    // deterministic, non-zero bytes.
    for (unsigned i = 0; i < TEST_CORE_SRAM_SIZE; i++) sram[i] = (uint8_t)i;
    probe_core_options();
}
void retro_deinit(void) {}
void retro_set_controller_port_device(unsigned port, unsigned device) { (void)port; (void)device; }
void retro_reset(void) {}
void retro_run(void) {
    if (audio_batch_cb) {
        static const int16_t silence[TEST_CORE_AUDIO_FRAMES_PER_RUN * 2];
        audio_batch_cb(silence, TEST_CORE_AUDIO_FRAMES_PER_RUN);
    }
    if (input_poll_cb) input_poll_cb();
    if (!input_state_cb) return;
    // Expose a compact snapshot in SRAM so host tests can prove that each
    // libretro player port receives its own controller input.
    for (unsigned port = 0; port < 4; port++) {
        uint8_t value = 0;
        if (input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, 8)) value |= 1; // A
        if (input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, 3)) value |= 2; // Start
        if (input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, 4)) value |= 4; // Up
        if (input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, 12)) value |= 8; // L2
        if (input_state_cb(port, RETRO_DEVICE_JOYPAD, 0, 13)) value |= 16; // R2
        sram[port] = value;
    }
    // Port 0's analog sticks, as an N64 core reads them: RETRO_DEVICE_ANALOG
    // (5), index 0 = left / 1 = right, id 0 = X / 1 = Y. Stored big-endian at
    // TEST_CORE_ANALOG_RESULT_BASE so the host test can check sign and scale.
    for (unsigned index = 0; index < 2; index++) {
        for (unsigned id = 0; id < 2; id++) {
            const int16_t axis = input_state_cb(0, 5, index, id);
            const unsigned slot = TEST_CORE_ANALOG_RESULT_BASE + (index * 2 + id) * 2;
            sram[slot] = (uint8_t)((uint16_t)axis >> 8);
            sram[slot + 1] = (uint8_t)((uint16_t)axis & 0xFF);
        }
    }
}

// A ROM whose first byte is 0xFF is refused, with the reason given through
// the log interface the way real cores do, so host tests can prove that
// reason reaches the caller.
bool retro_load_game(const struct retro_game_info *game) {
    if (game && game->data && game->size > 0 && ((const uint8_t *)game->data)[0] == 0xFF) {
        if (log_cb) log_cb(3, "fixture: refused ROM with magic 0xFF\n");
        return false;
    }
    return true;
}
void retro_unload_game(void) {}

// A fixed-size snapshot kept in SRAM where a host test can read it back.
// retro_unserialize restores it the way careless real cores do: it copies the
// whole declared size whatever length the frontend passed, so a host that
// hands over a shorter buffer is caught reading past it.
#define TEST_CORE_STATE_SIZE 16
#define TEST_CORE_STATE_BASE 40
size_t retro_serialize_size(void) { return TEST_CORE_STATE_SIZE; }
bool retro_serialize(void *data, size_t size) {
    if (!data || size < TEST_CORE_STATE_SIZE) return false;
    memcpy(data, &sram[TEST_CORE_STATE_BASE], TEST_CORE_STATE_SIZE);
    return true;
}
bool retro_unserialize(const void *data, size_t size) {
    (void)size;
    if (!data) return false;
    memcpy(&sram[TEST_CORE_STATE_BASE], data, TEST_CORE_STATE_SIZE);
    return true;
}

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
    // A deliberately non-square ratio so tests can tell the reported aspect
    // apart from the 1×1 frame's own pixel aspect.
    info->geometry.aspect_ratio = 4.0f / 3.0f;
    // Not 60: a host that reports the real value must be telling it apart
    // from a default. 50 Hz is what a PAL core declares.
    info->timing.fps = 50.0;
    info->timing.sample_rate = 48000.0;
}
