#include "LibretroHost.h"

#include <dlfcn.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define RETRO_API_VERSION 1
#define RETRO_DEVICE_JOYPAD 1
#define RETRO_DEVICE_ANALOG 5
#define RETRO_DEVICE_INDEX_ANALOG_LEFT 0
#define RETRO_DEVICE_INDEX_ANALOG_RIGHT 1
#define RETRO_DEVICE_ID_ANALOG_X 0
#define RETRO_DEVICE_ID_ANALOG_Y 1
#define RETRO_DEVICE_ID_JOYPAD_L2 12
#define RETRO_DEVICE_ID_JOYPAD_R2 13
#define RETRO_ENVIRONMENT_GET_CAN_DUPE 3
#define RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY 9
#define RETRO_ENVIRONMENT_SET_PIXEL_FORMAT 10
#define RETRO_ENVIRONMENT_GET_VARIABLE 15
#define RETRO_ENVIRONMENT_SET_VARIABLES 16
#define RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE 17
#define RETRO_ENVIRONMENT_GET_LOG_INTERFACE 27
#define RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO 32
#define RETRO_ENVIRONMENT_SET_GEOMETRY 37
#define RETRO_ENVIRONMENT_SET_SUPPORT_ACHIEVEMENTS (42 | 0x10000)
// 0RGB1555 is the libretro default when a core never calls SET_PIXEL_FORMAT
// (e.g. bsnes, which outputs 15-bit pixels and relies on the frontend to
// convert). Handle it explicitly instead of misreading it as XRGB8888.
#define RETRO_PIXEL_FORMAT_0RGB1555 0
#define RETRO_PIXEL_FORMAT_XRGB8888 1
#define RETRO_PIXEL_FORMAT_RGB565 2
// Cartridge battery-backed SRAM: persistent in-game saves, not a full snapshot.
#define RETRO_MEMORY_SAVE_RAM 0

typedef bool (*retro_environment_t)(unsigned, void *);
typedef void (*retro_video_refresh_t)(const void *, unsigned, unsigned, size_t);
typedef void (*retro_audio_sample_t)(int16_t, int16_t);
typedef size_t (*retro_audio_sample_batch_t)(const int16_t *, size_t);
typedef void (*retro_input_poll_t)(void);
typedef int16_t (*retro_input_state_t)(unsigned, unsigned, unsigned, unsigned);

typedef void (*retro_set_environment_t)(retro_environment_t);
typedef void (*retro_set_video_refresh_t)(retro_video_refresh_t);
typedef void (*retro_set_audio_sample_t)(retro_audio_sample_t);
typedef void (*retro_set_audio_sample_batch_t)(retro_audio_sample_batch_t);
typedef void (*retro_set_input_poll_t)(retro_input_poll_t);
typedef void (*retro_set_input_state_t)(retro_input_state_t);
typedef void (*retro_init_t)(void);
typedef void (*retro_deinit_t)(void);
typedef unsigned (*retro_api_version_t)(void);
typedef void (*retro_set_controller_port_device_t)(unsigned, unsigned);
typedef void (*retro_reset_t)(void);
typedef void (*retro_run_t)(void);
struct retro_game_info;
typedef bool (*retro_load_game_t)(const struct retro_game_info *);
typedef void (*retro_unload_game_t)(void);
typedef size_t (*retro_serialize_size_t)(void);
typedef bool (*retro_serialize_t)(void *, size_t);
typedef bool (*retro_unserialize_t)(const void *, size_t);
typedef void *(*retro_get_memory_data_t)(unsigned);
typedef size_t (*retro_get_memory_size_t)(unsigned);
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
typedef void (*retro_get_system_av_info_t)(struct retro_system_av_info *);

struct retro_game_info {
    const char *path;
    const void *data;
    size_t size;
    const char *meta;
};

// A core option as declared through the legacy SET_VARIABLES interface. `value`
// is "Human description; default|other|choices" — the first choice after the
// semicolon is the default.
struct retro_variable {
    const char *key;
    const char *value;
};

// One core option, reduced to the pair the host has to answer with.
typedef struct {
    char *key;
    char *value;
} Channel3CoreOption;

// One option as the core declared it, kept whole so the app can list it:
// the human description, the "a|b|c" choice list, and the default (the
// first choice). `description` and `choices` are "" when the core omitted
// them, never NULL.
typedef struct {
    char *key;
    char *description;
    char *choices;
    char *default_value;
} Channel3CoreOptionDeclaration;

struct Channel3LibretroSession {
    void *module;
    retro_set_environment_t set_environment;
    retro_set_video_refresh_t set_video_refresh;
    retro_set_audio_sample_t set_audio_sample;
    retro_set_audio_sample_batch_t set_audio_sample_batch;
    retro_set_input_poll_t set_input_poll;
    retro_set_input_state_t set_input_state;
    retro_init_t init;
    retro_deinit_t deinit;
    retro_set_controller_port_device_t set_controller_port_device;
    retro_reset_t reset;
    retro_run_t run;
    retro_load_game_t load_game;
    retro_unload_game_t unload_game;
    retro_serialize_size_t serialize_size;
    retro_serialize_t serialize;
    retro_unserialize_t unserialize;
    retro_get_memory_data_t get_memory_data;
    retro_get_memory_size_t get_memory_size;
    retro_get_system_av_info_t get_system_av_info;
    uint8_t *rom_data;
    size_t rom_size;
    uint32_t *frame;
    unsigned width;
    unsigned height;
    size_t pitch;
    uint64_t frame_count;
    unsigned pixel_format;
    int16_t *audio;
    size_t audio_samples;
    size_t audio_capacity;
    double audio_sample_rate;
    // The core's declared frame rate (retro_system_timing.fps), refreshed on
    // SET_SYSTEM_AV_INFO. 0 until content is loaded. The frontend must pace
    // retro_run from this: a 59.94 Hz core stepped at a flat 60 Hz produces
    // more audio than wall-clock time and the output queue grows without end.
    double fps;
    // The core's intended display aspect (retro_game_geometry.aspect_ratio),
    // refreshed on SET_GEOMETRY. 0 when the core leaves it to the frontend,
    // which libretro defines as "use the frame's pixel aspect".
    float display_aspect_ratio;
    Channel3LibretroInput inputs[4];
    bool loaded;
    char system_directory[1024];
    Channel3CoreOptionDeclaration *options;
    size_t option_count;
    // Host-pinned option values (channel3_libretro_set_option). Consulted
    // before the declared defaults so the app can select, for example, a
    // core's software renderer without patching the core.
    Channel3CoreOption *option_overrides;
    size_t option_override_count;
    bool options_changed;
};

static Channel3LibretroSession *active_session;

// Some cores' bundled fallback loggers write to a FILE handle they never
// opened (observed: PUAE crashing in vfprintf during retro_init), so the host
// must hand out a real log callback instead of declining the interface.
typedef void (*retro_log_printf_t)(int level, const char *format, ...);
struct retro_log_callback {
    retro_log_printf_t log;
};

// The most recent RETRO_LOG_ERROR line a core emitted. Cores explain a
// rejected load only through the log interface (Mupen64Plus-Next: "libretro
// frontend doesn't have OpenGL support"), and stderr is invisible on a
// television, so the host keeps the last error to surface with its own.
#define RETRO_LOG_ERROR 3
static char last_core_error[256];

static void host_log(int level, const char *format, ...) {
    va_list arguments;
    va_start(arguments, format);
    if (level == RETRO_LOG_ERROR) {
        va_list copy;
        va_copy(copy, arguments);
        vsnprintf(last_core_error, sizeof(last_core_error), format, copy);
        va_end(copy);
        // Log lines end in a newline the message must not carry.
        size_t length = strlen(last_core_error);
        while (length > 0 && (last_core_error[length - 1] == '\n' || last_core_error[length - 1] == '\r')) {
            last_core_error[--length] = '\0';
        }
    }
    vfprintf(stderr, format, arguments);
    va_end(arguments);
}

static void release_core_options(Channel3LibretroSession *session) {
    if (!session || !session->options) return;
    for (size_t index = 0; index < session->option_count; index++) {
        free(session->options[index].description);
        free(session->options[index].choices);
    }
    for (size_t index = 0; index < session->option_count; index++) {
        free(session->options[index].key);
        free(session->options[index].default_value);
    }
    free(session->options);
    session->options = NULL;
    session->option_count = 0;
}

// Extracts the default choice from a SET_VARIABLES value string:
// "Description; default|other|choices" -> "default". Returns NULL when the
// string carries no choices, which leaves the option unanswered rather than
// inventing a value.
static char *copy_default_choice(const char *value) {
    if (!value) return NULL;
    const char *choices = strstr(value, "; ");
    // Some cores omit the description and supply only the choice list.
    choices = choices ? choices + 2 : value;
    if (*choices == '\0') return NULL;
    const char *end = strchr(choices, '|');
    const size_t length = end ? (size_t)(end - choices) : strlen(choices);
    if (length == 0) return NULL;
    char *copy = malloc(length + 1);
    if (!copy) return NULL;
    memcpy(copy, choices, length);
    copy[length] = '\0';
    return copy;
}

// The description half of "Description; a|b|c", or "" when the core supplied
// only the choice list. Returns NULL only when memory is exhausted.
static char *copy_description(const char *value) {
    if (!value) return strdup("");
    const char *separator = strstr(value, "; ");
    if (!separator) return strdup("");
    const size_t length = (size_t)(separator - value);
    char *copy = malloc(length + 1);
    if (!copy) return NULL;
    memcpy(copy, value, length);
    copy[length] = '\0';
    return copy;
}

// The raw "a|b|c" choice list after "; " (or the whole string when there is
// no description), left for the app to split: the host never needs more than
// the default, and splitting here would mean one more array to own.
static char *copy_choice_list(const char *value) {
    if (!value) return strdup("");
    const char *choices = strstr(value, "; ");
    choices = choices ? choices + 2 : value;
    return strdup(choices);
}

// Records the options a core declares, keeping each option's default. Without
// this the host answered GET_VARIABLE with `false` and cores fell back to
// whatever their own option struct happened to hold — for VICE that was a
// zero-initialised struct whose zeroed brightness/contrast/saturation
// overwrote VICE's factory defaults and rendered every C64 frame black.
static void record_core_options(Channel3LibretroSession *session, const struct retro_variable *variables) {
    release_core_options(session);
    if (!variables) return;

    size_t count = 0;
    while (variables[count].key) count++;
    if (count == 0) return;

    session->options = calloc(count, sizeof(*session->options));
    if (!session->options) return;

    for (size_t index = 0; index < count; index++) {
        char *value = copy_default_choice(variables[index].value);
        if (!value) continue;
        char *key = strdup(variables[index].key);
        char *description = copy_description(variables[index].value);
        char *choices = copy_choice_list(variables[index].value);
        if (!key || !description || !choices) {
            free(value);
            free(key);
            free(description);
            free(choices);
            continue;
        }
        session->options[session->option_count].key = key;
        session->options[session->option_count].description = description;
        session->options[session->option_count].choices = choices;
        session->options[session->option_count].default_value = value;
        session->option_count++;
    }
}

static void release_option_overrides(Channel3LibretroSession *session) {
    if (!session || !session->option_overrides) return;
    for (size_t index = 0; index < session->option_override_count; index++) {
        free(session->option_overrides[index].key);
        free(session->option_overrides[index].value);
    }
    free(session->option_overrides);
    session->option_overrides = NULL;
    session->option_override_count = 0;
}

static const char *lookup_core_option(const Channel3LibretroSession *session, const char *key) {
    if (!session || !key) return NULL;
    for (size_t index = 0; index < session->option_override_count; index++) {
        if (strcmp(session->option_overrides[index].key, key) == 0) {
            return session->option_overrides[index].value;
        }
    }
    for (size_t index = 0; index < session->option_count; index++) {
        if (strcmp(session->options[index].key, key) == 0) {
            return session->options[index].default_value;
        }
    }
    return NULL;
}

size_t channel3_libretro_core_option_count(const Channel3LibretroSession *session) {
    return session ? session->option_count : 0;
}

bool channel3_libretro_core_option_at(const Channel3LibretroSession *session,
                                      size_t index,
                                      Channel3LibretroCoreOptionInfo *info) {
    if (!session || !info || index >= session->option_count) return false;
    const Channel3CoreOptionDeclaration *declaration = &session->options[index];
    info->key = declaration->key;
    info->description = declaration->description;
    info->choices = declaration->choices;
    info->default_value = declaration->default_value;
    // What GET_VARIABLE would answer right now: a pinned override wins.
    const char *current = lookup_core_option(session, declaration->key);
    info->current_value = current ? current : declaration->default_value;
    return true;
}

static void set_error(char *error, size_t length, const char *format, ...) {
    if (!error || length == 0) return;
    va_list arguments;
    va_start(arguments, format);
    vsnprintf(error, length, format, arguments);
    va_end(arguments);
}

static bool environment(unsigned command, void *data) {
    if (!active_session) return false;
    switch (command) {
        case RETRO_ENVIRONMENT_GET_CAN_DUPE:
            // video_refresh tolerates a NULL dupe frame by keeping the last one.
            if (data) *(bool *)data = true;
            return true;
        case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY:
            *(const char **)data = active_session->system_directory;
            return true;
        case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT:
            if (!data) return false;
            {
                const int requested = *(const int *)data;
                if (requested != RETRO_PIXEL_FORMAT_0RGB1555 &&
                    requested != RETRO_PIXEL_FORMAT_XRGB8888 &&
                    requested != RETRO_PIXEL_FORMAT_RGB565) return false;
                active_session->pixel_format = requested;
            }
            return true;
        case RETRO_ENVIRONMENT_SET_VARIABLES:
            record_core_options(active_session, data);
            return true;
        case RETRO_ENVIRONMENT_GET_VARIABLE: {
            if (!data) return false;
            struct retro_variable *variable = data;
            const char *value = lookup_core_option(active_session, variable->key);
            // Declining an unknown key is correct: the core then keeps its own
            // default rather than being handed an empty string.
            if (!value) return false;
            variable->value = value;
            return true;
        }
        case RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE:
            // Options only change through channel3_libretro_set_option; report
            // that once so a core that caches its options re-reads them.
            if (data) *(bool *)data = active_session->options_changed;
            active_session->options_changed = false;
            return true;
        case RETRO_ENVIRONMENT_GET_LOG_INTERFACE:
            if (!data) return false;
            ((struct retro_log_callback *)data)->log = host_log;
            return true;
        case RETRO_ENVIRONMENT_SET_GEOMETRY:
            // Cores that switch resolution mid-game (PlayStation, SNES
            // hi-res) re-declare their geometry here; keep the display aspect
            // current so the frontend's fit follows it.
            if (data && active_session) {
                const struct retro_game_geometry *geometry = data;
                active_session->display_aspect_ratio = geometry->aspect_ratio > 0 ? geometry->aspect_ratio : 0;
            }
            return true;
        case RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO:
            // A core that changes timing mid-game (PCSX-ReARMed on a PAL
            // disc, 50 Hz) re-declares everything here. Timing drives the
            // frontend's pacing and audio format, so it must follow.
            if (data && active_session) {
                const struct retro_system_av_info *av_info = data;
                active_session->fps = av_info->timing.fps;
                active_session->audio_sample_rate = av_info->timing.sample_rate;
                active_session->display_aspect_ratio =
                    av_info->geometry.aspect_ratio > 0 ? av_info->geometry.aspect_ratio : 0;
            }
            return true;
        case RETRO_ENVIRONMENT_SET_SUPPORT_ACHIEVEMENTS:
            return true;
        default:
            return false;
    }
}

void channel3_libretro_convert_frame(unsigned pixel_format,
                                  const void *source,
                                  size_t source_pitch,
                                  unsigned width,
                                  unsigned height,
                                  uint32_t *destination) {
    if (!source || !destination || width == 0 || height == 0) return;
    const size_t output_pitch = (size_t)width * sizeof(uint32_t);
    const uint8_t *source_bytes = source;
    if (pixel_format == RETRO_PIXEL_FORMAT_RGB565) {
        for (unsigned y = 0; y < height; y++) {
            const uint16_t *source_row = (const uint16_t *)(source_bytes + y * source_pitch);
            uint32_t *output_row = (uint32_t *)((uint8_t *)destination + y * output_pitch);
            for (unsigned x = 0; x < width; x++) {
                const uint16_t pixel = source_row[x];
                const uint8_t red = (uint8_t)((pixel >> 11) * 255 / 31);
                const uint8_t green = (uint8_t)(((pixel >> 5) & 0x3F) * 255 / 63);
                const uint8_t blue = (uint8_t)((pixel & 0x1F) * 255 / 31);
                output_row[x] = ((uint32_t)red << 16) | ((uint32_t)green << 8) | blue;
            }
        }
    } else if (pixel_format == RETRO_PIXEL_FORMAT_0RGB1555) {
        // 0RGB1555: bit 15 unused, then 5 bits each of red, green, blue.
        for (unsigned y = 0; y < height; y++) {
            const uint16_t *source_row = (const uint16_t *)(source_bytes + y * source_pitch);
            uint32_t *output_row = (uint32_t *)((uint8_t *)destination + y * output_pitch);
            for (unsigned x = 0; x < width; x++) {
                const uint16_t pixel = source_row[x];
                const uint8_t red = (uint8_t)(((pixel >> 10) & 0x1F) * 255 / 31);
                const uint8_t green = (uint8_t)(((pixel >> 5) & 0x1F) * 255 / 31);
                const uint8_t blue = (uint8_t)((pixel & 0x1F) * 255 / 31);
                output_row[x] = ((uint32_t)red << 16) | ((uint32_t)green << 8) | blue;
            }
        }
    } else {
        // XRGB8888: already 0x00RRGGBB, copy row by row honoring the stride.
        for (unsigned y = 0; y < height; y++) {
            memcpy((uint8_t *)destination + y * output_pitch, source_bytes + y * source_pitch, output_pitch);
        }
    }
}

static void video_refresh(const void *data, unsigned width, unsigned height, size_t pitch) {
    if (!active_session || !data || width == 0 || height == 0) return;
    const bool is_16bit = active_session->pixel_format == RETRO_PIXEL_FORMAT_RGB565 ||
                          active_session->pixel_format == RETRO_PIXEL_FORMAT_0RGB1555;
    const size_t source_bytes_per_pixel = is_16bit ? sizeof(uint16_t) : sizeof(uint32_t);
    if (pitch < width * source_bytes_per_pixel) return;
    const size_t output_pitch = width * sizeof(uint32_t);
    uint32_t *replacement = realloc(active_session->frame, output_pitch * height);
    if (!replacement) return;
    active_session->frame = replacement;
    channel3_libretro_convert_frame(active_session->pixel_format, data, pitch, width, height, active_session->frame);
    active_session->width = width;
    active_session->height = height;
    active_session->pitch = output_pitch;
    active_session->frame_count++;
}

static size_t audio_sample_batch(const int16_t *data, size_t frames) {
    if (!active_session || !data || frames == 0 || frames > SIZE_MAX / 2) return 0;
    const size_t samples = frames * 2;
    if (samples > SIZE_MAX - active_session->audio_samples) return 0;
    const size_t required = active_session->audio_samples + samples;
    if (required > active_session->audio_capacity) {
        int16_t *replacement = realloc(active_session->audio, required * sizeof(*replacement));
        if (!replacement) return 0;
        active_session->audio = replacement;
        active_session->audio_capacity = required;
    }
    memcpy(active_session->audio + active_session->audio_samples, data, samples * sizeof(*data));
    active_session->audio_samples = required;
    return frames;
}

// Some cores submit audio one frame at a time instead of batching; both
// callbacks must exist or a core would invoke a NULL function pointer.
static void audio_sample(int16_t left, int16_t right) {
    const int16_t frame[2] = {left, right};
    audio_sample_batch(frame, 1);
}

static void input_poll(void) {}

static int16_t input_state(unsigned port, unsigned device, unsigned index, unsigned id) {
    if (!active_session || port >= 4) return 0;
    const Channel3LibretroInput *input = &active_session->inputs[port];
    if (device == RETRO_DEVICE_ANALOG) {
        if (index == RETRO_DEVICE_INDEX_ANALOG_LEFT) {
            if (id == RETRO_DEVICE_ID_ANALOG_X) return input->left_stick_x;
            if (id == RETRO_DEVICE_ID_ANALOG_Y) return input->left_stick_y;
        } else if (index == RETRO_DEVICE_INDEX_ANALOG_RIGHT) {
            if (id == RETRO_DEVICE_ID_ANALOG_X) return input->right_stick_x;
            if (id == RETRO_DEVICE_ID_ANALOG_Y) return input->right_stick_y;
        }
        return 0;
    }
    if (device != RETRO_DEVICE_JOYPAD) return 0;
    switch (id) {
        case 0: return input->secondary; // Game Boy B
        case 1: return input->tertiary; // SNES Y
        case 2: return input->select;
        case 3: return input->start;
        case 4: return input->up;
        case 5: return input->down;
        case 6: return input->left;
        case 7: return input->right;
        case 8: return input->primary; // Game Boy A
        case 9: return input->quaternary; // SNES X
        case 10: return input->left_shoulder;
        case 11: return input->right_shoulder;
        case RETRO_DEVICE_ID_JOYPAD_L2: return input->left_trigger;
        case RETRO_DEVICE_ID_JOYPAD_R2: return input->right_trigger;
        default: return 0;
    }
}

static bool resolve_symbol(void *module, const char *name, void *destination, char *error, size_t error_length) {
    void *symbol = dlsym(module, name);
    if (!symbol) {
        set_error(error, error_length, "libretro module is missing %s", name);
        return false;
    }
    memcpy(destination, &symbol, sizeof(symbol));
    return true;
}

Channel3LibretroSession *channel3_libretro_create(const char *core_path,
                                            const char *system_directory,
                                            char *error,
                                            size_t error_length) {
    return channel3_libretro_create_with_options(core_path, system_directory, NULL, 0, error, error_length);
}

// Records an override on a session that is not yet active (creation), so it
// is in place before the core's environment callback ever fires.
static bool store_option_override(Channel3LibretroSession *session, const char *key, const char *value) {
    if (!key || !value || *key == '\0') return false;
    for (size_t index = 0; index < session->option_override_count; index++) {
        if (strcmp(session->option_overrides[index].key, key) == 0) {
            char *replacement = strdup(value);
            if (!replacement) return false;
            free(session->option_overrides[index].value);
            session->option_overrides[index].value = replacement;
            return true;
        }
    }
    Channel3CoreOption *grown = realloc(session->option_overrides,
                                        (session->option_override_count + 1) * sizeof(*grown));
    if (!grown) return false;
    session->option_overrides = grown;
    char *key_copy = strdup(key);
    char *value_copy = strdup(value);
    if (!key_copy || !value_copy) {
        free(key_copy);
        free(value_copy);
        return false;
    }
    session->option_overrides[session->option_override_count].key = key_copy;
    session->option_overrides[session->option_override_count].value = value_copy;
    session->option_override_count++;
    return true;
}

Channel3LibretroSession *channel3_libretro_create_with_options(const char *core_path,
                                                         const char *system_directory,
                                                         const Channel3LibretroCoreOption *options,
                                                         size_t option_count,
                                                         char *error,
                                                         size_t error_length) {
    if (active_session) {
        set_error(error, error_length, "only one libretro session may run at a time");
        return NULL;
    }
    if (!core_path || !system_directory) {
        set_error(error, error_length, "a bundled core and system directory are required");
        return NULL;
    }
    Channel3LibretroSession *session = calloc(1, sizeof(*session));
    if (!session) {
        set_error(error, error_length, "unable to allocate libretro session");
        return NULL;
    }
    snprintf(session->system_directory, sizeof(session->system_directory), "%s", system_directory);
    for (size_t index = 0; index < option_count; index++) {
        if (!store_option_override(session, options[index].key, options[index].value)) {
            set_error(error, error_length, "unable to record core option %s",
                      options[index].key ? options[index].key : "(null)");
            release_option_overrides(session);
            free(session);
            return NULL;
        }
    }
    session->module = dlopen(core_path, RTLD_NOW | RTLD_LOCAL);
    if (!session->module) {
        set_error(error, error_length, "unable to load bundled libretro module: %s", dlerror());
        free(session);
        return NULL;
    }
#define RESOLVE(member, symbol) if (!resolve_symbol(session->module, symbol, &session->member, error, error_length)) goto failed
    RESOLVE(set_environment, "retro_set_environment");
    RESOLVE(set_video_refresh, "retro_set_video_refresh");
    RESOLVE(set_audio_sample, "retro_set_audio_sample");
    RESOLVE(set_audio_sample_batch, "retro_set_audio_sample_batch");
    RESOLVE(set_input_poll, "retro_set_input_poll");
    RESOLVE(set_input_state, "retro_set_input_state");
    RESOLVE(init, "retro_init");
    RESOLVE(deinit, "retro_deinit");
    RESOLVE(set_controller_port_device, "retro_set_controller_port_device");
    RESOLVE(reset, "retro_reset");
    RESOLVE(run, "retro_run");
    RESOLVE(load_game, "retro_load_game");
    RESOLVE(unload_game, "retro_unload_game");
    RESOLVE(serialize_size, "retro_serialize_size");
    RESOLVE(serialize, "retro_serialize");
    RESOLVE(unserialize, "retro_unserialize");
    RESOLVE(get_memory_data, "retro_get_memory_data");
    RESOLVE(get_memory_size, "retro_get_memory_size");
    RESOLVE(get_system_av_info, "retro_get_system_av_info");
#undef RESOLVE
    retro_api_version_t api_version = NULL;
    if (!resolve_symbol(session->module, "retro_api_version", &api_version, error, error_length)) goto failed;
    if (api_version() != RETRO_API_VERSION) {
        set_error(error, error_length, "libretro module has an unsupported API version");
        goto failed;
    }
    active_session = session;
    session->set_environment(environment);
    session->set_video_refresh(video_refresh);
    session->set_audio_sample(audio_sample);
    session->set_audio_sample_batch(audio_sample_batch);
    session->set_input_poll(input_poll);
    session->set_input_state(input_state);
    session->init();
    for (unsigned port = 0; port < 4; port++) {
        session->set_controller_port_device(port, RETRO_DEVICE_JOYPAD);
    }
    return session;

failed:
    dlclose(session->module);
    release_option_overrides(session);
    free(session);
    return NULL;
}

bool channel3_libretro_probe(const char *core_path,
                          const char *system_directory,
                          char *error,
                          size_t error_length) {
    Channel3LibretroSession *session = channel3_libretro_create(core_path, system_directory, error, error_length);
    if (!session) return false;
    channel3_libretro_destroy(session);
    return true;
}

bool channel3_libretro_probe_load(const char *core_path,
                               const char *system_directory,
                               const char *rom_path,
                               bool *loaded_content,
                               char *error,
                               size_t error_length) {
    return channel3_libretro_probe_load_with_options(core_path, system_directory, rom_path, NULL, 0,
                                                     loaded_content, error, error_length);
}

bool channel3_libretro_probe_load_with_options(const char *core_path,
                                            const char *system_directory,
                                            const char *rom_path,
                                            const Channel3LibretroCoreOption *options,
                                            size_t option_count,
                                            bool *loaded_content,
                                            char *error,
                                            size_t error_length) {
    if (loaded_content) *loaded_content = false;
    Channel3LibretroSession *session = channel3_libretro_create_with_options(core_path, system_directory, options,
                                                                             option_count, error, error_length);
    if (!session) return false;
    // A rejected load leaves the core's reason in `error` (the probe itself
    // still succeeds): tests use it to tell "bad ROM" from "bad host".
    const bool loaded = channel3_libretro_load_rom(session, rom_path, error, error_length);
    if (loaded_content) *loaded_content = loaded;
    channel3_libretro_destroy(session);
    return true;
}

bool channel3_libretro_set_option(Channel3LibretroSession *session, const char *key, const char *value) {
    if (!session || active_session != session) return false;
    if (!store_option_override(session, key, value)) return false;
    session->options_changed = true;
    return true;
}

bool channel3_libretro_load_rom(Channel3LibretroSession *session, const char *rom_path, char *error, size_t error_length) {
    if (!session || active_session != session || !rom_path) {
        set_error(error, error_length, "libretro session is not active");
        return false;
    }
    FILE *file = fopen(rom_path, "rb");
    if (!file) {
        set_error(error, error_length, "unable to read local ROM");
        return false;
    }
    if (fseek(file, 0, SEEK_END) != 0) goto read_failed;
    long length = ftell(file);
    if (length <= 0 || (unsigned long)length > SIZE_MAX) goto read_failed;
    rewind(file);
    uint8_t *data = malloc((size_t)length);
    if (!data || fread(data, 1, (size_t)length, file) != (size_t)length) {
        free(data);
        goto read_failed;
    }
    fclose(file);
    struct retro_game_info game = {.path = rom_path, .data = data, .size = (size_t)length, .meta = NULL};
    last_core_error[0] = '\0';
    if (!session->load_game(&game)) {
        free(data);
        if (last_core_error[0]) {
            set_error(error, error_length, "the bundled core rejected this ROM (%s)", last_core_error);
        } else {
            set_error(error, error_length, "the bundled core rejected this ROM");
        }
        return false;
    }
    session->rom_data = data;
    session->rom_size = (size_t)length;
    session->loaded = true;
    struct retro_system_av_info av_info = {0};
    session->get_system_av_info(&av_info);
    session->audio_sample_rate = av_info.timing.sample_rate;
    session->fps = av_info.timing.fps;
    session->display_aspect_ratio = av_info.geometry.aspect_ratio > 0 ? av_info.geometry.aspect_ratio : 0;
    return true;

read_failed:
    fclose(file);
    set_error(error, error_length, "unable to read local ROM");
    return false;
}

bool channel3_libretro_run(Channel3LibretroSession *session, Channel3LibretroInput input) {
    return channel3_libretro_run_inputs(session, &input, 1);
}

bool channel3_libretro_run_inputs(Channel3LibretroSession *session,
                               const Channel3LibretroInput *inputs,
                               size_t input_count) {
    if (!session || active_session != session || !session->loaded) return false;
    memset(session->inputs, 0, sizeof(session->inputs));
    if (inputs && input_count > 0) {
        const size_t count = input_count < 4 ? input_count : 4;
        memcpy(session->inputs, inputs, count * sizeof(*inputs));
    }
    session->run();
    return session->frame != NULL;
}

void channel3_libretro_reset(Channel3LibretroSession *session) {
    if (session && active_session == session && session->loaded) session->reset();
}

size_t channel3_libretro_serialize_size(const Channel3LibretroSession *session) {
    if (!session || active_session != session || !session->loaded) return 0;
    return session->serialize_size();
}

bool channel3_libretro_serialize(Channel3LibretroSession *session, void *destination, size_t size) {
    if (!session || active_session != session || !session->loaded || !destination || size == 0) return false;
    return session->serialize(destination, size);
}

bool channel3_libretro_unserialize(Channel3LibretroSession *session, const void *data, size_t size) {
    if (!session || active_session != session || !session->loaded || !data || size == 0) return false;
    // A state arrives from the server, so its length is whatever was stored
    // there: truncated, or written by another core. libretro promises a core
    // a buffer of retro_serialize_size() bytes, and plenty of cores read that
    // much whatever `size` says. A short state is therefore handed over in a
    // zero-filled buffer of the full size, so the core's read stays inside
    // memory the host owns; `size` still reports what was really supplied.
    const size_t expected = session->serialize_size();
    if (expected > size) {
        uint8_t *padded = calloc(1, expected);
        if (!padded) return false;
        memcpy(padded, data, size);
        const bool restored = session->unserialize(padded, size);
        free(padded);
        return restored;
    }
    return session->unserialize(data, size);
}

size_t channel3_libretro_save_ram_size(const Channel3LibretroSession *session) {
    if (!session || active_session != session || !session->loaded) return 0;
    return session->get_memory_size(RETRO_MEMORY_SAVE_RAM);
}

bool channel3_libretro_copy_save_ram(Channel3LibretroSession *session, void *destination, size_t size) {
    if (!session || active_session != session || !session->loaded || !destination || size == 0) return false;
    if (session->get_memory_size(RETRO_MEMORY_SAVE_RAM) != size) return false;
    const void *source = session->get_memory_data(RETRO_MEMORY_SAVE_RAM);
    if (!source) return false;
    memcpy(destination, source, size);
    return true;
}

bool channel3_libretro_load_save_ram(Channel3LibretroSession *session, const void *data, size_t size) {
    if (!session || active_session != session || !session->loaded || !data || size == 0) return false;
    if (session->get_memory_size(RETRO_MEMORY_SAVE_RAM) != size) return false;
    void *destination = session->get_memory_data(RETRO_MEMORY_SAVE_RAM);
    if (!destination) return false;
    memcpy(destination, data, size);
    return true;
}

const uint32_t *channel3_libretro_frame(const Channel3LibretroSession *session) { return session ? session->frame : NULL; }
unsigned channel3_libretro_frame_width(const Channel3LibretroSession *session) { return session ? session->width : 0; }
unsigned channel3_libretro_frame_height(const Channel3LibretroSession *session) { return session ? session->height : 0; }
size_t channel3_libretro_frame_pitch(const Channel3LibretroSession *session) { return session ? session->pitch : 0; }
uint64_t channel3_libretro_frame_count(const Channel3LibretroSession *session) { return session ? session->frame_count : 0; }
double channel3_libretro_audio_sample_rate(const Channel3LibretroSession *session) { return session ? session->audio_sample_rate : 0; }
double channel3_libretro_frames_per_second(const Channel3LibretroSession *session) { return session ? session->fps : 0; }
float channel3_libretro_display_aspect_ratio(const Channel3LibretroSession *session) { return session ? session->display_aspect_ratio : 0; }
size_t channel3_libretro_pending_audio_frames(const Channel3LibretroSession *session) { return session ? session->audio_samples / 2 : 0; }

size_t channel3_libretro_copy_audio(Channel3LibretroSession *session, int16_t *destination, size_t destination_frames) {
    if (!session || !destination || destination_frames == 0) return 0;
    const size_t frames = session->audio_samples / 2 < destination_frames ? session->audio_samples / 2 : destination_frames;
    const size_t samples = frames * 2;
    memcpy(destination, session->audio, samples * sizeof(*destination));
    if (samples < session->audio_samples) {
        memmove(session->audio, session->audio + samples, (session->audio_samples - samples) * sizeof(*session->audio));
    }
    session->audio_samples -= samples;
    return frames;
}

void channel3_libretro_destroy(Channel3LibretroSession *session) {
    if (!session) return;
    if (active_session == session) {
        if (session->loaded) session->unload_game();
        session->deinit();
        active_session = NULL;
    }
    release_core_options(session);
    release_option_overrides(session);
    free(session->rom_data);
    free(session->frame);
    free(session->audio);
    if (session->module) dlclose(session->module);
    free(session);
}
