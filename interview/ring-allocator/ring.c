// A GPU command-ring allocator, in the shape of i915's legacy ringbuffer
// (intel_ring_begin, wait_for_space, request reserved_space, breadcrumbs).
// A simulated GPU executes what the CPU publishes. An independent checker
// verifies every guarantee the interview asked for, on every operation.
//
// Build and run:  cc -O2 -g -fsanitize=address,undefined ring.c -o ring && ./ring
// Usage: ./ring [requests] [seed] [gpu_speed]   (gpu_speed 1 = slowest)
// -DBUG=1..5 plants one bug each; the checker must catch it (see test.sh).
// Units are dwords (32-bit words), as commands are.

#include <assert.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// ---- configuration ---------------------------------------------------------

#define RING_DW      256u             // physical size; a power of two
#define RING_MASK    (RING_DW - 1)
#define GAP_DW       16u              // emit may never reach head (see space())
#define BREADCRUMB   6u               // dwords that report a request's completion
#define MAX_BEGIN    12u              // largest single ring_begin()
#define MAX_BEGINS   4u               // ring_begin() calls per request
#define MAX_REQS     64u
#ifndef BUG
#define BUG 0
#endif

#define MI_NOOP      0x00000000u      // padding: GPU skips it
#define CMD          0x10000000u      // an ordinary command dword
#define FENCE_WRITE  0x80000000u      // breadcrumb: GPU stores low bits as fence

// ---- state -----------------------------------------------------------------

struct request {
    uint32_t seqno;     // completion number
    uint32_t head;      // where its region begins (before any padding)
    uint32_t postfix;   // where its breadcrumb begins
    uint32_t tail;      // end of its region, published at submit
    uint32_t reserved;  // room held back for its breadcrumb while open
    int      submitted;
};

struct ring {
    uint32_t mem[RING_DW];
    uint32_t head;      // software head: everything before it is reusable
    uint32_t emit;      // next dword the CPU will write
    uint32_t tail;      // last position published to the GPU
    uint32_t next_seqno;

    // Submitted, not yet retired, oldest first (a request's timeline).
    struct request *outstanding[MAX_REQS];
    unsigned n_outstanding;
};

struct gpu {
    uint32_t hw_head;   // next dword the GPU executes
    uint32_t fence;     // last completed seqno, written by breadcrumbs
};

static struct ring R;
static struct gpu G;

// ---- independent checker (not used by the allocator) ----------------------

// Owner of each dword: 0 = never used, else the seqno of the request that
// wrote it. A request is "needed by the GPU" until its fence is written.
static uint32_t owner[RING_DW];
static int      building_seq_open; // seqno of the request being built, or 0
static unsigned long waits, wraps, reservation_wraps, ops;

static int gpu_still_needs(uint32_t seq) { return seq && seq > G.fence; }

static void check_region_free(uint32_t start, uint32_t len) {
    // Guarantee 1: nothing crosses the physical end.
    assert(start + len <= RING_DW && "packet crosses the physical end of memory");
    // Guarantee 2: nothing overwrites work the GPU still needs.
    for (uint32_t i = start; i < start + len; i++)
        assert(!gpu_still_needs(owner[i]) && "overwriting work the GPU still needs");
}

// ---- GPU simulator ---------------------------------------------------------

static void gpu_step(void) {
    if (G.hw_head == R.tail)
        return; // nothing published to execute
    uint32_t dw = R.mem[G.hw_head];
    // Guarantee 3: the GPU never executes a request that is still being built.
    assert(owner[G.hw_head] != (uint32_t)building_seq_open || !building_seq_open);
    if (dw & FENCE_WRITE)
        G.fence = dw & ~FENCE_WRITE;
    G.hw_head = (G.hw_head + 1) & RING_MASK;
}

// ---- allocator -------------------------------------------------------------

// Free dwords between emit and head. One gap is always kept, so that
// emit == head can only mean "empty", never "full" (hardware sees head == tail
// as idle).
static uint32_t space_from(uint32_t head, uint32_t emit) {
    return (head - emit - GAP_DW) & RING_MASK;
}
static uint32_t space(void) { return space_from(R.head, R.emit); }

static void retire_through(struct request *target) {
    // Requests complete in order, so retiring is popping from the front.
    while (R.n_outstanding) {
        struct request *rq = R.outstanding[0];
        assert(rq->seqno <= G.fence && "retiring an incomplete request");
        R.head = rq->postfix; // its commands are done; breadcrumb start is new head
        memmove(&R.outstanding[0], &R.outstanding[1], --R.n_outstanding * sizeof rq);
        int done = rq == target;
        free(rq);
        if (done)
            return;
    }
}

// Guarantee 5: wait only until enough becomes reusable. Pick the oldest
// request whose retirement alone frees `need`, wait for its fence, retire.
static void wait_for_space(uint32_t need) {
    for (unsigned i = BUG == 5 ? R.n_outstanding - 1 : 0; i < R.n_outstanding; i++) {
        struct request *rq = R.outstanding[i];
        if (space_from(rq->postfix, R.emit) < need)
            continue;
        // Checker: no earlier request would have been enough.
        for (unsigned j = 0; j < i; j++)
            assert(space_from(R.outstanding[j]->postfix, R.emit) < need);
        waits++;
        while (G.fence < rq->seqno)
            gpu_step(); // a real driver sleeps on the fence's interrupt
        retire_through(rq);
        assert(space() >= need);
        return;
    }
    fprintf(stderr, "request too large for this ring\n");
    abort();
}

static struct request *request_create(void) {
    struct request *rq = calloc(1, sizeof *rq);
    rq->seqno = ++R.next_seqno;
    rq->head = R.emit;
    rq->reserved = BUG == 1 ? 0 : BREADCRUMB; // closing must never fail for lack of room
    building_seq_open = rq->seqno;
    return rq;
}

// Allocate `n` dwords of commands for `rq`; returns where to write them.
static uint32_t *ring_begin(struct request *rq, uint32_t n) {
    uint32_t total = n + rq->reserved;
    uint32_t pad = 0;

    if (R.emit + total > RING_DW) {
        uint32_t remain = RING_DW - R.emit;
        if (R.emit + n > RING_DW && BUG != 3) {
            // Commands would cross the end: pad to the end, start at 0, and
            // need n + reserved there too.
            pad = remain;
            total = remain + n + rq->reserved;
        } else {
            // Only the reservation would cross. Commands stay here, but the
            // breadcrumb may have to wrap later, so room at the start must
            // already be free for it: the rest of the end, plus reserved.
            total = remain + rq->reserved;
            reservation_wraps++;
        }
    }

    if (total > space() && BUG != 2)
        wait_for_space(total);

    if (pad) {
        check_region_free(R.emit, pad);
        for (uint32_t i = 0; i < pad; i++) {
            R.mem[R.emit + i] = MI_NOOP;
            owner[R.emit + i] = rq->seqno;
        }
        R.emit = 0;
        wraps++;
    }

    check_region_free(R.emit, n);
    uint32_t *cs = &R.mem[R.emit];
    for (uint32_t i = 0; i < n; i++)
        owner[R.emit + i] = rq->seqno;
    R.emit = (R.emit + n) & RING_MASK; // reaching the end exactly means 0
    return cs;
}

// Close: give the reservation back and spend it on the breadcrumb itself.
static void request_close(struct request *rq) {
    unsigned long waits_before = waits;
    rq->reserved = 0;
    uint32_t *cs = ring_begin(rq, BREADCRUMB);
    // Guarantee 4: the reservation made this possible without waiting.
    assert(waits == waits_before && "breadcrumb had no room");
    rq->postfix = (uint32_t)(cs - R.mem);
    for (uint32_t i = 0; i < BREADCRUMB - 1; i++)
        cs[i] = MI_NOOP; // stands in for flushes before the fence write
    cs[BREADCRUMB - 1] = FENCE_WRITE | rq->seqno;
    rq->tail = R.emit;
}

static void request_submit(struct request *rq) {
    // A real driver orders the command writes before the tail write (wmb())
    // and then writes RING_TAIL. Only now may the GPU see this request.
    rq->submitted = 1;
    building_seq_open = 0;
    R.outstanding[R.n_outstanding++] = rq;
    assert(R.n_outstanding <= MAX_REQS);
    R.tail = rq->tail;
}

// ---- workload ---------------------------------------------------------------

static uint32_t rnd(uint32_t n) { return (uint32_t)(random() % n); }

int main(int argc, char **argv) {
    unsigned long requests = argc > 1 ? strtoul(argv[1], 0, 10) : 2000000;
    srandom(argc > 2 ? (unsigned)strtoul(argv[2], 0, 10) : 1);
    uint32_t speed = argc > 3 ? (uint32_t)strtoul(argv[3], 0, 10) : 1;

    for (unsigned long k = 0; k < requests; k++) {
        struct request *rq = request_create();
        unsigned begins = 1 + rnd(MAX_BEGINS);
        for (unsigned b = 0; b < begins; b++) {
            uint32_t n = 1 + rnd(MAX_BEGIN);
            uint32_t *cs = ring_begin(rq, n);
            if (BUG == 4)
                R.tail = R.emit; // publish an unfinished request
            for (uint32_t i = 0; i < n; i++)
                cs[i] = CMD | (rq->seqno & 0xffff); // the caller writes commands
            for (uint32_t s = rnd(2 * speed); s; s--)
                gpu_step(); // GPU runs while the CPU builds
            ops++;
        }
        request_close(rq);
        request_submit(rq);
        if (R.n_outstanding == MAX_REQS) { // a real driver throttles here
            while (G.fence < R.outstanding[0]->seqno)
                gpu_step();
            retire_through(R.outstanding[0]);
        }
        for (uint32_t s = rnd(8 * speed); s; s--)
            gpu_step();
        // Retire whatever has completed, as a real driver does in the background.
        while (R.n_outstanding && R.outstanding[0]->seqno <= G.fence)
            retire_through(R.outstanding[0]);
    }
    printf("ok: %lu requests, %lu begins, %lu waits, %lu wraps, %lu reservation-only wraps\n",
           requests, ops, waits, wraps, reservation_wraps);
    return 0;
}
