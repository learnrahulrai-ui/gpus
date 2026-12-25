/* SPDX-License-Identifier: MIT */
/*
 * Stand-ins for everything xe_pagefault.c calls outside itself. Queue, chain,
 * worker and wake-up logic all come from driver's own xe_pagefault.c.
 */
#ifndef _XE_PF_STUB_H_
#define _XE_PF_STUB_H_
#include <linux/bitmap.h>
#include <linux/cleanup.h>
#include <linux/dma-fence.h>
#include <linux/kref.h>
#include <linux/ktime.h>
#include <linux/mutex.h>
#include <linux/rwsem.h>
#include <linux/sizes.h>
#include <linux/spinlock.h>
#include <linux/string.h>
#include <linux/workqueue.h>
#include <linux/xarray.h>
#include <drm/drm_device.h>
#include <drm/drm_exec.h>
#include <drm/drm_managed.h>
#include <drm/drm_print.h>
#include "../xe_pagefault_types.h"

#define XE_MAX_DSS_FUSE_BITS	64
#define XE_MAX_EU_FUSE_BITS	16
#define XE_NUM_HW_ENGINES	35
#define XE_PAGEFAULT_WORK_MAX	8
typedef unsigned long xe_dss_mask_t[BITS_TO_LONGS(XE_MAX_DSS_FUSE_BITS)];
typedef unsigned long xe_eu_mask_t[BITS_TO_LONGS(XE_MAX_EU_FUSE_BITS)];

struct xe_migrate { int unused; };
struct xe_vram_region { struct ttm_place *placement; };
struct xe_tile { u8 id; struct { struct xe_vram_region *vram; } mem; struct xe_migrate *migrate; };
struct xe_device;
struct xe_gt {
	struct xe_device *xe;
	struct xe_tile tile;
	struct { xe_dss_mask_t g_dss_mask, c_dss_mask; xe_eu_mask_t eu_mask_per_dss; } fuse_topo;
};
struct xe_validation_device { int unused; };
struct xe_device {
	struct drm_device drm;
	struct { bool has_usm; int num_pf_work; } info;
	struct { spinlock_t lru_lock; } ttm;
	struct xe_validation_device val;
	struct {
		struct rw_semaphore lock;
		struct xarray asid_to_vm;
		struct xe_pagefault_queue pf_queue;
		struct workqueue_struct *pagefault_wq, *prefetch_wq;
		u32 current_pf_work;
		struct xe_pagefault_work pf_workers[XE_PAGEFAULT_WORK_MAX];
	} usm;
	struct xe_gt gt;
};
#define gt_to_xe(gt)		((gt)->xe)
#define gt_to_tile(gt)		(&(gt)->tile)
#define xe_root_mmio_gt(xe)	(&(xe)->gt)
#define for_each_gt(gt, xe, id)	for ((id) = 0, (gt) = &(xe)->gt; (id) < 1; (id)++)
#define xe_assert(xe, c)	WARN_ON_ONCE(!(c))
/* Only counter kept: driver's own parallel_pagefault_count */
static atomic_t parallel_pagefault_count;
#define xe_gt_stats_incr(gt, id, n)	do { (void)(gt); if (!strcmp(#id, "XE_GT_STATS_ID_PARALLEL_PAGEFAULT_COUNT")) atomic_add(n, &parallel_pagefault_count); } while (0)
#define xe_gt_stats_ktime_get()		ktime_get()
#define xe_gt_stats_ktime_us_delta(s)	ktime_us_delta(ktime_get(), s)
#define xe_log_err(xe, c, e, fmt, ...)		pr_err(fmt, ##__VA_ARGS__)
#define xe_log_err_info(gt, c, e, fmt, ...)	do { } while (0)
#define xe_gt_dbg(gt, fmt, ...)			do { (void)(gt); } while (0)
DEFINE_GUARD(xe_pm_runtime, struct xe_device *, , )
static inline void xe_migrate_ulls_enter(struct xe_migrate *m) { }

struct xe_bo { int unused; };
struct xe_vm { struct xe_device *xe; struct rw_semaphore lock; };
struct xe_vma { struct xe_vm *vm; struct mutex fault_lock; u8 tile_present, tile_invalidated; };
struct xe_userptr_vma { struct xe_vma vma; };
struct xe_val_flags { int unused; };
struct xe_validation_ctx { int unused; };
#define trace_xe_vma_pagefault(v)	do { } while (0)
#define trace_xe_vma_pf_bind(v)		do { } while (0)
#define trace_xe_pagefault_fail(...)	do { } while (0)
#define xe_validation_ctx_init(c, v, e, f)	do { (void)(c); drm_exec_init(e, 0, 0); } while (0)
#define xe_validation_ctx_fini(c)		do { } while (0)
#define xe_validation_retry_on_oom(c, e)	do { } while (0)
static inline struct xe_vm *xe_vm_get(struct xe_vm *vm) { return vm; }
static inline void xe_vm_put(struct xe_vm *vm) { }
static inline bool xe_vm_in_fault_mode(struct xe_vm *vm) { return true; }
static inline bool xe_vm_is_closed(struct xe_vm *vm) { return false; }
static inline bool xe_vm_has_scratch(struct xe_vm *vm) { return false; }
static inline void xe_vm_add_fault_entry_pf(struct xe_vm *vm, struct xe_pagefault *pf) { }
static inline void xe_vm_set_validation_exec(struct xe_vm *vm, struct drm_exec *e) { }
static inline int xe_vm_lock_vma(struct drm_exec *e, struct xe_vma *v) { return 0; }
static inline bool xe_vm_has_valid_gpu_mapping(struct xe_tile *t, u8 p, u8 i) { return false; }
static inline struct xe_bo *xe_vma_bo(struct xe_vma *v) { return NULL; }
static inline struct xe_vm *xe_vma_vm(struct xe_vma *v) { return v->vm; }
static inline u64 xe_vma_start(struct xe_vma *v) { return 0; }
static inline u64 xe_vma_end(struct xe_vma *v) { return 0; }
static inline u64 xe_vma_size(struct xe_vma *v) { return 0; }
static inline bool xe_vma_is_userptr(struct xe_vma *v) { return false; }
static inline bool xe_vma_read_only(struct xe_vma *v) { return false; }
static inline bool xe_vma_is_cpu_addr_mirror(struct xe_vma *v) { return true; }
static inline struct xe_userptr_vma *to_userptr_vma(struct xe_vma *v) { return container_of(v, struct xe_userptr_vma, vma); }
static inline int xe_vma_userptr_check_repin(struct xe_userptr_vma *u) { return 0; }
static inline int xe_vma_userptr_pin_pages(struct xe_userptr_vma *u) { return 0; }
static inline int xe_vma_need_vram_for_atomic(struct xe_device *xe, struct xe_vma *v, bool a) { return 0; }
static inline struct dma_fence *xe_vma_rebind(struct xe_vm *vm, struct xe_vma *v, u8 m) { return NULL; }
static inline bool xe_bo_madv_is_dontneed(struct xe_bo *bo) { return false; }
static inline bool xe_bo_is_purged(struct xe_bo *bo) { return false; }
static inline int xe_bo_migrate(struct xe_bo *bo, struct ttm_place *p, void *c, struct drm_exec *e) { return 0; }
static inline int xe_bo_validate(struct xe_bo *bo, struct xe_vm *vm, bool r, struct drm_exec *e) { return 0; }
static inline void xe_bo_bump_lru_locked(struct xe_bo *bo) { }
struct xe_vma *xe_vm_find_vma_by_addr(struct xe_vm *vm, u64 addr);
int xe_svm_handle_pagefault(struct xe_vm *vm, struct xe_vma *vma, struct xe_pagefault *pf,
			    struct xe_gt *gt, u64 addr, bool atomic);
#endif
