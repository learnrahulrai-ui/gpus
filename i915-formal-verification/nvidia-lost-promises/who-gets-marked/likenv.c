// SPDX-License-Identifier: GPL-2.0
/* Test aid, no part of a repair. Acts like NVIDIA's open driver 620.85.02 around the dmem controller: the first open of the device
 * registers the region and charges the memory which the driver itself needs, the last close takes both away.
 * The body of first_open() and last_close() is os_dmem_cgroup_register_region() and os_dmem_cgroup_unregister_region(). */
#include <linux/module.h>
#include <linux/proc_fs.h>
#include <linux/sizes.h>
#include <linux/cgroup_dmem.h>
#include <linux/slab.h>
#include <linux/uaccess.h>
static DEFINE_MUTEX(lock);
static int users;
static struct dmem_cgroup_region *region;
static struct dmem_cgroup_pool_state *precharge_pool;
#define SIZE ((u64)4096 << 20)
#define PRECHARGE ((u64)150 << 20)
static int first_open(void)
{
	const struct dmem_cgroup_init init = { .size = SIZE };

	region = dmem_cgroup_register_region(&init, "nvidia/00000000:01:00.0/vidmem");
	if (IS_ERR(region))
		return PTR_ERR(region);
	if (dmem_cgroup_try_charge(region, PRECHARGE, &precharge_pool, NULL)) {
		dmem_cgroup_unregister_region(region);
		region = NULL;
		return -ENOMEM;
	}
	return 0;
}
static void last_close(void)
{
	dmem_cgroup_uncharge(precharge_pool, PRECHARGE);
	dmem_cgroup_unregister_region(region);
}
/* Like memacctTryChargeOs() in NVIDIA's memacct.c: charge, then ask osCgroupCanEvict(NULL, pool). If it says yes, the driver
 * sends NV2080_NOTIFIERS_MEMACCT_SOFT_LIMIT_EXCEEDED. Write megabytes to charge, read the answer. Close gives them back. */
struct charge { struct dmem_cgroup_pool_state *pool; u64 size; bool over; };
static ssize_t wr(struct file *f, const char __user *u, size_t n, loff_t *o)
{
	struct charge *c = f->private_data;
	unsigned int mb;
	int ret = kstrtouint_from_user(u, n, 10, &mb);

	if (ret)
		return ret;
	if (c->pool)
		return -EBUSY;
	c->size = (u64)mb << 20;
	ret = dmem_cgroup_try_charge(region, c->size, &c->pool, NULL);
	if (ret) {
		c->pool = NULL;
		return ret;
	}
	c->over = dmem_cgroup_state_evict_valuable(NULL, c->pool, true, NULL);
	return n;
}
static ssize_t rd(struct file *f, char __user *u, size_t n, loff_t *o)
{
	struct charge *c = f->private_data;
	const char *s = !c->pool ? "nothing\n" : c->over ? "SOFT_LIMIT_EXCEEDED\n" : "inside\n";

	return simple_read_from_buffer(u, n, o, s, strlen(s));
}
static int op(struct inode *i, struct file *f)
{
	int ret = 0;

	mutex_lock(&lock);
	if (!users)
		ret = first_open();
	if (!ret) {
		users++;
		f->private_data = kzalloc(sizeof(struct charge), GFP_KERNEL | __GFP_NOFAIL);
	}
	mutex_unlock(&lock);
	return ret;
}
static int rel(struct inode *i, struct file *f)
{
	struct charge *c = f->private_data;

	mutex_lock(&lock);
	if (c->pool)
		dmem_cgroup_uncharge(c->pool, c->size);
	kfree(c);
	if (!--users)
		last_close();
	mutex_unlock(&lock);
	return 0;
}
static const struct proc_ops ops = { .proc_open = op, .proc_release = rel, .proc_write = wr, .proc_read = rd };
static int __init in(void) { return proc_create("likenv", 0666, NULL, &ops) ? 0 : -ENOMEM; }
static void __exit out(void) { remove_proc_entry("likenv", NULL); }
module_init(in); module_exit(out); MODULE_LICENSE("GPL"); MODULE_DESCRIPTION("test aid");
