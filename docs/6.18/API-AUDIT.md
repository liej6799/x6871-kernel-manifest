# Audit API 6.18 pada Modul OOT X6871

Diperbarui: 2026-11-29

> Catatan: audit statis awal dilakukan sebelum bringup di perangkat, lalu diperbarui dengan temuan runtime 6.18. Untuk status boot dan hasil uji terkini, lihat [`STATUS.md`](STATUS.md) dan [`TRACKER.md`](TRACKER.md).

Dokumen ini mencatat pemeriksaan perubahan API Linux 6.13–6.18 yang
**tidak tertangkap compiler** (perubahan semantik, bukan rename atau
perubahan signature). Audit dilakukan tanpa hardware, memakai hasil build
6.12 dan 6.18.

## Metode

1. **Diff impor simbol per modul**: 418 modul OOT yang sama dibangun untuk
   6.12 dan 6.18, lalu daftar simbol kernel yang diimpor dibandingkan.
   Perubahan yang hanya berupa rename/wrapper dipisahkan dari perubahan
   perilaku.
2. **Diff inline/macro**: definisi `static inline` di
   `include/`, `arch/arm64/include/`, `kernel/`, `mm/`, `drivers/base/`,
   dan `lib/` pada tag `android16-6.12.97_r00` dibandingkan dengan working
   tree 6.18; kandidat yang menambah `WARN`/`return NULL`/error diperiksa
   terhadap pemakaian di source OOT.
3. **Scan KCFI tracepoint**: `tools/scan-cfi-tracepoints.py` (hash tipe
   fungsi vs hash call-site `__traceiter_*`).
4. **Audit struktur privat kernel**: modul yang menyalin layout struct
   kernel (mis. `module_sect_attrs`) diperiksa manual.

## Perubahan yang sudah ditangani

| API | Perubahan 6.18 | Modul | Status |
|---|---|---|---|
| `ioremap_prot` | hanya menerima `pgprot_t` user; `WARN_ON_ONCE` + NULL untuk proteksi kernel | `atf_logger` | diperbaiki: `ioremap_wc` + cek NULL |
| `ioremap_prot(PAGE_KERNEL)` | idem | `tkv` | diperbaiki: `ioremap_cache` |
| layout `module_sect_attrs`/`module_notes_attrs` | `attribute_group.bin_attrs` terminator NULL | `mrdump` | diperbaiki |
| prototipe probe `ufshcd_*` | `enum ufs_trace_str_t` | `ufs-mediatek-dbg` | diperbaiki |
| probe `pm_qos_*` | `s32` / `enum pm_qos_req_action` | `met` | diperbaiki |
| V4L2 ioctl `priv` | 6.18 mengirim `NULL` ke semua handler; driver harus ambil fh dari `file->private_data` | `mtk-vcodec-dec/enc`, `mtk-jpeg`, `mtk-aie` | diperbaiki: `fh_to_ctx(file->private_data)` (`41f442c`, `29ba44c`, `96f4120`); qbuf jpeg tidak lagi menolak `priv == NULL` |
| `v4l2_open` (`V4L2_FL_USES_V4L2_FH`) | 6.18 mewajibkan `v4l2_fh` pada setiap video node V4L2 (`WARN` + `-ENODEV` bila tidak ada) | `camera_dpe_isp70` | diperbaiki: tambah `struct v4l2_fh` di `DPE_USER_INFO_STRUCT` + `v4l2_fh_init/add/del/exit` (`b83dca0`) |
| `kthread_create_worker` | 6.18 tidak lagi memanggil `wake_up_process()`, memicu `hung_task` pada worker idle (`hf_manager`, `mml_work1`) | `hf_manager`, `mtk-mml`, `mtk_drm`, `ufcs_class`, Mali Avalon `a16w` | diperbaiki: `kthread_run_worker()` (`7d92fc24ce41`, `611ad1f`) |
| `io-pgtable-arm.h` & `ARM_SMMU_V3` | 6.18 memindahkan `arm_lpae_io_pgtable` ke `io-pgtable-arm.c`; MT6895 memakai M4U, bukan SMMUv3 (sesuai biner referensi 6.18 non-SMMU) | `iommu_debug`, `mtk-vcodec-dec/enc` | diperbaiki: nonaktifkan `CONFIG_DEVICE_MODULES_ARM_SMMU_V3` di `X6871.config`, hapus `io-pgtable-arm-compat.h`, dan pakai `dma_buf_vunmap_unlocked()` (`10b7f43af200`) |
| `drivers/devfreq/governor.h` | Kleaf 6.18 memindahkan header privat `common` ke `user_ddk_unsafe_headers` | `apu_top`, `mali_kbase` | diperbaiki: ekspos `//common:drivers/devfreq/governor.h` via `ack_headers.bzl` + `-I$(srctree)/drivers/devfreq` dan hapus kedua salinan lokal (`2d57eec0284b`, `a4558d5`) |
| `ack_headers.bzl` | 4.050 entri awal memuat ribuan header non-MTK/desktop DRM | `kernel/kleaf/ack_headers.bzl` | dipangkas ke `110` header privat terpakai (`74f1812dda2d`), diverifikasi `tools/check-private-structs.py` (`3002c73`) |
| `FB_EVENT_BLANK` compat shim | `CONFIG_FB` nonaktif di 6.18; driver aktif memakai `mtk_disp_notify`/`adaptive-ts` | touchscreen & konektivitas | dihapus dari 18 file device (`27d69789e37d`) & 6 file vendor (`e99fff9`) |

## Perubahan yang diperiksa dan dinilai aman

| Perubahan | Catatan |
|---|---|
| `napi_gro_receive` → `gro_receive_skb` | `napi_gro_receive()` masih inline wrapper di `netdevice.h` |
| `netif_napi_add_weight` → `_locked` | inline wrapper mengambil `netdev_lock()` |
| `__netif_napi_del` → `_locked` | dipanggil dari wrapper dengan lock |
| `napi_gro_flush` → `__gro_flush` | inline wrapper |
| `init_dummy_netdev` → `alloc_netdev_dummy` | alokasi + init, dipakai WLAN |
| `cfg80211_stop_iface` → `cfg80211_stop_link` | inline wrapper memakai `link_id = -1` |
| `snd_soc_set_runtime_hwparams` | sekarang inline di `sound/soc.h` |
| `snd_soc_unregister_component` | makro ke `snd_soc_unregister_component_by_driver(dev, NULL)` |
| `watchdog_notify_pretimeout` | sekarang inline (tidak diekspor) |
| `put_task_struct` | 6.18 selalu memakai `call_rcu` + `__put_task_struct_rcu_cb` |
| `devm_ioremap*`, `of_iomap`, `memremap` | tetap mengembalikan NULL, bukan ERR_PTR; pemakaian lama tidak berubah |
| `cpufreq_driver.attr` | field dihapus; atribut standar didaftarkan core |
| `iommu_present` / `iommu_dev_disable_feature` | diganti `iommu_get_domain_for_dev()` di DRM |
| `devm_gpio_request_one`, `dma_pool_create_node` | wrapper dengan argumen tambahan |
| `hrtimer_setup`, `timer_init_key`, `debugfs_create_file_full`, `alloc_workqueue_noprof` | rename/wrapper profil |

## Status verifikasi runtime pasca-bringup

Daftar area berikut pada awalnya tidak dapat dipastikan lewat scan statis,
dan pada uji boot penuh `6.18.65-android17-6-g39d19ad1a460-rama982-4k`
seluruh subsistem terkait berjalan normal tanpa crash/Oops maupun kernel
warning pada jalur berikut:

- field EEVDF `cfs_rq`/`rq` di `scheduler.ko`, `cpufreq_sugov_ext.ko`,
  `task_turbo.ko`, `vip_engine.ko`;
- page migration Mali (`SetPageMovableOps`, tanpa clear);
- jalur DVFSRC/OPP yang tidak lagi mengimpor
  `dvfsrc_get_required_opp_peak_bw` (WLAN, ccmni, mmc);
- sinkronisasi `synchronize_rcu_tasks_trace` pada
  `ufs-mediatek-dbg.ko` dan `mtk_core_ctl.ko`;
- jalur M4U di `iommu_debug.ko` (`CONFIG_DEVICE_MODULES_ARM_SMMU_V3` & `io-pgtable` privat dinonaktifkan di `X6871.config` melalui `10b7f43af200`; build pembersihan header & pengerasan `74f1812dda2d`/`27d69789e37d`/`e99fff9` lulus `8/8` `verify-kmi-abi.py` dan sudah tercakup uji boot `6.18.65` berikutnya tanpa WARN/Oops pada jalur terkait);
- runtime hwparams dan DAPM audio (`snd-soc-mt6895-afe`,
  `snd-soc-mt6368`, speaker & amplifier aktif);
- `bridge`/panel dan IOMMU display (termasuk `mtk_iommu_hw_program()` untuk
  APU IOMMU pasca-RCX resume `6ebc4934a74a`).

## Reproduksi

```sh
# staging 6.12 dan 6.18
S12=<staging-6.12>/lib/modules/6.12.*
S18=<staging-6.18>/lib/modules/6.18.*

# pemindai KCFI
tools/scan-cfi-tracepoints.py --vmlinux <vmlinux-6.18> --modules "$S18"

# audit paritas struct privat kernel (vb2_dc_buf, dll.) & ack_headers.bzl
tools/check-private-structs.py --kver 6.18 --ws <workspace-6.18>
```
