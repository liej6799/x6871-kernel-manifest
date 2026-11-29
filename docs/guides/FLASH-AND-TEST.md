# FLASH & TEST — Prosedur Uji Boot & Checklist X6871

Panduan membuat image partisi kernel (`vendor_boot`, `vendor_dlkm`, `odm_dlkm`),
prosedur flash & rollback, serta checklist pengujian subsistem di perangkat.

- **Baseline stabil (6.12, KMI 6):** lulus boot Android 16 dengan GKI resmi
  Google `android16-6.12-2026-09_r16` ([riwayat hasil uji subsistem](../archive/6.12/HANDOFF-HISTORY.md#hasil-uji-perangkat-sebelum-migrasi-kmi-5)).
- **Pratinjau 6.18:** status uji dan komposisi ada di [STATUS.md](../6.18/STATUS.md).
  Boot sistem 6.18 membutuhkan [patch SELinux `firmware_load`](SELINUX-6.18.md).
- **Aturan keras:** jangan mencampur image **6.12** (KMI 6) dengan **6.18**
  (KMI 5 atau `6.18-lts` KMI 6). Untuk arsip repack manual lama, lihat
  [REPACK-HISTORY](../archive/6.12/REPACK-HISTORY.md).

## 0. Tiga kenyataan yang menentukan prosedur

1. **Pembagian partisi modul di X6871:**
   - **`vendor_boot`** (`vendor_ramdisk00/lib/modules/`, flat tanpa subdirektori versi): memuat **222 modul** first-stage/recovery pada 6.12 KMI 6 (**221** pada 6.18) bersama `modules.dep`, `modules.alias`, `modules.softdep`, `modules.load` (165 entri), dan `modules.load.recovery` (216 entri).
   - **`vendor_dlkm` + `odm_dlkm`** (partisi logis di `super`, format EROFS + AVB hashtree footer): memuat **266 modul** (**209** `vendor_dlkm` + **57** `odm_dlkm`, `modules.load` 191/57); modul GKI terproteksi dikecualikan.
2. **Kernel dan modul terikat oleh simbol + CRC, bukan release string.**
   Build ini memakai `CONFIG_MODVERSIONS`, dan `same_magic()` di
   `kernel/module/version.c` melewati token pertama vermagic saat modul punya
   CRC (`/* First part is kernel version, which we ignore if module has crcs */`).
   Yang dibandingkan hanya ` SMP preempt mod_unload modversions aarch64`,
   sehingga release string boleh berbeda selama simbol dan CRC-nya cocok
   (perbandingan historis KMI 5 mencatat `2174/2174` CRC kernel cocok). Untuk
   setiap build rilis, gunakan pasangan image dari generasi KMI yang sama (§1).
3. **Build modul tidak menghasilkan DTB/DTBO perangkat.** Repack
   `vendor_boot` mempertahankan DTB dari image dasar recovery (OrangeFox/TWRP).
   `dtbo.img` bawaan perangkat tidak diubah atau di-flash dalam panduan ini.

## 1. Komposisi Artefak 6.12 (KMI 6)

Bangun ketiga image modul X6871 sendiri lewat [§2](#2-membuat-image-vendor_boot--dlkm),
lalu pasangkan dengan dua image GKI resmi Google di bawah. Tabel ini mencatat
komposisi dan checksum referensi dari build uji `v19-kmi6` (semua GitHub Release
lama sudah dihapus).

| Artefak | Sumber | Catatan |
|---|---|---|
| `boot-lz4.img` & `system_dlkm.erofs.img` | [artefak Google GKI `android16-6.12-2026-09_r16` (build `16901051`, `kernel_aarch64`)](https://ci.android.com/builds/submitted/16901051/kernel_aarch64/latest) | **Wajib** KMI 6 (`6.12.92-android16-6`); flash masing-masing ke partisi `boot` dan `system_dlkm`. |
| `x6871-twrp-vendor_boot-v19-kmi6.img` | `tools/repack-vendor-boot-latest.sh` | **67.108.864 B**, **222** modul source KMI 6 (`md5 91eb249ff001d250fad855c40476f1b5`, kernel `20a8f5d`/`fa18f7f`, vermagic `6.12.92-android16-6-g7cc745542612-4k`); `dtb`/`bootconfig`/`vendor_ramdisk01` identik TWRP; `modules.load` 165, `modules.load.recovery` 216, `modules.dep` 0 referensi menggantung. |
| `vendor_dlkm.img` | EROFS + AVB (`fastbootd`) | **209** modul source KMI 6 (`md5 5f7b6cecb1c44a1ffc3280dd481fbfcf`, `191` `modules.load`); 3 modul GKI terproteksi dikeluarkan. |
| `odm_dlkm.img` | EROFS + AVB (`fastbootd`) | **57** modul source KMI 6 (`md5 6ee3cadceb5c4750dbbfe3d0056b6ea8`, `57` `modules.load`). |
| `dtbo.img` | stock, tidak diubah | build tidak menghasilkan dtbo. |
| staging modul | `.../mgk_64_k612_customer_modules_install.user/staging/lib/modules/6.12.92-android16-6-g7cc745542612-4k` | 553 file / 552 nama unik (trimmed via `x6871_modules.bzl`). |

## 2. Membuat image vendor_boot & DLKM

Siapkan workspace sesuai [README](../../README.md#build-dari-source). Repack
`vendor_boot` juga membutuhkan image recovery dasar untuk X6871 (tidak disertakan
di repo) dan checkout `cfig/Android_boot_image_editor` yang mendukung zstd
(lihat [setup patch zstd di BUILD.md](BUILD.md#setup-patch-zstd-untuk-android_boot_image_editor)).
Untuk **6.18**, unduh [`OrangeFox-X6871-k6.18-xos16.3.0.155.img`](https://github.com/transsion-custom-recovery-6-12/twrp-device_infinix_Infinix-X6871/releases/download/fox-16.0-k6.18-20261128/OrangeFox-X6871-k6.18-xos16.3.0.155.img)
(rilis `fox-16.0-k6.18-20261128`, MD5 `6503f225505f24bb18cd9453ae1abca4`,
SHA-256 `3d194830507f4d350caf99f2181aaf4a303dff13271c0082cda67670e6edaa8c`;
sudah menyertakan `permissive kernel;`); untuk **6.12**, gunakan rilis `k6.12`
(`fox-16.0-20261128`) dari repo yang sama. Taruh image dasar sebagai
`vendor_boot.img` di direktori packer, lalu jalankan `./gradlew unpack` dari sana.
Pastikan `build/unzip_boot/root.1` ada dan dependensi Gradle tersedia untuk
`pack --offline`.

Contoh memakai checkout packer di `<dir-packer>`. Siapkan `python3`, `llvm-strip`,
`llvm-objcopy`, `readelf`, `depmod`, `modinfo`, `zstd`, dan `cpio` di `PATH`.

```bash
cd ~/x6871-kernel-manifest
export KERNEL_ROOT="$HOME/x6871-kernel"
export PACKER="<dir-packer>"
out="$HOME/x6871-out"
work="$out/dlkm-latest-work"

./tools/repack-vendor-boot-latest.sh --out "$out/vendor_boot-test.img" &&
  ./tools/repack-dlkm-latest.sh --out-dir "$out" --work-dir "$work" &&
  ./tools/verify-kmi-abi.py \
    --vb-dir "$PACKER/build/unzip_boot/root.1/lib/modules" \
    --vd-dir "$work/vendor_dlkm/lib/modules" \
    --od-dir "$work/odm_dlkm/lib/modules"
```

Untuk **6.18**, arahkan `KERNEL_ROOT` ke workspace 6.18 dan tambahkan
`KVER=6.18` ke kedua skrip repack serta `--kver 6.18` ke `verify-kmi-abi.py`
(pada profil uji `6.18-lts`, beri juga `--staging` dan `--out-dir`
eksplisit ke `out_bazel_6.18_lts/`; lihat [BUILD.md](BUILD.md#profil-uji-618-lts-android17-618-lts-61865-kmi-6-build-gki-lokal)).

Skrip repack `vendor_boot` menjalankan build Bazel, mengambil staging hasil
build itu, men-stage 222 modul dari `tools/recovery-modules.txt`, menghapus debug
info, meregenerasi `modules.dep`/`alias`/`softdep`, pack dengan
cfig/Android_boot_image_editor, lalu membongkar hasilnya dan **gagal**
kalau ada `.ko` yang beda dari staging. Modul tidak pernah disalin dari
image lama.

Gunakan `--work-dir` kosong atau direktori kerja yang sudah ditandai oleh
skrip DLKM. Jika direktori lama belum bertanda, gunakan path baru; direktori
kerja yang ditandai akan dibuat ulang saat repack berikutnya. Hanya lanjut
ke flash jika semua langkah lulus.

`tools/pack-vendor-boot.sh` adalah tool legacy dan **jangan dipakai untuk
X6871**: ia memfilter berdasarkan nama stock sehingga modul build-only
(`adaptive-ts`, `gt9916_common`, `mtk-mmc`, `tran_richtap_haptic_hv`)
bisa hilang. Detail repack: [BUILD.md](BUILD.md#repack-vendor_boot-wajib-dari-build-terbaru) dan [`PRETEST.md` §44](../archive/6.12/PRETEST.md).

## 3. Flash dan rollback

Khusus X6871 dengan bootloader terbuka. Cadangkan data dan siapkan set image
rollback lengkap sebelum mulai. Pakai satu set image yang cocok sesuai §1.
Jalankan satu per satu; jika ada perintah gagal, jangan lanjut ke reboot Android.

```bash
# 1. Dari bootloader fastboot (bootloader unlocked; image tidak ditandatangani)
fastboot flash boot boot-lz4.img
fastboot flash vendor_boot vendor_boot-test.img

# 2. Masuk fastbootd untuk partisi logis (system_dlkm + vendor_dlkm + odm_dlkm):
fastboot reboot fastboot
fastboot getvar is-userspace  # harus yes
fastboot flash system_dlkm system_dlkm.erofs.img
fastboot flash vendor_dlkm vendor_dlkm.img
fastboot flash odm_dlkm odm_dlkm.img

# 3. Boot Android
fastboot reboot
```

*(Pada profil uji `6.18-lts` build GKI lokal, flash kelima image hasil build
tersebut sekaligus — termasuk `system_dlkm.flatten.erofs.img` dari
`./build.sh gki` — dan jangan campur dengan image Google CI atau KMI 5.)*

Untuk rollback, ulangi urutan di atas dengan satu set image lengkap:

- **Kembali ke set build lain (mis. KMI 5 lama atau 6.12 stabil):** gunakan
  kelima image (`boot`, `vendor_boot`, `system_dlkm`, `vendor_dlkm`,
  `odm_dlkm`) dari set build/GKI yang sama; jangan mencampur antar generasi KMI.
- **Kembali ke stock:** pulihkan kelima partisi yang diubah (`boot`,
  `vendor_boot`, `system_dlkm`, `vendor_dlkm`, `odm_dlkm`) dengan image dari
  firmware bawaan yang sama. Prosedur ini tidak mengubah `dtbo`.

## 4. Checklist boot per subsistem

Ambil `dmesg` penuh setelah boot, lalu periksa:

| Subsistem | Cek | Kriteria lulus |
|---|---|---|
| Loader modul | `dmesg \| grep -E 'Unknown symbol\|disagrees about version\|version magic'` | kosong |
| Storage/UFS | `dmesg \| grep -iE 'ufs\|scsi'`; `ls /dev/block/by-name`; mount `/data` | UFS probe, semua partisi ada, `/data` ter-mount |
| Display/panel & AOD | matikan lalu nyalakan layar + uji AOD; `dmesg \| grep -iE 'lcm_prepare\|panel_doze\|underrun'` | resume normal, mode 144/120/60/40 Hz & AOD bersih, 0 underrun |
| Touch & DT2W | `dmesg \| grep -iE 'goodix\|tran_touch'` | touch normal (`goodix_ts_report_finger`); masuk AOD tidak memicu `drm notify tp resume start`; double-tap memicu `got valid gesture type 0xcc` |
| Charger/USB | cabut-colok kabel; `dmesg \| grep -iE 'tran_extcon\|ssusb_set_mode\|online=.*type=\|pullup\|gadget RESET'` | cabut → role NONE, colok → `online=1, type=1` (SDP), `pullup D+`, `gadget RESET`; ADB kabel/MTP tersambung kembali |
| Fuel gauge | ambil `dmesg` dari awal boot hingga pengisian selesai; cek `X6871 fuelgauged ABI matched`, `FG_DAEMON_CMD_SET_KERNEL_UISOC`, dan `CHG_STAT` | daemon memperbarui UI; catat persentase saat `DONE` (`0x07`) secara terpisah. Lihat [PRETEST §70](../archive/6.12/PRETEST.md#70-uji-fuel-gauge-mt6375--kmi-7). |
| Audio | `dmesg \| grep -iE 'mt6895-afe\|fs15xx\|snd'`; uji speaker | card terdaftar, PA aktif, tidak ada timeout IPI |
| Kamera & Video | foto + rekam video 1080p lalu simpan; `dmesg \| grep -iE 'check_codec_id\|venc\|LARB7'` | `check_codec_id ipi id 1 is correct`, `slbc_request 1`, `mtk_vcodec_enc_clock_on`, **0** fault `LARB7_PORT24`/`mva=0x0` |
| OTP kamera | uji S5KHM6SX dan GC32E1, lalu cek log HAL untuk jalur kalibrasi | catat operasi kamera dan pemakaian data OTP secara terpisah; kamera normal saja tidak membuktikan HAL tidak memakai fallback. Lihat [PRETEST §69](../archive/6.12/PRETEST.md#69-uji-kamera-dengan-port-otp--kmi-7). |
| Connectivity | `dmesg \| grep -iE 'wlan\|wmt\|bt'`; `ip link` | `wlan0` ada dan tersambung |
| Sensor/thermal | `dmesg \| grep -iE 'thermal\|lvts\|sensorhub'` | tidak ada trip panic |
| RTC/PMIC | `dmesg \| grep -iE 'mt6685\|rtc\|spmi'` | RTC jalan, tidak ada error SPMI |
| Key/PMIC keys | `getevent` | volume/power berfungsi |
| Fingerprint (FOD) | `ls -l /dev/goodix_fp`; `cat /sys/kernel/tran_fp/vendor_name`; `dmesg \| grep -iE 'tran_fp\|fp key finger\|notify fingerprint'` | `/dev/goodix_fp` ada, `vendor_name=goodix_opt_tee`, sentuh ikon FOD memicu `fp key finger` (key `195`) + HBM uevent `TRAN_FULL_HBM_EVENT=FULL_HBM_SET` |
| tkv | `/proc/tkv` | ada, atau log `refusing to map` (aman) |
| tnek | `/dev/tnek` | ada |
| LED AW22XXX | cek `aw22xxx_i2c_probe probe completed successfully!` di `dmesg` dan `/sys/class/leds/aw22xxx*`; coba efek dari UI | catat probe dan efek secara terpisah: node sysfs tidak membuktikan LED menyala. Lihat [PRETEST §71](../archive/6.12/PRETEST.md#71-uji-probe-aw22xxx--kmi-7). |
| Reboot/suspend | `reboot`; `echo mem > /sys/power/state` | tidak hang; bila hang, ikuti prosedur di §6 |

### Uji fokus USB replug

1. Boot dengan USB debugging aktif. Verifikasi `adb -d shell true` dari PC;
   `-d` memastikan yang diuji adalah transport USB, bukan Wi-Fi.
2. Cabut hingga port berubah ke NONE, lalu colok kembali. Ulangi minimal
   tiga kali tanpa `stop/start adbd` atau mengubah mode USB. Tiap siklus harus
   kembali ke DEVICE, mengeluarkan `pullup D+` dan `gadget RESET`, lalu
   `adb -d shell true` berhasil. Uji File Transfer (MTP), OTG, dan charger
   dinding terpisah; mode charge-only jangan ikut mengekspor fungsi data.
3. Jika port DEVICE tetapi PC tidak bisa enumerasi, ambil `dmesg`/`logcat -b all`
   dari terminal lokal atau ADB nirkabel. Rekam juga status ini sebelum dan
   setelah kegagalan (akses root mungkin diperlukan untuk configfs):

   ```sh
   getprop sys.usb.config
   getprop sys.usb.state
   getprop sys.usb.ffs.ready
   cat /config/usb_gadget/g1/UDC
   cat /sys/class/udc/11201000.usb0/state
   ```

   `new device session without pullup (gadget bound=0)` menunjukkan tidak
   ada gadget aktif saat replug. Lihat [`PRETEST.md` §65](../archive/6.12/PRETEST.md) untuk pembeda
   dari kegagalan pullup dengan gadget masih terikat.

*(Catatan historis: bug USB cabut-colok sebelumnya tercatat pada GKI kustom;
[`PRETEST.md` §67–§68](../archive/6.12/PRETEST.md) tidak memuat log khusus uji
cabut-colok pada GKI resmi KMI 6.)*

## 5. Delta yang **wajar** terlihat (bukan bug)

- **20 modul stock tidak ada**: 2 panel + alias panel, 3 MMC/SD, 7 fork
  storage/UFS, 4 modul yang butuh `transsion_tranlog`, dan 3 fitur
  independen (`tkv_recovery`, `tran_rhi`, `tran_expand_key`).
- **Storage memakai stack GKI/MTK**, bukan fork Transsion. Karena itu
  `ufs-mediatek-mod.ko` kita hanya bergantung pada `ufs-mediatek-dbg`,
  `irq-dbg`, `blocktag`, `rpmb` — bukan `tran-ufshcd-*`.
- **`modules.load`/`modules.load.recovery`**: 165/216 entri. Entri stock
  yang modulnya tidak ada di build dibuang; modul build-only ditambahkan.
- **`mtk-socinfo.ko` ter-build dua kali** (`kernel/` dan `extra/`).
  `tools/stage-recovery-modules.py` sengaja memilih salinan `kernel/`,
  sama dengan image yang sudah terbukti boot.
- **Staging build KMI 6 setelah pemangkasan berisi 553 file / 552 nama unik.**
  Staging mencakup modul di luar `vendor_boot`. Daftar 222 modul untuk
  `vendor_boot` dikunci oleh `tools/recovery-modules.txt`, bukan filter nama
  stock, supaya modul build-only tidak hilang.
- **DTB dari image dasar recovery (OrangeFox/TWRP) dan DTBO bawaan perangkat** dipakai apa adanya.
  Jika driver melaporkan properti Device Tree yang tidak dikenal, cek
  kecocokan properti itu dengan driver yang dibangun.
- **API hardware baru** di tiga modul: `clk-common`, `tran_ldo`,
  `tran_usb_ctrl`. Pantau probe-nya.

## 6. Kalau boot gagal

1. `dmesg | grep -iE 'Unknown symbol|disagrees about version of symbol|no symbol version'`
   → simbol hilang atau CRC beda. Ini pemeriksaan yang benar; pesan
   `version magic ... should be` hanya muncul kalau bagian
   ` SMP preempt mod_unload modversions aarch64` yang berbeda, bukan release.
2. Cek kernel yang jalan dengan `uname -r`, lalu pastikan `boot.img` dan
   `system_dlkm.img` berasal dari rilis GKI yang ditargetkan oleh modul (§1).
3. Tidak ada `/dev/block/by-name` → UFS tidak probe; cek
   `dmesg | grep -i ufs` dan `phy-mtk-ufs`.
4. Layar mati tapi sistem hidup → panel/dtb; cek `dmesg | grep -i dsi`.
5. Ambil `pstore`/`ramoops` (`/sys/fs/pstore`) atau UART untuk panic.
6. Rollback dengan image stock sebelum mencoba varian berikutnya.

### Kalau sistem hang (tanpa panic)

1. **Jangan long-press langsung.** `hang_detect` melakukan kick tiap 3 detik
   dengan timeout 300 detik; tunggu minimal 5 menit agar mekanisme deteksi
   sempat menulis panic/dump. Reset sebelum timeout (mis.
   `reboot_longkey`) tidak menghasilkan panic/KE yang bisa dianalisis.
2. Bila `adb` masih merespons saat layar beku, ambil `dmesg`,
   `logcat -b all -d`, dan `/proc/<pid>/stack` sebelum reboot; catat baris
   `hang_detect HANG_KICK` terakhir.
3. Setelah reboot, ambil `/sys/fs/pstore` **segera** — ring buffer `dmesg`
   cepat tergulir dan `console-ramoops` hanya menyimpan jendela terakhir.
   Periksa `ro.boot.bootreason`; nilai `reboot_longkey` berarti reset manual.
4. Cek `/data/vendor/aee_exp` untuk KE baru; bila kosong, tidak ada dump.
5. Untuk isolasi pada 6.18, uji ulang dengan
   `echo 0 > /sys/kernel/sched_proxy_exec/enable` (root) untuk memisahkan
   pengaruh fix proxy execution.

## 7. Kalau modul gagal load: cek `modules.dep`

Gejala di `pstore`/`dmesg`:

```text
init: Loading module /lib/modules/usb_dp_selector.ko with args ''
usb_dp_selector: Unknown symbol mtk_dp_SWInterruptSet (err -2)
usb_dp_selector: Unknown symbol mtk_dp_aux_swap_enable (err -2)
usb_dp_selector: Unknown symbol mtk_dp_set_pin_assign (err -2)
init: Failed to insmod '/lib/modules/usb_dp_selector.ko' with args '': No such file or directory
init: Loaded 54 modules from /lib/modules
init: Failed to load kernel modules
init: InitFatalReboot: signal 6
reboot: Restarting system with command 'bootloader'
```

Penyebabnya bukan modulnya, tapi **`modules.dep`**. `usb_dp_selector`
mengimpor `mtk_dp_*` dari `mediatek_drm_v1.ko` (nama modulnya
`mediatek-drm`), dan init (libmodprobe) memuat dependensi lebih dulu
berdasarkan file itu. Kalau dependensi hilang, `mediatek_drm_v1` belum
ter-load saat `usb_dp_selector` di-insmod → `Unknown symbol` → init abort →
reboot ke bootloader.

Versi awal `tools/pack-vendor-boot.sh` membuat `modules.dep` dari
`modinfo -F depends`, dan field itu berisi **nama modul**, bukan nama file
(`mediatek-drm` vs `mediatek_drm_v1.ko`), sehingga dependensi tersebut
hilang tanpa peringatan. Sekarang skrip memakai `depmod` (berbasis simbol +
CRC, sama seperti stock): 318 → 783 dependensi, dan
`usb_dp_selector.ko: /lib/modules/mediatek_drm_v1.ko ...` kembali ada.

Verifikasi cepat sebelum flash:

```bash
grep '^/lib/modules/usb_dp_selector.ko:' lib/modules/modules.dep
# harus memuat /lib/modules/mediatek_drm_v1.ko
```

`Loaded N modules` yang kecil (mis. 54 dari 163 di `modules.load`) selalu
berarti init berhenti di modul pertama yang gagal — bukan berarti ramdisk
hanya berisi N modul.

Pada uji historis dengan kernel kustom `6.12.117-...-Rama982`, set modul
stock berhasil boot. Kegagalan yang dibahas di bagian ini ditelusuri ke
dependensi yang hilang dari `modules.dep`. Jangan anggap peringatan CRC/BTF
pada build lain aman; gunakan pasangan GKI yang sesuai dan jalankan
verifikasi di §2.
