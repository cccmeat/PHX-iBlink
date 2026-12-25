#include "Rules.h"
#include <assert.h>
#include <stdio.h>

static const int64_t zero=1800000000;
static PauseState run(PauseState s,int action,int64_t sec,int n){
    PauseState r=pa_step(s,action,zero+sec,s.generation,n);
    assert(pa_valid(r));
    return r;
}
int main(void) {
    PauseState p=run((PauseState){0},PA_BEGIN,0,0);
    PauseState r=run(p,PA_MINUTE,1800,30);
    assert(pa_locked(r) && pa_until(r)==zero+2400);
    assert(pa_offer(r,zero+1859) && !pa_offer(r,zero+1860));
    assert(run(r,PA_EXTEND,1860,0).phase==PA_REST);
    PauseState x=run(r,PA_EXTEND,1850,0);
    assert(pa_wake(x)==zero+2400 && run(x,PA_EXTEND,1852,0).generation==x.generation);
    assert(run(x,PA_EXTRA_MINUTE,2400,10).phase==PA_PLAY);
    assert(run(p,PA_MINUTE,5,30).threshold==0);
    PauseState q=run(p,PA_MINUTE,600,10);
    assert(run(q,PA_MINUTE,625,9).threshold==10);
    assert(run(q,PA_MINUTE,700,10).previous==zero+600);
    assert(run(q,PA_MINUTE,1259,11).threshold==11);
    PauseState j=run(q,PA_MINUTE,1260,11);
    assert(j.offset==1 && j.threshold==0 && j.generation>q.generation);
    assert(run(j,PA_MINUTE,3000,29).phase==PA_REST);
    assert(run(q,PA_MINUTE,1380,13).offset==3);
    assert(run(run(p,PA_MINUTE,1740,29),PA_MINUTE,2400,30).offset==1);
    assert(run(run(q,PA_MINUTE,1320,20),PA_MINUTE,2040,30).phase==PA_REST);
    assert(run(q,PA_REARM,610,0).offset==10);
    PauseState b=run(r,PA_MINUTE,2460,1);
    assert(b.phase==PA_PLAY && b.generation==r.generation && b.threshold==1);
    assert(run(b,PA_MINUTE,4200,30).phase==PA_REST);
    for (int u=0;u<=10;u++){
        for (int delay=0;delay<=600-u*60;delay+=60) {
            x=run(r,PA_EXTEND,1800,0);
            for(int i=1;i<=u;i++) x=run(x,PA_EXTRA_MINUTE,1800+delay+i*60,i);
            int due=2400+90*u;
            if(u) assert(pa_locked(run(x,PA_TICK,due-1,0)));
            PauseState y=run(x,PA_TICK,due,0);
            assert(y.phase==PA_PLAY && y.start==zero+due);
            assert(run(y,PA_EXTRA_MINUTE,due+1,10).phase==PA_PLAY);
            assert(run(x,PA_TICK,3600,0).phase==PA_PLAY);
        }
    }
    x=run(run(r,PA_EXTEND,1800,0),PA_EXTRA_MINUTE,1860,1);
    assert(run(x,PA_TICK,2430,0).phase==PA_REPAY);
    assert(run(run(x,PA_TICK,2430,0),PA_EXTRA_MINUTE,2440,2).start==zero+2580);
    assert(pa_step(x,PA_MINUTE,zero+2460,r.generation,1).threshold==0);
    PauseState h=run(q,PA_GRANT,975,0);
    assert(pa_wake(h)==zero+4575 && run(h,PA_TICK,4574,0).phase==PA_LONG);
    assert(run(h,PA_TICK,4575,0).phase==PA_LONG_REST);
    assert(!pa_offer(run(h,PA_TICK,4575,0),zero+4576));
    assert(run(h,PA_TICK,5775,0).phase==PA_PLAY);
    assert(run(run(r,PA_STOP,1820,0),PA_TICK,4000,0).phase==PA_OFF);
    puts("PASS: normal, gap reset, missed thresholds, 66 extension timelines, stale events, repair, parent grant and stop");
}
