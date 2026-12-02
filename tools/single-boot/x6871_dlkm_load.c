// SPDX-License-Identifier: GPL-2.0-only
/*
 * Marker module placed at the end of /lib/modules/modules.load on X6871
 * single-boot images. Once first-stage init finishes loading all
 * vendor_boot modules and loads this module, kernel/module/x6871_single_boot.c
 * runs the 2-phase DLKM loader before switch_root.
 */

#include <linux/init.h>
#include <linux/module.h>

static int __init x6871_dlkm_load_init(void)
{
	return 0;
}

module_init(x6871_dlkm_load_init);
MODULE_DESCRIPTION("X6871 single-boot DLKM loader trigger");
MODULE_LICENSE("GPL");
