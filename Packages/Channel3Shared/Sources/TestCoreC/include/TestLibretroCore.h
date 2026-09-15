#ifndef CHANNEL3_TEST_LIBRETRO_CORE_H
#define CHANNEL3_TEST_LIBRETRO_CORE_H

/*
 * Marker symbol that tests resolve with dladdr to recover this fixture's
 * on-disk path, so the real libretro host can dlopen it exactly like a
 * bundled core. The fixture itself is a minimal, self-contained libretro
 * module (no third-party source) that reports a fixed block of battery SRAM,
 * used only to round-trip the host's save-RAM plumbing in unit tests.
 */
void channel3_test_core_marker(void);

#endif
