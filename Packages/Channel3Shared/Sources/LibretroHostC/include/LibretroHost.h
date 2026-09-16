#ifndef CHANNEL3_LIBRETRO_HOST_H
#define CHANNEL3_LIBRETRO_HOST_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct Channel3LibretroSession Channel3LibretroSession;

/*
 * Source pixel formats the host understands, matching the libretro
 * RETRO_PIXEL_FORMAT_* values. 0RGB1555 is the libretro default a core gets
 * when it never calls RETRO_ENVIRONMENT_SET_PIXEL_FORMAT (e.g. bsnes).
 */
typedef enum {
    CHANNEL3_PIXEL_FORMAT_0RGB1555 = 0,
    CHANNEL3_PIXEL_FORMAT_XRGB8888 = 1,
    CHANNEL3_PIXEL_FORMAT_RGB565 = 2
} Channel3PixelFormat;

/*
 * Converts one `width`x`height` core frame in `pixel_format` into the host's
 * canonical 32-bit 0x00RRGGBB layout that `channel3_libretro_frame` returns and
 * the Swift CGImage path consumes. `source_pitch` is the source stride in
 * bytes; `destination` must hold `width * height` uint32 pixels (tightly
 * packed, stride `width * 4`). Exposed so the pixel math is unit-testable
 * without loading a real core.
 */
void channel3_libretro_convert_frame(unsigned pixel_format,
                                  const void *source,
                                  size_t source_pitch,
                                  unsigned width,
                                  unsigned height,
                                  uint32_t *destination);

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
} Channel3LibretroInput;

/*
 * The host is deliberately a single-session frontend: libretro callback APIs
 * are process-global. `core_path` must identify the app-bundled, allowlisted
 * app-bundled, allowlisted module; user content is accepted only as a ROM path.
 */
Channel3LibretroSession *channel3_libretro_create(const char *core_path,
                                            const char *system_directory,
                                            char *error,
                                            size_t error_length);
/*
 * Loads a bundled core, registers the host callbacks, runs
 * `retro_init`/`retro_deinit`, and unloads it again without any ROM content.
 * This exercises the full startup surface a session would use and exists for
 * per-core qualification tests.
 */
bool channel3_libretro_probe(const char *core_path,
                          const char *system_directory,
                          char *error,
                          size_t error_length);

/*
 * Executes the core's real retro_load_game entry point using the supplied
 * disposable probe file, then tears the session down. loaded_content reports
 * whether the core accepted that intentionally minimal content; a rejection is
 * expected for many cores and is not a probe failure. A false return means the
 * host could not create or cleanly drive the core session.
 */
bool channel3_libretro_probe_load(const char *core_path,
                               const char *system_directory,
                               const char *rom_path,
                               bool *loaded_content,
                               char *error,
                               size_t error_length);
bool channel3_libretro_load_rom(Channel3LibretroSession *session,
                             const char *rom_path,
                             char *error,
                             size_t error_length);
bool channel3_libretro_run(Channel3LibretroSession *session, Channel3LibretroInput input);
bool channel3_libretro_run_inputs(Channel3LibretroSession *session,
                               const Channel3LibretroInput *inputs,
                               size_t input_count);
void channel3_libretro_reset(Channel3LibretroSession *session);
size_t channel3_libretro_serialize_size(const Channel3LibretroSession *session);
bool channel3_libretro_serialize(Channel3LibretroSession *session, void *destination, size_t size);
bool channel3_libretro_unserialize(Channel3LibretroSession *session, const void *data, size_t size);

/*
 * Cartridge battery-backed SRAM (RETRO_MEMORY_SAVE_RAM) — where a game's
 * persistent in-cartridge save lives, distinct from a full serialize snapshot.
 * A core with no battery reports size 0. Copy/load require `size` to match the
 * core's reported SRAM size exactly: a mismatch means the save does not belong
 * to this game/core, and a partial write would corrupt it.
 */
size_t channel3_libretro_save_ram_size(const Channel3LibretroSession *session);
bool channel3_libretro_copy_save_ram(Channel3LibretroSession *session, void *destination, size_t size);
bool channel3_libretro_load_save_ram(Channel3LibretroSession *session, const void *data, size_t size);
const uint32_t *channel3_libretro_frame(const Channel3LibretroSession *session);
unsigned channel3_libretro_frame_width(const Channel3LibretroSession *session);
unsigned channel3_libretro_frame_height(const Channel3LibretroSession *session);
size_t channel3_libretro_frame_pitch(const Channel3LibretroSession *session);
uint64_t channel3_libretro_frame_count(const Channel3LibretroSession *session);
double channel3_libretro_audio_sample_rate(const Channel3LibretroSession *session);
/*
 * The display aspect ratio (width / height) the core intends its frame to be
 * shown at, from retro_game_geometry.aspect_ratio and any later SET_GEOMETRY.
 * Consoles report 4:3 even though their frames are not (NES 256×240, Genesis
 * 320×224), because that is what the picture filled on a television. 0 means
 * the core reported none; use the frame's own pixel aspect.
 */
float channel3_libretro_display_aspect_ratio(const Channel3LibretroSession *session);
size_t channel3_libretro_pending_audio_frames(const Channel3LibretroSession *session);
size_t channel3_libretro_copy_audio(Channel3LibretroSession *session, int16_t *destination, size_t destination_frames);
void channel3_libretro_destroy(Channel3LibretroSession *session);

#endif
