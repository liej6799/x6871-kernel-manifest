# Referensi Firmware OPPO PMX110 (MediaTek 6.18)

> **Arsip historis (read-only).** Dokumen ini adalah snapshot referensi
> historis (2026-11-23) untuk porting Fase 2 yang kini sudah selesai. Untuk
> status build dan uji perangkat terkini, lihat
> [`STATUS.md`](../../6.18/STATUS.md) dan [`TRACKER.md`](../../6.18/TRACKER.md).

Dump: `rama-firmware-dumps/oppo/PMX110`, branch
`sys_mssi_64_cn_armv82-user-17-CP2A.260605.016-1789749211753-release-keys`
(Android 17, MediaTek 6.18).

Diambil 2026-11-23 dari `all_files.txt` dan beberapa `.ko` untuk referensi
porting X6871 ke 6.18. Ini **bukan** sumber kode dan tidak dipakai langsung
dalam build.

## Kernel dan modul

| Item | Nilai |
|---|---|
| Vermagic | `6.18.21-android17-5-o-gd44504d4582f-4k SMP preempt mod_unload modversions aarch64` |
| KMI | 5 |
| Page size | 4 KB |
| `vendor_boot` | 289 `.ko`, 249 di `modules.load` |
| `vendor_dlkm` | 348 `.ko`, 307 di `modules.load` |
| `system_dlkm` | 105 `.ko`, 83 di `modules.load` |
| `odm_dlkm` | tanpa `.ko` |

Config kernel (`bootRE/ikconfig`) menunjukkan
`CONFIG_MODULE_SIG_PROTECT=y`,
`CONFIG_MODULE_SIG_PROTECT_LIST="protected_module_names_list"`,
`CONFIG_MODULE_SIG_ALL=y`, `CONFIG_LOCALVERSION="-4k"`, dan
`CONFIG_ARCH_MEDIATEK` tidak di-set pada GKI base.

## Clock platform: in-tree vs OOT

`vendor_boot/ramdisk/lib/modules/clk-common.ko` mengekspor:

```text
mtk_alloc_clk_data
mtk_free_clk_data
mtk_clk_register_fixed_clks
mtk_clk_register_factors
mtk_clk_register_gates
mtk_clk_register_composites
mtk_clk_register_dividers
mtk_clk_register_gate
mtk_clk_register_gate_hwv
mtk_clk_register_plls
mtk_clk_register_muxes
mtk_clk_simple_probe
...
```

`clk-mt6995.ko` bergantung pada `clk-common` dan mengimpor
`mtk_alloc_clk_data`, `mtk_clk_register_plls`, `mtk_clk_register_muxes`, dll.

**Implikasi X6871:** `CONFIG_COMMON_CLK_MEDIATEK` in-tree memang tidak
dipakai. OOT `clk-common.ko` (dari `kernel_device_modules-6.18`) adalah
penyedia simbolnya, sama seperti yang sudah diterapkan di `X6871.config`.

## Bukti API 6.13–6.18 dari modul OPPO

| Modul | Simbol 6.18 yang terlihat |
|---|---|
| `aee_hangdet.ko` | `hrtimer_setup`, `timer_delete`, `timer_init_key`, `alloc_workqueue_noprof` |
| `snd-soc-mt6995-afe.ko` | `snd_soc_dapm_clock_event`, `snd_soc_dapm_kcontrol_to_widget`, `snd_soc_dapm_*` |
| `mediatek-drm.ko`, Mali, WLAN, charger | `wakeup_source_register`, `wakeup_source_unregister` |
| `mtk_battery_manager.ko`, `oplus_chg_v2.ko` | `devm_power_supply_get_by_reference` |
| `wlan_drv_gen4m_6995_*.ko` | `alloc_netdev_dummy`, `netif_napi_add_weight_locked`, `__netif_napi_del_locked`, `__gro_flush`, `gro_receive_skb` |
| `rpmb-mtk.ko` | `crypto_shash_init` + `crypto_shash_finup` (bukan update/final) |
| `ufs-mediatek-dbg.ko` | `for_each_kernel_tracepoint`, `tracepoint_probe_register`, `tracepoint_probe_unregister` |
| `mali_kbase_mt6995_a17.ko` | `__folio_lock`; tidak ada `__SetPageMovable`/`__ClearPageMovable` |
| `mediatek-drm.ko` | `iommu_get_domain_for_dev`, `iommu_map`, `drm_panel_*`, `drm_bridge_attach` |

## Verifikasi simbol modul OPPO (6.18.21)

Sampel `.ko` dari dump PMX110 diperiksa dengan `readelf -sW`/`objdump`
untuk memastikan arah port X6871. Temuan yang mengonfirmasi perbaikan:

| Modul OPPO | Simbol/Perilaku | Implikasi untuk X6871 |
|---|---|---|
| `mediatek-drm.ko` | UND `cpufreq_cpu_get`, `cpufreq_cpu_put`; tidak ada `iommu_dev_disable_feature` | `cpufreq_get_policy` diganti `cpufreq_get`/`cpufreq_cpu_get`; fitur IOMMU BYPASS_S1 dibuang |
| `mtk-mmc.ko` | UND `mmc_host_can_gpio_cd`, `mmc_gpio_get_cd`, `mmc_gpio_get_ro` | nama API CD GPIO 6.18 sudah benar |
| `mtk_heap_debug.ko` | import `DMA_BUF_HEAP`; `get_dmabuf_from_file` menaikkan `file->f_ref` (+0xb8) lalu membaca `private_data` | gunakan `file_ref_get(&file->f_ref)` |
| `mtk_heap_refill.ko`, `mtk_sec_heap.ko`, `system_heap.ko` | import `DMA_BUF_HEAP` | namespace wajib di semua heap |
| `scheduler.ko` | UND `pick_task`, `cpufreq_cpu_get/raw/put`; tidak ada `entity_eligible`/`avg_vruntime` | `pick_task(rq, rf)`; eligibility memakai `sum_w_vruntime`/`sum_weight`/`zero_vruntime` |
| `ged.ko` | tidak ada `fb_register_client`/notifier fbdev | notifier fbdev dihapus, bukan diganti konstanta |
| `apu_top.ko` | UND `devfreq_add_governor`, `devfreq_remove_governor`, `devfreq_monitor_*` | butuh header privat `drivers/devfreq/governor.h` |
| `xhci-mtk-hcd-v2.ko` (vendor_boot) | implementasi DBC lokal, tidak ada UND `xhci_create_dbc_dev` | DBC X6871 dinonaktifkan untuk sementara; OPPO mengompilasi DBC ke dalam modul |
| `snd-soc-mt6995-afe.ko` | UND `snd_card_add_dev_attr` | jalur sysfs AFE tetap valid |
| `mali_kbase_mt6995_a17.ko` | masih memuat `movable_ops`; tidak ada UND `set_movable_ops` | migrasi halaman Mali tidak memakai API baru; cukup flag `SetPageMovableOps` |

`mtk_heap_debug` juga menunjukkan implementasi OPPO tetap mengecek
`dma_buf_file_fops` dan `copy_from_kernel_nofault`, sama seperti sumber
MTK; yang berubah hanya mekanisme pin referensi file.

## Tambahan untuk codemod X6871

Selain 8 kelas di `scripts/port-6.18-mechanical.py`, referensi ini
menunjukkan transformasi yang perlu ditambahkan/diperiksa:

1. `init_dummy_netdev(...)` → `alloc_netdev_dummy(...)`.
2. `netif_napi_add_weight(...)` → `netif_napi_add_weight_locked(...)`.
3. `__netif_napi_del(...)` → `__netif_napi_del_locked(...)`.
4. `napi_gro_flush`/`napi_gro_receive` → `__gro_flush`/`gro_receive_skb`
   (cek per call site; bukan rename buta).
5. `crypto_shash_update` + `crypto_shash_final` → `crypto_shash_finup`
   atau `crypto_shash_digest`.
6. `tracepoint_srcu`/iterasi tracepoint lama →
   `for_each_kernel_tracepoint` + `tracepoint_probe_register/unregister`.
7. `iommu_present(dev)` → `iommu_get_domain_for_dev(dev)` (sesuaikan
   semantik, bukan rename buta).
8. `__SetPageMovable`/`__ClearPageMovable` → folio API atau
   nonaktifkan `CONFIG_MALI_PAGE_MIGRATION` lebih dulu.

## Sumber data

Semua angka dan sampel `.ko` diambil dari dump firmware publik PMX110
(`rama-firmware-dumps/oppo/PMX110`). Ekstraksi lokal (`all_files.txt`,
`bootRE/ikconfig`, daftar `modules.load`, dan sampel `.ko`) hanya dipakai
saat audit dan tidak disertakan di repo ini.
