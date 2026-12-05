# Analisa Awal Porting X6871: `6.18-lts` → `common-android18-7.3`

Diperbarui: 2026-12-05 (UTC)

> **Status & batasan:** analisa statis pra-porting ini dilakukan terhadap snapshot
> upstream AOSP **sebelum KMI freeze** (`KMI_GENERATION=0`, belum ada
> `gki/aarch64/abi.stg`, daftar simbol/vendor hook MediaTek/OEM belum lengkap).
> **Belum ada build maupun uji boot `7.3`.** Temuan dipisahkan tegas antara
> delta permanen upstream Linux (`6.19 → 7.3`) & Kleaf (`main-kernel-2027`)
> versus gap sementara pra-KMI-freeze yang harus menunggu hingga KMI freeze
> 2027.

## Ringkasan Kelayakan

**Kesimpulan:** migrasi `6.18 → android18-7.3` sangat layak dan jauh lebih
ringan dibanding loncatan `6.12 → 6.18`.

| Indikator Terukur | Hasil Audit (`6.18.66` vs `7.3.0`) |
|---|---|
| Simbol `vmlinux` diimpor `438` modul OOT `6.18` | `2.653` simbol unik; hanya **~10 kelompok API upstream Linux** benar-benar berubah/dihapus |
| Header privat `ack_headers.bzl` (`110` entri) | Hanya **2** header berubah (`drivers/devfreq/governor.h` naik jadi header publik `include/linux/devfreq-governor.h`; `kernel/sched/ext.h` pindah ke `kernel/sched/ext/ext.h`) |
| Paritas struct privat `struct vb2_dc_buf` | **100% identik** di `videobuf2-dma-contig.c` |
| Vendor hook aktif OOT (`79` unik di `11` modul) | **62 sudah hadir dengan 0 perubahan prototipe**; `17` belum ada di snapshot pra-KMI-freeze (`task_turbo`, `hiber`, `scheduler`, `vip_engine`) |
| Patch `common` & Kleaf X6871 (`4` patch) | `2` apply bersih (`selinux-firmware-load-compat`, `kleaf-localversion-suffix`); `2` patch single-boot hanya konflik konteks ringan (`init/initramfs.c` & `kernel/module/main.c`) |
| Margin ruang Single `boot.img` | `Image.lz4` `42,3 MiB` di `boot_a` `64 MiB` (`~21,7 MiB` bebas); `Image` uncompressed `63,9 MiB` dari batas `124,5 MiB` `mb_kernel` |

## Baseline Snapshot yang Dibandingkan

| Komponen | Referensi `6.18-lts` | Snapshot Upstream `android18-7.3` |
|---|---|---|
| `kernel/manifest` | `common-android17-6.18-2026-09` (`main-kernel-2026`) | `common-android18-7.3` (`738ede0f697c`, `main-kernel-2027`) |
| `kernel/common` | `8822b8a9b90c` + patch SELinux `2b579a354616` (Linux `6.18.66`, KMI `6`) | `android18-7.3` (`b89408ff08b8`, Linux `7.3.0`, KMI `0` / pra-freeze) |
| `alps-kernel_device_modules` | `x6871-android17-6.18` (`0ef1be65910c`) | — (basis cabang `7.3` nanti) |
| `alps-vendor_mediatek_kernel_modules` | `x6871-android17-6.18` (`0f7a30cc7da5`) | — (basis cabang `7.3` nanti) |

---

## 1. Delta Permanen Build System, Kleaf & GKI (`main-kernel-2027`)

| Area | Kondisi `6.18` | Perubahan di `android18-7.3` | Dampak Porting |
|---|---|---|---|
| **Manifest & Kleaf** | `main-kernel-2026` | `main-kernel-2027`; `bazel.MODULE.bazel` menaikkan `rules_cc` (`0.2.17`), `rules_python` (`1.7.0`), `rules_shell` (`0.6.1`), `rules_rust` (`0.63.0`), menambah bzlmod `abseil-cpp`/`protobuf`/`zlib`, `@kleaf_python_toolchain`, `stg` lokal, dan menghapus `prebuilt_rust` lokal | Refresh `patches/bazel_mgk_rules` (`mgk.MODULE.bazel`) untuk `main-kernel-2027`. `patches/kleaf-localversion-suffix.patch` **apply bersih**. |
| **Konstanta toolchain** | `common/build.config.constants` (`CLANG=r596125`, `RUSTC=1.91.1.p4`) | `build.config.constants` dihapus, diganti `common/bazel/constants.scl` (`CLANG=r596125`, `RUSTC=1.98.1.p1`, `KMI_GENERATION=0`) | Verifikasi apakah `bazel_mgk_rules` perlu penyesuaian pembacaan konstanta toolchain. |
| **Modul GKI terproteksi (`bazel/modules_private.bzl`)** | `88` GKI (`cfg80211`/`mac80211` di luar GKI; `zram`/`zsmalloc` di `_COMMON_UNPROTECTED_MODULES_LIST`) | `88` GKI: **`cfg80211.ko` & `mac80211.ko` masuk ke GKI terproteksi**, dan **`zram.ko` & `zsmalloc.ko` dihapus dari daftar unprotected** (kini terproteksi juga). Dihapus: `gzvm.ko`, `rust_binder.ko`, `dwc_pcie_pmu.ko`, `pwrseq-core.ko`. Ditambah: `wonder.ko`, `tcp_bbr.ko`. | **Perubahan daftar modul:** keluarkan `cfg80211.ko`/`mac80211.ko` dari `vendor_dlkm` dan `zram.ko`/`zsmalloc.ko` dari `odm_dlkm`; pakai salinan bertanda tangan GKI `system_dlkm`. Regenerasi `gki_modules_7.3.bzl` lewat `scripts/gen-6.18-gki-modules.py`. |
| **Kconfig GKI (`gki_defconfig`)** | `CONFIG_MODULE_SIG_SHA1=y`, `CONFIG_CFI_CLANG=y` | `CONFIG_MODULE_SIG_SHA256=y`, `CONFIG_CFI=y` (ganti nama dari `CONFIG_CFI_CLANG`) | Single-boot aman (`build-single-boot.sh` menyalin `.config` Kleaf). Perbarui `CONFIG_CFI_CLANG` pada `vendor/mediatek/kernel_modules/sched_cus/BUILD.bazel` (`4` entri) dan config terkait. |
| **3 Patch `common` X6871** | `selinux-firmware-load-compat`, `single-boot-initramfs-last`, `single-boot-modload` | - `common-6.18-selinux-firmware-load-compat.patch`: **apply bersih** (`security/selinux/hooks.c`, offset `+237`).<br>- `common-6.18-single-boot-initramfs-last.patch`: konflik ringan di `init/initramfs.c` (`do_populate_rootfs()` kini memanggil `unpack_initramfs(cookie)` di dalam `scoped_with_init_fs()`).<br>- `common-6.18-single-boot-modload.patch`: 4/5 file apply bersih; hanya 1 hunk di `kernel/module/main.c` (`mod->args = strndup_user(...)` menjadi variabel lokal `args = strndup_user(...)`). | Rebase kedua patch single-boot ke `7.3` hanya memerlukan perubahan konteks ~5–10 baris. |

---

## 2. Delta Permanen API Upstream Linux (`6.19 → 7.3`) pada Modul OOT

Hasil pemindaian `438` modul OOT `6.18` (`2.653` simbol `vmlinux` unik) dan
perbandingan struct inti terhadap `android18-7.3`:

| # | Perubahan API `6.19 → 7.3` | Pengganti di `7.3` | Modul X6871 Terdampak | Estimasi Usaha |
|---|---|---|---|---|
| 1 | **`strncpy()` dihapus** dari `lib/string.c` | `strscpy()` / `strscpy_pad()` / `memcpy()` | **~44 modul** (`aee_aed`, `apusys`, `bt_drv_6895`, `blocktag`, dll.) | **Mekanis** (codemod + cek buffer non-NUL) |
| 2 | **`alarm_start()` / `alarm_start_relative()` dihapus** dan callback `alarm_init()` berubah ke `void (*)(struct alarm *, ktime_t)` | `alarm_start_timer(alarm, expires, false/true)` + ubah return handler `ALARMTIMER_NORESTART` → `void` | **8 modul** (`mt6375-battery`, `mt6375-auxadc`, `mtk_battery_manager`, `tc_charger_framework`, `tc_ambient_temp_det`, `tc_pep50`, `tcpc_class`, `conninfra`) | **Mekanis / Rendah** |
| 3 | **`vb2_ops_wait_prepare` & `vb2_ops_wait_finish` dihapus** | Hapus `.wait_prepare`/`.wait_finish` (kunci ditangani otomatis lewat `q->lock`) | **7 modul media** (`mtk-cam-isp`, `mtk-mml`, `mtk-vcodec-dec/enc`, `mtk_aie_71`, dll.) | **Mekanis / Rendah** |
| 4 | **`register_syscore_ops()` dihapus** | `register_syscore(struct syscore *)` / `unregister_syscore()` | **4 modul** (`ccci_md_all`, `mtk-lpm-legacy`, `mtk-lpm-dbg-common-v1-legacy`, `mtk-spmi-pmic-adc`) | **Rendah** |
| 5 | **`drm_panel_init()` dihapus** | `devm_drm_panel_alloc()` | **1 modul** (`panel-rm69220-vdo-x6871`) | **Rendah** |
| 6 | **DRM Atomic / VBlank / Bridge:** `drm_wait_one_vblank()`, `drm_atomic_state_{alloc,init,clear,default_release}`, `__drm_atomic_state_free`, dan non-atomic `drm_bridge_funcs` (`enable`/`disable`/`pre_enable`/`post_disable`) | `drm_crtc_wait_one_vblank()`, jalur `config->funcs->atomic_state_*` baru, serta migrasi callback bridge ke `atomic_*` bila dipakai | **1 modul kritis** (`mediatek_drm_v1.ko` — display/CWB/Iris) | **Sedang–Tinggi** (fokus manual utama) |
| 7 | **ASoC `snd_soc_component_driver`:** `.pcm_construct`/`.pcm_destruct` diganti nama | `.pcm_new` / `.pcm_free` *(makro `_Generic` `snd_soc_register_component()` tetap tersedia di `include/sound/soc.h`)* | Audio MTK (`mtk-soc-pcm-*`, `snd-soc-mt6895-afe`, `snd-soc-mtk-scp-ultra`, dll.) | **Mekanis / Rendah** |
| 8 | **UFS `ufs_hba_variant_ops`:** `int max_num_rtt` diganti callback | `int (*get_hba_nortt)(struct ufs_hba *hba)` | `ufs-mediatek-mod.ko` | **Sangat Rendah** |
| 9 | **Header privat `ack_headers.bzl` (`2/110`):** `drivers/devfreq/governor.h` & `kernel/sched/ext.h` | Ganti `#include <linux/devfreq-governor.h>` (`apu_top`, `mali_kbase`) lalu hapus dari `ack_headers.bzl`; perbarui ke `kernel/sched/ext/ext.h` | `apu_top`, `mali_kbase`, `scheduler` | **Sangat Rendah** (`scripts/audit-6.18-ack-headers.py`) |
| 10 | **Lain-lain kecil:** `__request_percpu_irq` → `request_percpu_irq_affinity`, `bitmap_print_to_pagebuf` → `sysfs_emit("%*pb")`, `free_reserved_page`, `page_pinner` (`CONFIG_PAGE_PINNER`) | Sesuaikan 1–2 call site per modul | `ffa_v11`, `gz_irq_mod`, `arm_dsu_pmu`, `ccci_util_lib`, `ccci_dpmaif`, `gz_*`, `monitor_hang` | **Rendah** |
| 11 | **Mali MM (`mali_kbase_mt6895_a16w`):** `SetPageMovableOps` / `PG_movable_ops` | Page migration sudah dinonaktifkan di `1a6f030`, sehingga `mali_kbase` terhindar dari churn `movable_ops` | `mali_kbase_mt6895_a16w.ko` | **Rendah** (pertahankan nonaktif) |
| 12 | **WLAN (`wlan_drv_gen4m_6895`) vs GKI `cfg80211.ko` `7.3`** | `cfg80211`/`mac80211` kini GKI terproteksi; audit `struct cfg80211_ops` & `wiphy` `6.19 → 7.3` saat compile | `wlan_drv_gen4m_6895.ko` | **Sedang** |

Struct inti yang terverifikasi **tetap kompatibel** pada snapshot ini:
`drm_panel_funcs`, `devfreq_dev_profile`, `i2c_driver`, `mmc_host_ops`,
`dma_buf_ops`, `thermal_zone_device_ops`, `iommu_ops`, `platform_driver`,
`power_supply_desc`, `struct vb2_dc_buf`, serta field EEVDF
`cfs_rq.h_nr_queued`/`h_nr_runnable`.

---

## 3. Gap Sementara Pra-KMI-Freeze (Tunggu KMI Freeze 2027)

Kedua area berikut **tidak perlu di-workaround sebelum KMI freeze 2027**,
karena OEM (termasuk MediaTek) dan Google lazim menambah simbol serta vendor
hook ke `android18-7.3` menjelang KMI freeze:

1. **Daftar ABI (`gki/aarch64/abi.stg`) & ekspor internal scheduler:**
   `abi.stg` belum ada; lima simbol internal scheduler (`__sched_proxy_exec`,
   `__scx_switched_all`, `__task_rq_lock`, `task_rq_lock`,
   `raw_spin_rq_unlock`) masih ada di `kernel/sched/`, hanya belum diberi
   ekspor GKI OEM.
2. **`17` dari `79` vendor hook `android_vh_*`/`android_rvh_*` aktif OOT
   yang belum hadir di snapshot `7.3` saat ini** (`62` lainnya sudah hadir
   dengan `0` perubahan prototipe):
   - `task_turbo.ko` (`9`): `android_rvh_set_task_comm`,
     `android_rvh_set_user_nice`, `android_vh_alter_futex_plist_add`,
     `android_vh_alter_rwsem_list_add`, `android_vh_binder_restore_priority`,
     `android_vh_binder_set_priority`, `android_vh_binder_transaction_init`,
     `android_vh_cgroup_set_task`, `android_vh_rwsem_init`
   - `hiber.ko` (`4`): `android_vh_binder_alloc_new_buf_locked`,
     `android_vh_binder_preset`, `android_vh_binder_reply`,
     `android_vh_binder_trans`
   - `scheduler.ko` (`4`): `android_rvh_cpu_util_cfs_boost`,
     `android_rvh_find_new_ilb`, `android_rvh_replace_next_task_fair`,
     `android_vh_sched_pelt_multiplier`
   - `vip_engine.ko` (`2`): `android_vh_binder_restore_priority`,
     `android_vh_binder_set_priority`
   - *Kontingensi (`AGENTS.md` §7):* bila sebagian hook tidak kembali setelah
     KMI freeze, `task_turbo`, `hiber`, dan `vip_engine` adalah modul hook
     opsional yang dapat di-guard atau di-drop bersih tanpa memengaruhi boot
     dan hardware inti.

---

## 4. Rencana Bertahap Saat KMI Freeze 2027

1. **Fase 0 — Workspace, Manifest & Kleaf:**
   - Cabangkan `x6871-android18-7.3` dari `x6871-android17-6.18` (jaga `6.18`
     tetap utuh).
   - Buat `local_manifest-7.3.xml`, perbarui patch `bazel_mgk_rules` untuk
     `main-kernel-2027` & `bazel/constants.scl`, jalankan
     `scripts/audit-6.18-ack-headers.py --apply`, dan regenerasi
     `gki_modules_7.3.bzl` lewat `scripts/gen-6.18-gki-modules.py`.
   - Hapus `cfg80211.ko`, `mac80211.ko`, `zram.ko`, dan `zsmalloc.ko` dari
     daftar modul OOT `vendor_dlkm`/`odm_dlkm` (pakai `system_dlkm` GKI).
2. **Fase 1 — Codemod Mekanis `6.19 → 7.3`:**
   - `strncpy` → `strscpy`/`strscpy_pad`, `alarm_start*` → `alarm_start_timer`
     + callback `void`, hapus `.wait_prepare`/`.wait_finish` `vb2_ops`,
     `.pcm_construct`/`.pcm_destruct` → `.pcm_new`/`.pcm_free`,
     `register_syscore_ops` → `register_syscore`, `drm_panel_init` →
     `devm_drm_panel_alloc`, `CONFIG_CFI_CLANG` → `CONFIG_CFI`.
3. **Fase 2 — Adaptasi Manual Terfokus:**
   - `mediatek_drm_v1` (DRM atomic/vblank/bridge), `wlan_drv_gen4m_6895`
     (`cfg80211` `7.3`), `ufs-mediatek-mod` (`get_hba_nortt`), dan evaluasi
     akhir vendor hook `scheduler`/`task_turbo`/`hiber`/`vip_engine` terhadap
     snapshot KMI freeze `7.3`.
4. **Fase 3 — Gerbang Audit Statis & Bringup:**
   - Wajib lulus sebelum flash: `tools/check-private-structs.py`,
     `tools/scan-cfi-tracepoints.py`, audit perubahan semantik `static inline`/
     macro `6.18 → 7.3`, dan `tools/verify-kmi-abi.py --kver 7.3
     --strict-vermagic` (**8/8 PASS**).
   - Rebase 2 patch single-boot (`initramfs_last` & `x6871_single_boot.c`)
     untuk menguji **Single `boot.img` `7.3`**; gunakan pipeline 5-image
     legacy sebagai fallback isolasi bila diperlukan pada bringup awal.
