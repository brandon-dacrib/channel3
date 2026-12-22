#ifndef CHANNEL3_AUDIO_RING_H
#define CHANNEL3_AUDIO_RING_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

/*
 * The audio queue between a libretro core and the audio hardware: a
 * single-producer, single-consumer ring of interleaved stereo int16 frames.
 *
 * The producer is whoever steps the core (the main thread); the consumer is
 * the audio render callback. Neither blocks, locks, or allocates after
 * creation, so the consumer side is safe on a real-time thread.
 *
 * The ring is also the jitter buffer. Output is gated: nothing plays until
 * `start_threshold` frames are waiting, and when playback runs dry the gate
 * closes again and stays closed until the queue has refilled to the threshold.
 * Playback always starts from exactly the threshold: anything older is
 * skipped. A late producer therefore costs one gap and a rebuffer, never a
 * queue that hovers at empty and clicks on every subsequent hiccup, and the
 * queue's depth in steady play is the same after every start. The depth it reports
 * is exact — frames written minus frames rendered — and owes nothing to
 * playback-completion callbacks or to the latency of the output device.
 */
typedef struct Channel3AudioRing Channel3AudioRing;

typedef struct {
    /* Frames accepted from the producer over the ring's life. */
    uint64_t written_frames;
    /* Frames of real audio handed to the hardware. */
    uint64_t rendered_frames;
    /* Frames discarded by `channel3_audio_ring_flush`. */
    uint64_t flushed_frames;
    /*
     * Frames skipped as playback started, so that it starts from exactly the
     * threshold. Written = rendered + flushed + skipped + still queued.
     */
    uint64_t skipped_frames;
    /*
     * Times playback ran dry mid-stream. Waiting for the first audio, or for
     * audio after a flush, is not an underrun.
     */
    uint64_t underruns;
    /*
     * Frames of silence rendered because of an underrun: from the moment the
     * queue ran dry until playback restarted. This is the gap the user heard.
     */
    uint64_t starved_frames;
    /* Whether the gate is open (audio is flowing to the hardware). */
    bool playing;
} Channel3AudioRingStats;

/*
 * `capacity_frames` is rounded up to a power of two. Returns NULL when the
 * capacity is zero or memory is unavailable.
 */
Channel3AudioRing *channel3_audio_ring_create(size_t capacity_frames, size_t start_threshold_frames);
void channel3_audio_ring_destroy(Channel3AudioRing *ring);
size_t channel3_audio_ring_capacity(const Channel3AudioRing *ring);

/* Producer side. */

/*
 * Appends up to `frames` interleaved stereo frames and returns how many were
 * accepted; the rest did not fit and are the caller's to count as dropped.
 */
size_t channel3_audio_ring_write(Channel3AudioRing *ring, const int16_t *interleaved_stereo, size_t frames);
/*
 * Discards everything queued and closes the gate. The queue reads as empty
 * at once; the consumer lets go of the discarded frames on its next render.
 */
void channel3_audio_ring_flush(Channel3AudioRing *ring);
/* Clamped to the capacity; takes effect the next time the gate is closed. */
void channel3_audio_ring_set_start_threshold(Channel3AudioRing *ring, size_t frames);
size_t channel3_audio_ring_start_threshold(const Channel3AudioRing *ring);

/* Consumer side. */

/*
 * Always fills `frames` samples in both channels: queued audio while the gate
 * is open, silence otherwise. Returns the frames of real audio rendered.
 */
size_t channel3_audio_ring_render(Channel3AudioRing *ring, float *left, float *right, size_t frames);

/* Either side. */

/* Frames written and not yet rendered or flushed. */
size_t channel3_audio_ring_queued_frames(const Channel3AudioRing *ring);
Channel3AudioRingStats channel3_audio_ring_stats(const Channel3AudioRing *ring);

#endif
