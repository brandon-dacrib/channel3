#include <stdint.h>

// BlastEm's portable library build references desktop-only terminal and
// optional render-thread hooks. A libretro frontend supplies its own event
// loop, so tvOS intentionally provides inert implementations.
void init_terminal(void) {}
void force_no_terminal(void) {}
void cleanup_terminal(void) {}

uint8_t render_is_threaded_video(void) {
    return 0;
}

uint8_t render_create_thread(
    void **thread,
    const char *name,
    int (*function)(void *),
    void *data
) {
    (void)thread;
    (void)name;
    (void)function;
    (void)data;
    return 0;
}

uint8_t debug_create_window(
    uint8_t debugType,
    char *caption,
    uint32_t width,
    uint32_t height,
    void (*closeHandler)(uint8_t)
) {
    (void)debugType;
    (void)caption;
    (void)width;
    (void)height;
    (void)closeHandler;
    return 0;
}

void upd_debugger(void *context) {
    (void)context;
}
