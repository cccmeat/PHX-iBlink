#include "Rules.h"
#include <assert.h>
#include <stdio.h>
#include <stdint.h>

static uint32_t seed = 0x00300010;
static uint32_t pick(uint32_t n) {
    seed ^= seed << 13;
    seed ^= seed >> 17;
    seed ^= seed << 5;
    return seed % n;
}
int main(void) {
    int64_t t=1800000000;
    PauseState s=pa_step((PauseState){0},PA_BEGIN,t,0,0);
    for (int i=0;i<150000;i++) {
        int64_t generation=s.generation;
        int action=PA_TICK;
        int64_t n=0;
        t+=pick(5)==0 ? pick(1700) : pick(66);
        if (pick(500)==0) action=PA_GRANT;
        else if (pick(90)==0) action=PA_REARM;
        else if (s.phase==PA_PLAY) {
            action=PA_MINUTE;
            n=pick(7)==0 ? pick(36) : s.threshold+1;
        } else if(s.phase==PA_REST) action=PA_EXTEND;
        else if(s.phase==PA_EXTRA) { action=PA_EXTRA_MINUTE; n=s.extra+1; }
        if(pick(6)==0 && (action==PA_MINUTE || action==PA_EXTRA_MINUTE)) generation--;
        PauseState next=pa_step(s,action,t,generation,n);
        assert(pa_valid(next));
        assert(next.generation>=s.generation);
        assert(!pa_locked(next) || pa_until(next)>t);
        if(next.phase==PA_PLAY) assert(next.offset+next.threshold<30);
        if(next.phase==PA_EXTRA || next.phase==PA_REPAY) {
            assert(next.start==next.anchor+600+next.extra*90);
            assert(next.start<=next.anchor+1500);
        }
        if(action==PA_GRANT) assert(pa_wake(next)==t+3600);
        if(action==PA_EXTEND && next.phase==PA_EXTRA) assert(pa_offer(s,t));
        if(next.phase==PA_PLAY && s.phase==PA_PLAY && generation!=s.generation)
            assert(s.offset+s.threshold==next.offset+next.threshold);
        PauseState settled=pa_step(next,PA_TICK,t,0,0);
        assert(settled.start==next.start && settled.phase==next.phase);
        s=next;
    }
    puts("PASS: 150000 deterministic state transitions including out-of-order callbacks");
}
