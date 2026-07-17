#ifndef ROMM5_LIBRETRO_HOST_H
#define ROMM5_LIBRETRO_HOST_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct Romm5LibretroSession Romm5LibretroSession;

typedef struct {
    bool up;
    bool down;
    bool left;
    bool right;
    bool primary;
    bool secondary;
    bool tertiary;
    bool quaternary;
    bool left_shoulder;
    bool right_shoulder;
    bool start;
    bool select;
} Romm5LibretroInput;

/*
 * The host is deliberately a single-session frontend: libretro callback APIs
 * are process-global. `core_path` must identify the app-bundled, allowlisted
 * app-bundled, allowlisted module; user content is accepted only as a ROM path.
 */
Romm5LibretroSession *romm5_libretro_create(const char *core_path,
                                            const char *system_directory,
                                            char *error,
                                            size_t error_length);
/*
 * Loads a bundled core, registers the host callbacks, runs
 * `retro_init`/`retro_deinit`, and unloads it again without any ROM content.
 * This exercises the full startup surface a session would use and exists for
 * per-core qualification tests.
 */
bool romm5_libretro_probe(const char *core_path,
                          const char *system_directory,
                          char *error,
                          size_t error_length);
bool romm5_libretro_load_rom(Romm5LibretroSession *session,
                             const char *rom_path,
                             char *error,
                             size_t error_length);
bool romm5_libretro_run(Romm5LibretroSession *session, Romm5LibretroInput input);
void romm5_libretro_reset(Romm5LibretroSession *session);
size_t romm5_libretro_serialize_size(const Romm5LibretroSession *session);
bool romm5_libretro_serialize(Romm5LibretroSession *session, void *destination, size_t size);
bool romm5_libretro_unserialize(Romm5LibretroSession *session, const void *data, size_t size);
const uint32_t *romm5_libretro_frame(const Romm5LibretroSession *session);
unsigned romm5_libretro_frame_width(const Romm5LibretroSession *session);
unsigned romm5_libretro_frame_height(const Romm5LibretroSession *session);
size_t romm5_libretro_frame_pitch(const Romm5LibretroSession *session);
uint64_t romm5_libretro_frame_count(const Romm5LibretroSession *session);
double romm5_libretro_audio_sample_rate(const Romm5LibretroSession *session);
size_t romm5_libretro_pending_audio_frames(const Romm5LibretroSession *session);
size_t romm5_libretro_copy_audio(Romm5LibretroSession *session, int16_t *destination, size_t destination_frames);
void romm5_libretro_destroy(Romm5LibretroSession *session);

#endif
