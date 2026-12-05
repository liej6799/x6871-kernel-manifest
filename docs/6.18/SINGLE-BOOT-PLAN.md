# Rencana Penerapan Single Boot Image `6.18-lts` untuk X6871

Diperbarui: 2026-12-05 (UTC)

> **Status dokumen:** **profil utama `6.18-lts`**. Implementasi Tahap 1–3 selesai, lulus seluruh verifikasi host/ABI (`8/8` `verify-kmi-abi.py --single-boot-dir`), dan metode built-in **`initramfs_last`** **lulus uji fresh boot live (Wi-Fi/BT langsung normal) serta uji TWRP/Recovery** di atas modul stock `6.12` (varian v2 `-rama982` `64 MiB` `89065264eb5cf7ea55c36dec65927d46`; `2–5 Des 2026`). Metode `initramfs_last` ditetapkan sebagai standar utama X6871 setelah percobaan separated `--ramdisk` terverifikasi terbentur batas keras `preloader`/`lk` (`mb_ramdisk = 64,00 MiB` & `LZ4_LEGACY` stock tanpa terminator EOF). Pipeline **5-image** (`boot-lz4.img`, `system_dlkm`, `vendor_boot`, `vendor_dlkm`, `odm_dlkm`) tetap dipertahankan sebagai **legacy/fallback** (untuk `6.12`, GKI resmi, dan bringup awal kernel major berikutnya seperti `android18-7.3`). MD5 build dan status uji perangkat terkini dirawat terpusat di [`STATUS.md`](STATUS.md).

---

## 1. Tujuan & Latar Belakang

Menyediakan profil build **utama `6.18-lts`** yang menghasilkan satu berkas **`boot-single-6.18-lts-rama982.img`** (*self-contained*), sehingga pengguna cukup menjalankan:

```bash
fastboot flash boot boot-single-6.18-lts-rama982.img
```

tanpa mengubah `vendor_boot`, `vendor_dlkm`, `odm_dlkm`, maupun `system_dlkm` (dan *rollback* cukup 1 perintah `fastboot flash boot <boot-stock.img>`).

Pendekatan ini mengadaptasi teknik `initramfs_last` dari `palazik/op13_kernel_6.18` (berbasis `JiaqiLi404/android_kernel_618_for_sm8550`) dengan penyesuaian arsitektur khusus **MT6895 / X6871**:

- Bootloader LK MT6895 tidak mendukung `fastboot boot`, tetapi ukuran partisi `boot_a` = **`64 MiB`** (`67.108.864` B) dan jarak alamat DRAM antara `kernelLoadAddr` (`0x40000000`) ke `dtb` (`0x47C80000`) = **`124,5 MiB`** — cukup lega untuk `Image.lz4` + built-in `initramfs.cpio.zst`.
- X6871 memakai **loader 2-fase in-kernel** (bukan `/k618_umh` di first-stage saja) agar `CONFIG_STATIC_USERMODEHELPER=y` dan `CONFIG_MODULE_SIG_PROTECT=y` tetap aktif, `vmlinux.symvers` tetap identik 100%, dan 12 modul aktif yang memanggil `request_firmware*()` baru dimuat setelah `/vendor` ter-mount.

---

## 2. Kelayakan Hardware & Anggaran Ukuran (Terukur pada `6.18.66`)

Pengukuran langsung terhadap hasil build `6.18.66-android17-6-g2b579a354616-4k`, partisi `boot_a` perangkat, dan header `vendor_boot`:

| Parameter | Nilai Terukur | Batas Hardware X6871 | Margin |
|---|---:|---:|---:|
| Kernel `Image.lz4` (`6.18.66`) | `21,27 MiB` (`21.274.624` B) | — | — |
| `599` `.ko` (`221` `vendor_boot` + `210` `vendor_dlkm` + `57` `odm_dlkm` + `111` `system_dlkm` bertanda tangan) terkompresi `zstd` | `~24,80 MiB` | — | — |
| **Estimasi `boot-single-6.18-lts-rama982.img` (`Image.lz4` + initramfs `zstd` + AVB footer)** | **`~46–47 MiB`** | **`boot_a = 64 MiB`** (`67.108.864` B) | **`~17 MiB` aman** |
| `Image` pasca-dekompresi LZ4 (`42 MiB` kernel + `~25 MiB` initramfs `zstd` + BSS) | **`~75 MiB`** | **`124,5 MiB`** (`dtb` `0x47C80000` − `kernelLoadAddr` `0x40000000`) | **`~50 MiB` aman** |
| Posisi `ramdisk` di DRAM (`mb_ramdisk` preloader) | `0x66F00000`, batas keras `64,00 MiB` (`0x4000000`) | `vendor_boot` (`32,02`–`43,53 MiB`) + `boot.ramdisk` (`0 B`) + `0x400` ≤ `64,00 MiB` | `20,47`–`31,98 MiB` aman untuk KernelSU |
| Buffer sementara Fase 2 (`vmalloc`, ~15–25 `.ko` firmware-dependent + dependensi) | `~12–18 MiB` (dibebaskan otomatis selesai Fase 2) | RAM perangkat `12 GiB` | `0 B` permanen |

### Mengapa Built-In `initramfs_last` (Bukan Separated `--ramdisk` di `boot.img`)

Analisis biner `preloader.img` (`memory_layout.c`) dan `lk.img` (`app/mt_boot/mt_boot.c`) stock X6871 memastikan tiga batas keras bootloader:

1. **Alokasi mblock `preloader.img`:**
   - `mb_kernel`: `0x40000000`, ukuran **`124,50 MiB`** (`0x7c80000`) — sangat lega untuk `Image` + built-in `initramfs.cpio.zst` (`63,90 MiB` uncompressed).
   - `mb_dtb`: `0x47c80000`, ukuran **`4,00 MiB`** (`0x400000`).
   - `mb_ramdisk`: `0x66f00000`, ukuran **`64,00 MiB`** (`0x4000000`).
2. **Validasi & urutan concat `lk.img` (`header_version >= 3`):**
   - `boot_linux_from_storage()` memeriksa `get_ramdisk_real_sz() + 0x400 <= mb_ramdisk.size` (di mana `get_ramdisk_real_sz() = vendor_boot.vendor_ramdisk_size + boot.ramdisk_size`); jika melewati `64,00 MiB`, LK langsung `ASSERT(0)` (`ramdisk_map_sz (0x%x) cannot overrun mb_ramdisk.size (0x%llx)`).
   - Pada normal boot, LK menyalin `vendor_ramdisk` `type=1` (`PLATFORM`) ke `0x66f00000`, melewati `type=2` (`RECOVERY`), lalu menyalin ramdisk `boot.img` **langsung menempel** di belakangnya (0 byte padding).
3. **Konflik batas ukuran & format `LZ4_LEGACY` jika modul dipindah ke `--ramdisk` `boot.img`:**
   - `vendor_boot` stock memakai `LZ4_LEGACY` (`02 21 4c 18`, `32,02 MiB` total; `entry[0]` `28,96 MiB` berakhir tepat di blok ke-10 tanpa terminator `0x00000000`), sedangkan `vendor_boot` OrangeFox memakai `ZSTD` (`43,53 MiB`, menyisakan hanya `20,47 MiB` di `mb_ramdisk`).
   - Arsip `539` `.ko` (`92,16 MiB` uncompressed) gagal pada seluruh format kompresi separated ramdisk:
     - `LZ4_LEGACY` (`32,68 MiB`): total `64,70 MiB` (stock) / `76,21 MiB` (OrangeFox) -> melewati `mb_ramdisk` `64,00 MiB`.
     - `GZIP` (`27,64 MiB`): total `71,17 MiB` melewati `mb_ramdisk` di OrangeFox, dan di `vendor_boot` stock `lib/decompress_unlz4.c` membaca magic `1f 8b 08 00` sebagai panjang blok LZ4 berikutnya (`Decoding failed` -> kernel panic).
     - `ZSTD` (`21,99 MiB`): total `65,52 MiB` tetap melewati `mb_ramdisk` di OrangeFox, ditolak `ksud` (`unsupported cpio header`), dan juga bentrok dengan `unlz4()` di stock.

Dengan demikian, desain **built-in `initramfs_last`** (`ramdisk_size = 0` di `boot.img`) adalah satu-satunya jalur universal di X6871: seluruh modul memanfaatkan kapasitas `mb_kernel` (`124,50 MiB`), tidak menyentuh batas `mb_ramdisk` (`64,00 MiB`), bebas bentrok format kompresi `vendor_boot`, dan tetap menyisakan `~21,7 MiB` pada partisi `boot_a` untuk patcher KernelSU.

---

## 3. Analisis Celah & Keputusan Desain Khusus X6871

Catatan istilah: "stock" di dokumen ini adalah firmware X6871 Android 16 /
kernel 6.12 (branch referensi `X6871-16.3.0.155SP20(OP008PF001AZ)`), bukan
donor Transsion 6.1.

Inspeksi langsung terhadap `gki_defconfig`, hasil build Kleaf `6.18.66`, simbol `.ko` X6871, serta log boot perangkat menemukan 5 kendala yang membedakan X6871 dari OnePlus 13:

| Kendala Terverifikasi di X6871 | Dampak Jika Pakai Metode OP13 Mentah | Solusi di Rancangan X6871 |
|---|---|---|
| `gki_defconfig` menyetel `CONFIG_STATIC_USERMODEHELPER=y` dan `PATH=""` | `call_usermodehelper("/k618_umh", ...)` gagal diam-diam kecuali `STATIC_USERMODEHELPER` dimatikan | **Loader in-kernel di `kernel/module/`** memanggil `load_module()` langsung (lewat `info->kargs`) — `CONFIG_STATIC_USERMODEHELPER=y` tetap utuh |
| Kleaf `trim` men-trim `call_usermodehelper` dan `filp_open` dari `vmlinux.symvers` | Modul OOT `k618_load.ko` gagal `modpost` atau mengubah `abi.stg`/`vmlinux.symvers` | Loader berada di built-in `kernel/module/` dengan trigger modul kosong `x6871_dlkm_load.ko` — **0 perubahan pada `vmlinux.symvers`** (`10.030` simbol identik) |
| **12 modul aktif** di `vendor_dlkm`/`odm_dlkm` memanggil `request_firmware*()` — termasuk `conninfra.ko` (`conninfra.cfg`) & `connfem.ko` (`connfem.cfg`) secara sinkron via `request_firmware_direct()`, plus `mali_kbase`, `snd-soc-fs1599`, `wlan`, `bt`, `apusys`, `leds-aw22xxx` | Memuatnya di first-stage sebelum `/vendor` ter-mount membuat `request_firmware*()` gagal `-2` (`-ENOENT`) sehingga Wi-Fi/BT/GPU/audio mati | **Loader 2-fase:** Fase 1 memuat `system_dlkm` + DLKM non-firmware di first-stage dan men-stash modul Fase 2 ke `vmalloc`; Fase 2 memuatnya otomatis begitu `/vendor/firmware/conninfra.cfg` dan `/odm` muncul pada filesystem nyata non-`ramfs`/`tmpfs` (`path_on_real_fs()`, menolak salinan ramdisk OrangeFox) pasca-`switch_root` |
| `4` modul aktif (`bt_drv_6895.ko`, `gps_pwr.ko`, `gps_scp.ko`, `gps_drv_dl_v050.ko`) tidak ada di `vendor_dlkm/modules.load` (dimuat on-demand oleh `init.bt_drv.rc` & `init.gps_drv.rc`) | Jika `/vendor_dlkm` masih stock 6.12, `insmod` dari `.rc` mencoba memuat `.ko` 6.12 dan gagal | Keempat modul dimasukkan ke daftar Fase 2 setelah `conninfra.ko`, sehingga saat `.rc` berjalan modul 6.18 sudah aktif (`-EEXIST`) |
| `111` modul `system_dlkm` dilindungi `CONFIG_MODULE_SIG_PROTECT=y` (kunci ephemeral Kleaf) dan ~20 modul khusus stock 6.12 tidak dibangun | Relink dengan kunci baru menolak `system_dlkm`; second-stage `insmod_sh` atas `/vendor_dlkm` stock 6.12 menemui `-ENOEXEC` | Relink memakai ulang `certs/signing_key.pem` + `signing_key.x509` persis dari build Kleaf (`.ko` `system_dlkm` disalin tanpa strip); toleransi `-ENOEXEC` aktif khusus saat loader single-boot berjalan |

### Daftar 12 Modul Aktif Pengguna `request_firmware*()` (Seed Fase 2)

| Partisi | Modul | API Firmware Diimpor | Catatan |
|---|---|---|---|
| `vendor_dlkm` | `connfem.ko` | `request_firmware_direct` | Membaca `connfem.cfg` saat init |
| `vendor_dlkm` | `conninfra.ko` | `request_firmware_direct`, `request_firmware` | Membaca `conninfra.cfg` saat probe; wajib setelah `/vendor` ter-mount |
| `vendor_dlkm` | `cfg80211.ko` | `request_firmware`, `request_firmware_nowait` | Membaca `regulatory.db` |
| `vendor_dlkm` | `wlan_drv_gen4m_6895.ko` | `request_firmware`, `firmware_request_nowarn` | Bergantung pada `conninfra` + `cfg80211` |
| `vendor_dlkm` | `bt_drv_6895.ko` | `request_firmware`, `request_firmware_nowait` | On-demand via `init.bt_drv.rc`; dimuat di Fase 2 |
| `vendor_dlkm` | `fmradio_drv_connac2x.ko` | `request_firmware` | Bergantung pada `conninfra` |
| `vendor_dlkm` | `mali_kbase_mt6895_a16w.ko` | `request_firmware` | Membaca `mali_csffw.bin` |
| `vendor_dlkm` | `snd-soc-fs1599.ko` | `request_firmware`, `request_firmware_nowait` | Firmware speaker PA; menarik dependensi hilir audio (`mt6895-mt6368`) ke Fase 2 |
| `vendor_dlkm` | `apusys.ko` | `request_firmware` | Firmware APU |
| `odm_dlkm` | `leds-aw22xxx.ko` | `request_firmware`, `request_firmware_nowait` | Membaca `aw22xxx_cfg_*.bin` |
| `odm_dlkm` | `gt9916_common.ko` | `request_firmware` | Sudah dimuat di `vendor_boot` first-stage (tetap di first-stage) |
| `odm_dlkm` | `tran_richtap_haptic_hv.ko` | `request_firmware`, `request_firmware_nowait` | Sudah dimuat di `vendor_boot` first-stage (tetap di first-stage) |

*(Selain 10 modul di atas yang tidak ada di `vendor_boot`, 3 modul GPS on-demand — `gps_pwr.ko`, `gps_scp.ko`, `gps_drv_dl_v050.ko` — serta seluruh modul yang bergantung pada seed Fase 2 menurut `modules.dep` otomatis ditempatkan di Fase 2.)*

---

## 4. Alur Boot Single-Image

```mermaid
flowchart TD
    A["LK MT6895 memuat boot-single-6.18-lts-rama982.img (Image.lz4 ~46 MiB)"] --> B["Dekompresi Image (~67 MiB) ke 0x40000000 (margin ~50 MiB di bawah DTB 0x47C80000)"]
    B --> C["do_populate_rootfs() — initramfs_last"]
    C --> C1["1. Unpack initrd bootloader (vendor_boot + init_boot: fstab, init, recovery)"]
    C1 --> C2["2. Unpack built-in initramfs.cpio.zst menimpa /lib/modules/*"]
    C2 --> D{"Mode Boot?"}
    D -- Recovery --> R["init memuat modules.load.recovery (215 modul, tanpa trigger DLKM)"]
    D -- Android Normal --> E["First-stage init memuat 165 modul vendor_boot dari /lib/modules/modules.load"]
    E --> F["Baris terakhir: finit_module(x6871_dlkm_load.ko)"]
    F --> G["kthread Fase 1: load system_dlkm (signed) + DLKM non-firmware dari /lib/modules/"]
    G --> H["kthread Fase 1: stash ~15-25 .ko Fase 2 ke buffer vmalloc"]
    H --> I["Spawn kthread Fase 2 lalu kembalikan 0 ke PID 1 (init)"]
    I --> J["First-stage init mount /system, /vendor, /vendor_dlkm, /odm_dlkm, /system_dlkm & switch_root"]
    J --> K["kthread Fase 2 mendeteksi /vendor/firmware/conninfra.cfg + /odm di FS nyata (non-ramfs/tmpfs)"]
    K --> L["Fase 2 memuat modul firmware-dependent + dependensi via load_module() & free_copy()"]
    L --> M["Second-stage init / insmod_sh (~t=4.8s): modul 6.18 -> -EEXIST (OK), modul stock 6.12 -> -ENOEXEC ditoleransi"]
    M --> N["vendor.all.modules.ready=1 -> Android boot penuh"]
```

---

## 5. Rencana Implementasi Bertahap

Seluruh berkas baru ditempatkan di repo **`x6871-kernel-manifest`** agar kedua repo modul OOT (`alps-kernel_device_modules`, `alps-vendor_mediatek_kernel_modules`) dan checkout `common` Kleaf standar tetap bersih.

### Tahap 1 — Patch Kernel Opt-In `common` (Hanya untuk Worktree Single-Boot)

| Berkas Baru (`x6871-kernel-manifest`) | Ringkasan Perubahan |
|---|---|
| `patches/common-6.18-single-boot-initramfs-last.patch` | Mengubah `do_populate_rootfs()` di `init/initramfs.c` agar `initrd` bootloader di-unpack sebelum built-in initramfs (`__initramfs_start`), kecuali saat `!initrd_start` atau `CONFIG_INITRAMFS_FORCE=y`. |
| `patches/common-6.18-single-boot-modload.patch` | 1) Menambah dukungan `info->kargs` di `load_module()` (`kernel/module/main.c`) agar jalur internal tidak memanggil `strndup_user()`.<br>2) Menambah `kernel/module/x6871_single_boot.c` (digerbangi `CONFIG_X6871_SINGLE_BOOT_LOADER`): trigger pada akhir muat `x6871_dlkm_load`, `kthread` Fase 1 (`wait_for_completion_timeout` 60 s), stash `vmalloc` Fase 2, dan `kthread` Fase 2 mem-polling `vendor_firmware_ready()` tiap `50 ms` (timeout `30 s`) yang memeriksa `path_on_real_fs("/vendor/firmware/conninfra.cfg")` dan `"/odm"` pada superblock non-`ramfs`/`tmpfs` (fallback `"/vendor/firmware"` setelah `2 s`), bebas bocor memori di semua jalur error.<br>3) Menambah toleransi `-ENOEXEC` + pembatas log *foreign module* (20 baris pertama + hitungan periodik) pada `finit_module`/`init_module` saat mode single-boot aktif (`x6871_single_boot_tolerate=1`, dapat dimatikan lewat parameter kernel `=0`). |

Aturan kualitas wajib pada patch kernel:
- Header `SPDX-License-Identifier: GPL-2.0-only` pada file baru.
- Tidak menambah simbol ekspor baru (`vmlinux.symvers` harus byte-identical).
- Tidak mematikan `CONFIG_STATIC_USERMODEHELPER` maupun `CONFIG_MODULE_SIG_PROTECT`.
- Tidak menambah `BUG()`/`BUG_ON()` maupun compiler warning baru.

### Tahap 2 — Trigger Module & Pengemas Layer Initramfs

| Berkas Baru (`x6871-kernel-manifest`) | Ringkasan Perubahan |
|---|---|
| `tools/single-boot/x6871_dlkm_load.c` | Modul 10 baris (`SPDX-License-Identifier: GPL-2.0-only`) dengan `module_init` kosong; dicantumkan hanya di baris terakhir `modules.load` (tidak di `modules.load.recovery`). |
| `tools/single-boot/stage-single-boot.py` | 1) Mengumpulkan `221` `vendor_boot` + `210` `vendor_dlkm` + `57` `odm_dlkm` (di-strip) + `111` `system_dlkm` (**tidak di-strip**, cek trailer `~Module signature appended~`) + `x6871_dlkm_load.ko` dengan deduplikasi terkontrol (`mtk-socinfo`, `zram`, `zsmalloc`, `gt9916_common`, `tran_richtap_haptic_hv`).<br>2) Menjalankan `depmod` gabungan terhadap `System.map` -> `modules.dep`, `modules.alias`, `modules.softdep`.<br>3) Menyusun `modules.load`, `modules.load.recovery`, `x6871_batch.load` (Fase 1 topologi), dan `x6871_post_vendor.load` (Fase 2 topologi: 10 seed firmware + 3 GPS + seluruh dependensi hilirnya).<br>4) Memverifikasi 0 unresolved symbol, 0 CRC mismatch terhadap `vmlinux.symvers`, lalu mengemas `initramfs.cpio` (`cpio -o -H newc -R 0:0`, hanya berisi `lib/modules/*`). |

### Tahap 3 — Skrip Build & Relink Terisolasi

| Berkas Baru (`x6871-kernel-manifest`) | Ringkasan Perubahan |
|---|---|
| `tools/build-single-boot.sh` | 1) Memakai git worktree sementara dari `common` `HEAD` (`$TMPDIR/single-boot-work/common-src`) dan menerapkan 2 patch single-boot hanya di worktree tersebut.<br>2) Menyalin `.config`, `abi_symbollist.raw`, `certs/signing_key.pem` (sebagai `certs/kleaf_signing_key.pem` dengan `CONFIG_MODULE_SIG_KEY="certs/kleaf_signing_key.pem"` agar Kbuild tidak menjalankan keygen ulang pada cold build), dan `certs/signing_key.x509` dari `out_bazel_6.18_lts`, mengaktifkan `CONFIG_X6871_SINGLE_BOOT_LOADER=y` + `CONFIG_INITRAMFS_COMPRESSION_ZSTD=y`, dan membangun dengan toolchain persis Kleaf (`clang-r596125`).<br>3) Membangun `x6871_dlkm_load.ko`, menjalankan `stage-single-boot.py`, menyetel `CONFIG_INITRAMFS_SOURCE`, lalu relink `Image` + `Image.lz4`.<br>4) Menjalankan seluruh *hard gate* (paritas `vmlinux.symvers`, paritas X.509 cert, ukuran `Image` < `115 MiB`, packing `mkbootimg` v4 + `avbtool add_hash_footer`, `avbtool verify_image`, ukuran `boot-single-6.18-lts-rama982.img` ≤ `64 MiB`).<br>5) Menulis `boot-single-6.18-lts-rama982.img.buildinfo` berisi commit hash, jumlah modul per fase, ukuran, dan MD5. |

Script memakai `LOCALVERSION_SUFFIX=-rama982` secara default, sehingga kernel
release menjadi `...-rama982-4k` dan nama artefak default
`boot-single-6.18-lts-rama982.img`. Override dengan `--suffix` atau environment
`LOCALVERSION_SUFFIX` bila diperlukan.

---

## 6. Rencana Verifikasi

### 6.1 Verifikasi Host / Otomatis (Wajib Lulus Sebelum Flash)

1. `cmp -s <kleaf>/vmlinux.symvers <single>/vmlinux.symvers` -> **0 selisih** (`10.030` simbol ABI).
2. `cmp -s <kleaf>/certs/signing_key.x509 <single>/certs/signing_key.x509` -> **identik** (`111` modul `system_dlkm` lolos `CONFIG_MODULE_SIG_PROTECT`).
3. `tools/verify-kmi-abi.py --kver 6.18 --strict-vermagic --out-dir "$HOME/x6871-6.18/ws/out_bazel_6.18_lts" --single-boot-dir "$HOME/tmp/single-boot-work/stage/rd/lib/modules"` -> **8/8 PASS** (mandiri tanpa perlu repack 5-image).
4. `tools/check-private-structs.py --kver 6.18` -> **3/3 PASS**; `tools/scan-cfi-tracepoints.py --vmlinux <single>/vmlinux` -> **0 mismatch**.
5. Inspeksi `cpio -t < initramfs.cpio` hanya memuat `lib/modules/*`; `modules.load` diakhiri `x6871_dlkm_load.ko`; `modules.load.recovery` tidak memuat `x6871_dlkm_load.ko`.
6. Batas ukuran: `Image` uncompressed < `115 MiB`; `boot-single-6.18-lts-rama982.img` ≤ `67.108.864` B (`64 MiB`); `unpack_bootimg` header v4 (`ramdisk size: 0`); `avbtool verify_image` PASS.
7. `checkpatch.pl` 0 error pada setiap commit.

### 6.2 Verifikasi Perangkat Bertahap (Manual)

1. **Siapkan rollback:** simpan `boot-lz4.img` (set 5-image aktif) dan `boot.img` stock di PC.
2. **Tahap Uji 1 (Validasi loader di atas 5-image `6.18` yang terpasang):**
   - `fastboot flash boot boot-single-6.18-lts-rama982.img && fastboot reboot`
   - Periksa `uname -r`, `dmesg | grep x6871_modload` (Fase 1 & Fase 2 sukses, 0 gagal, buffer `vmalloc` bebas), 0 error `firmware`/`Unknown symbol`/`UBSAN`/`Oops`, serta fungsi Wi-Fi, BT, GPS, GPU, Audio, Kamera/SensorHub/CWB/OIS, Touch, dan FOD.
3. **Tahap Uji 2 (Skenario penuh di atas partisi stock `6.12`):**
   - Flash `vendor_boot`, `vendor_dlkm`, `odm_dlkm`, dan `system_dlkm` stock `6.12`, lalu flash **hanya** `fastboot flash boot boot-single-6.18-lts-rama982.img`.
   - Verifikasi seluruh checklist Tahap Uji 1 ditambah `getprop vendor.all.modules.ready` = `1`, `lsmod | wc -l` setara set 5-image (`~500+`), dan verifikasi boot Recovery.
4. **Rollback 1 perintah:** `fastboot flash boot <boot-sebelumnya.img>`.

---

## 7. Keputusan Desain Final

1. **Metode pengemasan standar (`initramfs_last`):** modul dikemas ke built-in `initramfs.cpio.zst` (`zstd -19 -T0`) dengan `patches/common-6.18-single-boot-initramfs-last.patch` dan `ramdisk_size = 0` di header `boot.img`, serta padding tepat `64 MiB` (`boot_a`) agar menyisakan `~21,7 MiB` untuk patcher KernelSU. Pendekatan separated `--ramdisk` ditutup karena batas keras `preloader`/`lk` (`mb_ramdisk = 64,00 MiB` dan `LZ4_LEGACY` stock tanpa terminator EOF).
2. **Toleransi `-ENOEXEC`:** aktif otomatis khusus pada kernel single-boot (`x6871_single_boot_tolerate=1`, tanpa ubah `bootconfig`/`cmdline` di `vendor_boot` stock; dapat dimatikan via `x6871_single_boot_tolerate=0`).
3. **Isolasi trigger module & patch:** `x6871_dlkm_load.c` dan kedua patch single-boot disimpan di repo manifest (`tools/single-boot/` dan `patches/`) dan hanya diterapkan pada git worktree sementara agar `common` Kleaf standar dan kedua repo modul OOT tetap bersih.
4. **Cakupan uji & posisi pipeline:** fresh boot normal di atas modul stock `6.12` (Wi-Fi & Bluetooth langsung normal pada v2 `89065264eb5cf7ea55c36dec65927d46`) serta **uji TWRP/Recovery** (laporan pengguna, `5 Des 2026`) keduanya telah lulus di perangkat (lihat [`STATUS.md`](STATUS.md)). Single `boot.img` ditetapkan sebagai jalur utama `6.18-lts`, sedangkan pipeline 5-image dipertahankan sebagai *legacy/fallback*.
