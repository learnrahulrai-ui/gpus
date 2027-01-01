// SPDX-License-Identifier: MIT
/*
 * Runs xe_pagefault.c, unmodified, on real kernel workqueues with no GPU.
 *
 * VARIANT_FILE is either driver's own file or patched one; harness is built
 * against each. Only work a fault needs (xe_svm_handle_pagefault) and answer
 * to firmware (ack_fault) are stand-ins: service sleeps for as long as test
 * asks, answer writes down who was answered, when, and with what.
 */
#include <kunit/test.h>
#include <linux/completion.h>
#include <linux/delay.h>
#include <linux/kthread.h>
#include <linux/prandom.h>
#include <linux/sched/task.h>

#include VARIANT_PATH

#define SLOW_MS		400
#define FAST_US		200
#define BLOCK		SZ_2M			/* chaining block */
#define ADDR(n)		(0x100000000ull + (u64)(n) * 2 * BLOCK)
#define SLOW_BIT	BIT_ULL(40)		/* service takes SLOW_MS */
#define BAD_BIT		BIT_ULL(41)		/* no memory behind address */
#define MAX_PF		4096

struct answer { ktime_t sent, done; int err; int served_by; struct completion c; };
static struct answer ans[MAX_PF];
static struct xe_device *xe;
static struct xe_vm vm;
static struct xe_vma vma;
static struct completion slow_started, slow_may_finish;
static bool slow_gated;
static atomic_t in_service, most_in_service, answered[MAX_PF];
static unsigned int fast_us = FAST_US;

static void ack_begin(void *p) { }
static void ack_end(void *p) { }
static void ack(struct xe_pagefault *pf, int err)
{
	struct answer *a = &ans[pf->producer.msg[0]];
	atomic_inc(&answered[pf->producer.msg[0]]);
	a->done = ktime_get();
	a->err = err;
	complete_all(&a->c);
}
static void pr(struct xe_pagefault *pf, const char *s) { }
static const struct xe_pagefault_ops ops = { .ack_fault_begin = ack_begin, .ack_fault = ack, .ack_fault_end = ack_end, .print = pr };

struct xe_vma *xe_vm_find_vma_by_addr(struct xe_vm *v, u64 addr)
{
	return (addr & BAD_BIT) || (addr & (BLOCK - 1)) >= SZ_1M ? NULL : &vma;
}
int xe_svm_handle_pagefault(struct xe_vm *v, struct xe_vma *a, struct xe_pagefault *pf, struct xe_gt *gt, u64 addr, bool atomic)
{
	int now = atomic_inc_return(&in_service), top = atomic_read(&most_in_service);

	while (now > top && !atomic_try_cmpxchg(&most_in_service, &top, now))
		;
	if (addr & SLOW_BIT) {
		complete(&slow_started);
		if (slow_gated)
			wait_for_completion(&slow_may_finish);
		else
			msleep(SLOW_MS);
	} else {
		usleep_range(fast_us, fast_us + 20);
	}
	atomic_dec(&in_service);
	xe_pagefault_set_start_addr(pf, addr & ~(u64)(SZ_64K - 1));
	xe_pagefault_set_end_addr(pf, (addr & ~(u64)(SZ_64K - 1)) + SZ_64K);
	return 0;
}

static void fault(int n, u64 addr, u8 access)
{
	struct xe_pagefault pf = { .gt = &xe->gt };

	pf.consumer.page_addr = addr;
	pf.consumer.id = 7;
	pf.consumer.access_type = access;
	pf.producer.private = &xe->gt;
	pf.producer.ops = &ops;
	pf.producer.msg[0] = n;
	ans[n].sent = ktime_get();
	WARN_ON(xe_pagefault_handler(xe, &pf));
}
static s64 waited_us(int n) { return ktime_us_delta(ans[n].done, ans[n].sent); }
/* Text a person reads in debugfs file pagefault_info, made by driver's own code */
static void read_pagefault_info(struct kunit *test, const char *when)
{
	static char text[2048];
	struct drm_print_iterator it = { .data = text, .remain = sizeof(text) - 1 };
	struct drm_printer p = drm_coredump_printer(&it);
	char *s = text, *line;

	memset(text, 0, sizeof(text));
	xe_pagefault_print_info(xe, &p);
	while ((line = strsep(&s, "\n")))
		if (strstr(line, "queued count") || strstr(line, "active count") || strstr(line, "work["))
			kunit_info(test, "pagefault_info %s: %s", when, line);
}
static bool asleep(int w) { return !work_busy(&xe->usm.pf_workers[w].work); }

static int setup(struct kunit *test, int workers)
{
	int i;

	xe = kunit_kzalloc(test, sizeof(*xe), GFP_KERNEL);
	KUNIT_ASSERT_NOT_NULL(test, xe);
	xe->info.has_usm = true;
	xe->info.num_pf_work = workers;
	xe->gt.xe = xe;
	init_rwsem(&xe->usm.lock);
	xa_init(&xe->usm.asid_to_vm);
	vm.xe = xe;
	init_rwsem(&vm.lock);
	vma.vm = &vm;
	mutex_init(&vma.fault_lock);
	xa_store(&xe->usm.asid_to_vm, 7, &vm, GFP_KERNEL);
	init_completion(&slow_started);
	init_completion(&slow_may_finish);
	slow_gated = false;
	for (i = 0; i < MAX_PF; i++)
		init_completion(&ans[i].c), atomic_set(&answered[i], 0);
	atomic_set(&in_service, 0);
	atomic_set(&most_in_service, 0);
	atomic_set(&parallel_pagefault_count, 0);
	fast_us = FAST_US;

	/* What xe_pagefault_init() does, minus device-managed cleanup */
	xe->usm.pagefault_wq = alloc_workqueue("xe_page_fault_work_queue", WQ_UNBOUND | WQ_HIGHPRI, workers);
	spin_lock_init(&xe->usm.pf_queue.lock);
	xe->usm.pf_queue.size = roundup_pow_of_two(4096 * xe_pagefault_entry_size());
	xe->usm.pf_queue.data = kvzalloc(xe->usm.pf_queue.size, GFP_KERNEL);
	KUNIT_ASSERT_NOT_NULL(test, xe->usm.pf_queue.data);
	for (i = 0; i < workers; ++i) {
		struct xe_pagefault_work *w = xe->usm.pf_workers + i;

		w->xe = xe;
		w->id = i;
		xe_pagefault_cache_start_invalidate(w->cache.start);
		INIT_WORK(&w->work, xe_pagefault_queue_work);
	}
	return 0;
}
static void teardown(void)
{
	destroy_workqueue(xe->usm.pagefault_wq);
	kvfree(xe->usm.pf_queue.data);
	xa_destroy(&xe->usm.asid_to_vm);
}

/* Faults: A slow, B fast, C fast; A, B, C on unrelated addresses. */
static void default_pair_of_workers(struct kunit *test)
{
	setup(test, 2);
	fault(0, ADDR(0) | SLOW_BIT, 0);
	wait_for_completion(&slow_started);
	fault(1, ADDR(1), 0);
	wait_for_completion(&ans[1].c);
	msleep(20);
	kunit_info(test, "before C: worker0 %s, worker1 %s", asleep(0) ? "asleep" : "busy", asleep(1) ? "asleep" : "busy");
	fault(2, ADDR(2), 0);
	msleep(50);
	kunit_info(test, "50 ms after C: C %s, worker0 %s, worker1 %s", completion_done(&ans[2].c) ? "answered" : "WAITING", asleep(0) ? "asleep" : "busy", asleep(1) ? "asleep" : "busy");
	wait_for_completion(&ans[2].c);
	wait_for_completion(&ans[0].c);
	kunit_info(test, "A slow %lld us | B %lld us | C %lld us", waited_us(0), waited_us(1), waited_us(2));
	KUNIT_EXPECT_LT(test, waited_us(2), (s64)SLOW_MS * 1000 / 4);
	teardown();
}

/*
 * One GPU thread: raises its next fault only after last one is answered. An
 * unrelated slow fault is being served all that time. How far does it get?
 */
static void closed_loop_thread(struct kunit *test)
{
	int workers;

	for (workers = 2; workers <= 8; workers++) {
		int n, quick = 0;
		s64 worst = 0;

		setup(test, workers);
		fault(0, ADDR(0) | SLOW_BIT, 0);
		wait_for_completion(&slow_started);
		for (n = 1; !completion_done(&ans[0].c); n++) {
			fault(n, ADDR(n), 0);
			wait_for_completion(&ans[n].c);
			worst = max(worst, waited_us(n));
			if (!completion_done(&ans[0].c))
				quick++;
			usleep_range(300, 320);	/* computes, then faults again */
		}
		kunit_info(test, "%d workers: %3d faults answered while slow one ran, longest wait %6lld us", workers, quick, worst);
		KUNIT_EXPECT_LT(test, worst, (s64)SLOW_MS * 1000 / 4);
		teardown();
	}
}

/* A gated forever: is C ever answered while A cannot finish? */
static void unrelated_fault_needs_no_help(struct kunit *test)
{
	int i, slept = 0;
	bool left;

	setup(test, 2);
	slow_gated = true;
	fault(0, ADDR(0) | SLOW_BIT, 0);
	wait_for_completion(&slow_started);
	fault(1, ADDR(1), 0);
	wait_for_completion(&ans[1].c);
	msleep(20);
	fault(2, ADDR(2), 0);
	for (i = 0; i < 300; i++) {
		msleep(10);
		slept += asleep(1);
	}
	left = completion_done(&ans[2].c);
	kunit_info(test, "A held open 3 s: C %s, worker1 found asleep in %d of 300 looks", left ? "answered" : "NEVER answered", slept);
	read_pagefault_info(test, "after 3 s");
	KUNIT_EXPECT_TRUE(test, left);
	complete(&slow_may_finish);
	wait_for_completion(&ans[0].c);
	if (!left)
		wait_for_completion(&ans[2].c);
	teardown();
}

/*
 * One 2M block, every fault on its own 64K range. First one leads, rest chain
 * onto it, do not match what it mapped, and go back to queue.
 */
static void mixed_block_shares_work(struct kunit *test)
{
	int workers;

	for (workers = 2; workers <= 8; workers *= 2) {
		ktime_t t0;
		int n;

		setup(test, workers);
		fast_us = 20000;
		t0 = ktime_get();
		for (n = 0; n < 16; n++)
			fault(n, ADDR(0) + n * SZ_64K, 0);
		for (n = 0; n < 16; n++)
			wait_for_completion(&ans[n].c);
		kunit_info(test, "%d workers, 16 faults of 20 ms each: %lld ms, at most %d served at once, parallel_pagefault_count %d", workers, ktime_ms_delta(ktime_get(), t0), atomic_read(&most_in_service), atomic_read(&parallel_pagefault_count));
		KUNIT_EXPECT_EQ(test, atomic_read(&most_in_service), workers);
		teardown();
	}
}

/* Many threads, random addresses: every fault answered, exactly one time. */
static atomic_t next_n;
static int storm_thread(void *arg)
{
	struct rnd_state r;
	int n;

	prandom_seed_state(&r, (unsigned long)arg);
	while ((n = atomic_inc_return(&next_n)) < MAX_PF) {
		fault(n, ADDR(prandom_u32_state(&r) % 6) + (prandom_u32_state(&r) % 16) * SZ_64K, 0);
		if (prandom_u32_state(&r) % 3)
			wait_for_completion(&ans[n].c);
	}
	return 0;
}
static void storm_every_fault_answered(struct kunit *test)
{
	int workers, i, n, bad;

	for (workers = 1; workers <= 8; workers++) {
		struct task_struct *t[6];
		unsigned long late = 0;

		setup(test, workers);
		fast_us = 50;
		atomic_set(&next_n, -1);
		for (i = 0; i < 6; i++) {
			t[i] = kthread_create(storm_thread, (void *)(long)(workers * 10 + i + 1), "storm%d", i);
			get_task_struct(t[i]);
			wake_up_process(t[i]);
		}
		for (n = 0; n < MAX_PF && !late; n++)
			late = !wait_for_completion_timeout(&ans[n].c, 5 * HZ);
		for (i = 0; i < 6; i++) {
			kthread_stop(t[i]);
			put_task_struct(t[i]);
		}
		for (n = 0, bad = 0; n < MAX_PF; n++)
			bad += atomic_read(&answered[n]) != 1 || ans[n].err;
		kunit_info(test, "%d workers: %d faults, %d not answered exactly one time", workers, MAX_PF, bad);
		KUNIT_EXPECT_EQ(test, bad, 0);
		KUNIT_EXPECT_EQ(test, late, 0ul);
		teardown();
	}
}

static struct kunit_case cases[] = {
	KUNIT_CASE(default_pair_of_workers),
	KUNIT_CASE(closed_loop_thread),
	KUNIT_CASE(unrelated_fault_needs_no_help),
	KUNIT_CASE(mixed_block_shares_work),
	KUNIT_CASE_SLOW(storm_every_fault_answered),
	{}
};
static struct kunit_suite suite = { .name = SUITE_NAME, .test_cases = cases };
kunit_test_suite(suite);
MODULE_LICENSE("Dual MIT/GPL");
