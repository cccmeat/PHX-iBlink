#include "Rules.h"
#include <limits.h>

static PauseState fresh(PauseState s, int64_t now) {
    return (PauseState){.version=1, .generation=s.generation+1, .phase=PA_PLAY, .start=now};
}
int pa_valid(PauseState s) {
    return s.version==1 && s.generation>0 && s.generation<INT64_MAX-1 &&
      s.phase>=PA_OFF && s.phase<=PA_LONG_REST && s.offset>=0 && s.offset<30 &&
      s.threshold>=0 && s.threshold<30-s.offset && s.extra>=0 && s.extra<=10 &&
      s.start>0 && s.start<4102444800LL && s.anchor>=0 && s.anchor<4102444800LL &&
      s.previous>=0 && s.previous<4102444800LL && s.accepted>=0 && s.accepted<4102444800LL;
}
int pa_locked(PauseState s) {
    return s.phase==PA_REST || s.phase==PA_REPAY || s.phase==PA_LONG_REST;
}
int pa_offer(PauseState s, int64_t now) {
    return s.phase==PA_REST && now>=s.anchor && now<s.anchor+60;
}
int64_t pa_until(PauseState s) {
    return s.phase==PA_OFF || s.phase==PA_PLAY ? 0 : s.start;
}
int64_t pa_wake(PauseState s) {
    if (s.phase==PA_EXTRA) return s.anchor+600;
    if (s.phase==PA_LONG) return s.anchor+3600;
    return pa_until(s);
}
static PauseState settle(PauseState s, int64_t t) {
    if (s.phase==PA_EXTRA && t>=s.anchor+600) s.phase=PA_REPAY;
    if (s.phase==PA_LONG && t>=s.anchor+3600) s.phase=PA_LONG_REST;
    if (pa_locked(s) && t>=s.start) {
        // Keep B's generation, start and registered events. Ignore late A and X.
        s.phase=PA_PLAY;
        s.extra=s.accepted=s.anchor=0;
    }
    return s;
}
PauseState pa_step(PauseState s, int action, int64_t t, int64_t g, int64_t n) {
    if (action==PA_BEGIN || action==PA_STOP) {
        s=fresh(s,t);
        if (action==PA_STOP) s.phase=PA_OFF;
        return s;
    }
    if (s.phase==PA_OFF) return s;
    if (action==PA_GRANT) {
        s=fresh(s,t);
        s.phase=PA_LONG;
        s.anchor=t;
        s.start=t+3600+1200;
        return s;
    }
    if (action==PA_EXTEND && pa_offer(s,t)) {
        s.phase=PA_EXTRA;
        s.generation++; // invalidate the original B
        s.accepted=t;
        return s;
    }
    // A valid late extension threshold can adjust an unsettled deadline only.
    if (action==PA_EXTRA_MINUTE && g==s.generation &&
        (s.phase==PA_EXTRA || s.phase==PA_REPAY) &&
        n>s.extra && n<=10 && t+2>=s.accepted+n*60 &&
        s.accepted+n*60<=s.anchor+602) {
        s.extra=n;
        s.start=s.anchor+600+n*90;
    }
    s=settle(s,t);
    if (s.phase!=PA_PLAY || g!=s.generation) return s;
    if (action==PA_REARM) {
        // Carry confirmed minutes when repairing missing registrations.
        int64_t carry=s.offset+s.threshold;
        int64_t last=s.previous;
        s=fresh(s,t);
        s.offset=carry;
        s.previous=last;
        return s;
    }
    if (action!=PA_MINUTE || n<=s.threshold || n>30-s.offset ||
        t+2<s.start+n*60) return s;
    int64_t delta=n-s.threshold;
    if (s.previous>0 && t-s.previous-delta*60>=600) {
        // Credit the minutes reported since the last callback to the new cycle.
        s=fresh(s,t);
        s.offset=delta;
        s.previous=t;
        return s;
    }
    s.threshold=n;
    s.previous=t;
    if (s.offset+n>=30) {
        s=fresh(s,t);
        s.phase=PA_REST;
        s.anchor=t;
        s.start=t+600;
    }
    return s;
}
