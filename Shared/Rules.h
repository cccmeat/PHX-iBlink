#pragma once
#include <stdint.h>

// Persisted as a versioned record of fixed-width integers. No pointers or timers.
enum { PA_OFF, PA_PLAY, PA_REST, PA_EXTRA, PA_REPAY, PA_LONG, PA_LONG_REST };
enum { PA_TICK, PA_MINUTE, PA_EXTRA_MINUTE, PA_EXTEND, PA_GRANT, PA_BEGIN, PA_STOP, PA_REARM };
typedef struct {
    int64_t version, generation, phase;
    int64_t start;     // Planned start of the active or upcoming normal-use monitor
    int64_t anchor;    // Start of ordinary rest or of the one-hour exception
    int64_t previous;  // Last received normal threshold, wall time
    int64_t offset, threshold, extra, accepted;
} PauseState;
int64_t pa_until(PauseState s);
int pa_locked(PauseState s);
int pa_offer(PauseState s, int64_t now);
int64_t pa_wake(PauseState s);
int pa_valid(PauseState s);
PauseState pa_step(PauseState s, int action, int64_t now, int64_t generation, int64_t minute);
