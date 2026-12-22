#include "AudioRing.h"

#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

// Indices are running frame counts, never wrapped: the slot is `index & mask`
// and depth is a plain subtraction. At 48 kHz a 64-bit count lasts longer than
// the hardware will.
struct Channel3AudioRing {
    int16_t *samples;
    size_t capacity;
    size_t mask;
    // Written by the producer only.
    _Atomic uint64_t write_index;
    // "Discard everything before this." Set by the producer; the consumer
    // moves `read_index` up to it. Monotonic, so a repeat flush is harmless.
    _Atomic uint64_t flush_index;
    _Atomic size_t start_threshold;
    // Written by the consumer only.
    _Atomic uint64_t read_index;
    _Atomic uint64_t rendered_frames;
    _Atomic uint64_t flushed_frames;
    _Atomic uint64_t skipped_frames;
    _Atomic uint64_t underruns;
    _Atomic uint64_t starved_frames;
    _Atomic bool playing;
    // Set when playback runs dry, cleared when it restarts or is flushed:
    // silence rendered while it is set is a gap the user did not ask for.
    _Atomic bool starving;
};

static size_t round_up_to_power_of_two(size_t value) {
    size_t result = 1;
    while (result < value) {
        if (result > SIZE_MAX / 2) return 0;
        result <<= 1;
    }
    return result;
}

Channel3AudioRing *channel3_audio_ring_create(size_t capacity_frames, size_t start_threshold_frames) {
    const size_t capacity = capacity_frames ? round_up_to_power_of_two(capacity_frames) : 0;
    if (!capacity || capacity > SIZE_MAX / (2 * sizeof(int16_t))) return NULL;
    Channel3AudioRing *ring = calloc(1, sizeof(*ring));
    if (!ring) return NULL;
    ring->samples = calloc(capacity * 2, sizeof(*ring->samples));
    if (!ring->samples) {
        free(ring);
        return NULL;
    }
    ring->capacity = capacity;
    ring->mask = capacity - 1;
    atomic_init(&ring->write_index, 0);
    atomic_init(&ring->flush_index, 0);
    atomic_init(&ring->read_index, 0);
    atomic_init(&ring->rendered_frames, 0);
    atomic_init(&ring->flushed_frames, 0);
    atomic_init(&ring->skipped_frames, 0);
    atomic_init(&ring->underruns, 0);
    atomic_init(&ring->starved_frames, 0);
    atomic_init(&ring->playing, false);
    atomic_init(&ring->starving, false);
    atomic_init(&ring->start_threshold, 0);
    channel3_audio_ring_set_start_threshold(ring, start_threshold_frames);
    return ring;
}

void channel3_audio_ring_destroy(Channel3AudioRing *ring) {
    if (!ring) return;
    free(ring->samples);
    free(ring);
}

size_t channel3_audio_ring_capacity(const Channel3AudioRing *ring) {
    return ring ? ring->capacity : 0;
}

void channel3_audio_ring_set_start_threshold(Channel3AudioRing *ring, size_t frames) {
    if (!ring) return;
    // A threshold the ring cannot hold would keep the gate shut for ever.
    const size_t clamped = frames > ring->capacity ? ring->capacity : frames;
    atomic_store_explicit(&ring->start_threshold, clamped ? clamped : 1, memory_order_relaxed);
}

size_t channel3_audio_ring_start_threshold(const Channel3AudioRing *ring) {
    return ring ? atomic_load_explicit(&ring->start_threshold, memory_order_relaxed) : 0;
}

size_t channel3_audio_ring_write(Channel3AudioRing *ring, const int16_t *interleaved_stereo, size_t frames) {
    if (!ring || !interleaved_stereo || !frames) return 0;
    const uint64_t write = atomic_load_explicit(&ring->write_index, memory_order_relaxed);
    // Space is measured against what the consumer has actually released, not
    // against a pending flush: the producer never writes over a frame the
    // consumer could still be copying.
    const uint64_t read = atomic_load_explicit(&ring->read_index, memory_order_acquire);
    const size_t used = (size_t)(write - read);
    const size_t space = used < ring->capacity ? ring->capacity - used : 0;
    const size_t accepted = frames < space ? frames : space;
    if (!accepted) return 0;

    const size_t start = (size_t)(write & ring->mask);
    const size_t first = accepted < ring->capacity - start ? accepted : ring->capacity - start;
    memcpy(ring->samples + start * 2, interleaved_stereo, first * 2 * sizeof(int16_t));
    if (first < accepted) {
        memcpy(ring->samples, interleaved_stereo + first * 2, (accepted - first) * 2 * sizeof(int16_t));
    }
    atomic_store_explicit(&ring->write_index, write + accepted, memory_order_release);
    return accepted;
}

void channel3_audio_ring_flush(Channel3AudioRing *ring) {
    if (!ring) return;
    const uint64_t write = atomic_load_explicit(&ring->write_index, memory_order_relaxed);
    atomic_store_explicit(&ring->flush_index, write, memory_order_release);
}

static void render_silence(float *left, float *right, size_t frames) {
    if (left) memset(left, 0, frames * sizeof(float));
    if (right) memset(right, 0, frames * sizeof(float));
}

size_t channel3_audio_ring_render(Channel3AudioRing *ring, float *left, float *right, size_t frames) {
    if (!ring) {
        render_silence(left, right, frames);
        return 0;
    }
    uint64_t read = atomic_load_explicit(&ring->read_index, memory_order_relaxed);
    bool playing = atomic_load_explicit(&ring->playing, memory_order_relaxed);
    bool starving = atomic_load_explicit(&ring->starving, memory_order_relaxed);

    const uint64_t flush = atomic_load_explicit(&ring->flush_index, memory_order_acquire);
    if (flush > read) {
        atomic_fetch_add_explicit(&ring->flushed_frames, flush - read, memory_order_relaxed);
        read = flush;
        atomic_store_explicit(&ring->read_index, read, memory_order_release);
        // A flush is a deliberate stop: what follows is a fresh start, and
        // the wait for it is not a gap.
        playing = false;
        starving = false;
    }

    const uint64_t write = atomic_load_explicit(&ring->write_index, memory_order_acquire);
    size_t available = (size_t)(write - read);
    const size_t threshold = atomic_load_explicit(&ring->start_threshold, memory_order_relaxed);
    if (!playing && available >= threshold) {
        // Start from exactly the threshold. The chunk that crossed it may
        // have overshot (a catch-up tick writes two or three frames at
        // once), and whatever is queued when playback starts is the depth
        // the queue then holds for the rest of the session. Skipping the
        // oldest surplus here keeps that depth — the delay — the same every
        // time, and keeps the queue's peak clear of the governor's ceiling.
        if (available > threshold) {
            const size_t surplus = available - threshold;
            read += surplus;
            available = threshold;
            atomic_store_explicit(&ring->read_index, read, memory_order_release);
            atomic_fetch_add_explicit(&ring->skipped_frames, surplus, memory_order_relaxed);
        }
        playing = true;
        starving = false;
    }

    size_t rendered = 0;
    if (playing) {
        rendered = available < frames ? available : frames;
        const float scale = 1.0f / 32768.0f;
        for (size_t frame = 0; frame < rendered; frame++) {
            const size_t slot = (size_t)((read + frame) & ring->mask) * 2;
            if (left) left[frame] = (float)ring->samples[slot] * scale;
            if (right) right[frame] = (float)ring->samples[slot + 1] * scale;
        }
        if (rendered) {
            atomic_store_explicit(&ring->read_index, read + rendered, memory_order_release);
            atomic_fetch_add_explicit(&ring->rendered_frames, rendered, memory_order_relaxed);
        }
        if (rendered < frames) {
            // Ran dry: stop here and rebuffer rather than play each late
            // chunk the instant it lands.
            playing = false;
            starving = true;
            atomic_fetch_add_explicit(&ring->underruns, 1, memory_order_relaxed);
        }
    }

    if (rendered < frames) {
        render_silence(left ? left + rendered : NULL, right ? right + rendered : NULL, frames - rendered);
        if (starving) {
            atomic_fetch_add_explicit(&ring->starved_frames, frames - rendered, memory_order_relaxed);
        }
    }
    atomic_store_explicit(&ring->playing, playing, memory_order_relaxed);
    atomic_store_explicit(&ring->starving, starving, memory_order_relaxed);
    return rendered;
}

size_t channel3_audio_ring_queued_frames(const Channel3AudioRing *ring) {
    if (!ring) return 0;
    const uint64_t write = atomic_load_explicit(&ring->write_index, memory_order_acquire);
    const uint64_t read = atomic_load_explicit(&ring->read_index, memory_order_acquire);
    const uint64_t flush = atomic_load_explicit(&ring->flush_index, memory_order_acquire);
    const uint64_t floor = read > flush ? read : flush;
    return write > floor ? (size_t)(write - floor) : 0;
}

Channel3AudioRingStats channel3_audio_ring_stats(const Channel3AudioRing *ring) {
    Channel3AudioRingStats stats = {0};
    if (!ring) return stats;
    stats.written_frames = atomic_load_explicit(&ring->write_index, memory_order_relaxed);
    stats.rendered_frames = atomic_load_explicit(&ring->rendered_frames, memory_order_relaxed);
    stats.flushed_frames = atomic_load_explicit(&ring->flushed_frames, memory_order_relaxed);
    stats.skipped_frames = atomic_load_explicit(&ring->skipped_frames, memory_order_relaxed);
    stats.underruns = atomic_load_explicit(&ring->underruns, memory_order_relaxed);
    stats.starved_frames = atomic_load_explicit(&ring->starved_frames, memory_order_relaxed);
    // A flush the consumer has not reached yet has already stopped playback
    // as far as anyone asking is concerned: the gate closes on its next
    // render, before another frame is played.
    const uint64_t read = atomic_load_explicit(&ring->read_index, memory_order_acquire);
    const uint64_t flush = atomic_load_explicit(&ring->flush_index, memory_order_acquire);
    stats.playing = atomic_load_explicit(&ring->playing, memory_order_relaxed) && flush <= read;
    return stats;
}
