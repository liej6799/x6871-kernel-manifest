# Panduan Flash dan Uji X6871

Panduan ini menjelaskan cara membuat image (`vendor_boot`, `vendor_dlkm`, `odm_dlkm`), mem-flash, merollback, dan menguji kernel di perangkat.

Sebelum mulai, baca [panduan build](BUILD.md). Untuk status terbaru 6.18, lihat [STATUS.md](../6.18/STATUS.md).

## Ringkasan

| Versi | Peran | Rujukan status & catatan |
|---|---|---|
| **6.12** (KMI 6) | Baseline GKI resmi `android16-6.12-2026-09_r16` | Pernah boot pada build `v19-kmi6`; status terkini lihat [STATUS.md](../6.18/STATUS.md) |
| **6.18** (`6.18-lts`) | Profil uji & harian lokal | Status uji terkini & MD5 build lihat [STATUS.md](../6.18/STATUS.md); patch kernel `firmware_load` dipasang oleh `setup.sh` pada profil lts |

**Aturan utama:**

- **Jangan mencampur image dari versi kernel berbeda.** Jangan campur 6.12 dengan 6.18, dan jangan campur KMI 5 dengan KMI 6.
- **`dtb` dan `dtbo.img` tetap dari stock.** Panduan ini tidak mengubah atau mem-flash `dtbo.img`.
- **Cadangkan data** dan siapkan set image rollback sebelum flash.

Tiga hal yang menentukan prosedur:

1. **Pembagian modul di X6871:**
   - `vendor_boot` memuat modul first-stage dan recovery. Pada 6.12 ada 222 modul, pada 6.18 ada 221.
   - `vendor_dlkm` dan `odm_dlkm` saat ini memuat 267 modul (210 + 57, termasuk `elliptic-ultrasound.ko`; build referensi `v19-kmi6` memuat 266 = 209 + 57). Modul GKI yang dilindungi tanda tangan tidak disertakan.
2. **Kecocokan modul diukur dari simbol dan CRC, bukan release string.** Build memakai `CONFIG_MODVERSIONS`. Modul tetap bisa dimuat selama simbol dan CRC-nya cocok, meskipun string `vermagic` berbeda. Pakai pasangan image dari generasi KMI yang sama.
3. **Build modul tidak menghasilkan DTB atau DTBO.** DTB diambil dari base recovery (OrangeFox/TWRP), dan `dtbo.img` bawaan perangkat dipakai apa adanya.

## 1. Komposisi artefak

### 6.18-lts — Single `boot.img` (jalur utama)

Profil utama `6.18-lts` mengemas kernel GKI lokal beserta seluruh `539` `.ko`
(termasuk `111` `system_dlkm` bertanda tangan) ke **satu berkas** yang
di-flash hanya ke partisi `boot`, tanpa mengubah `vendor_boot`, `system_dlkm`,
`vendor_dlkm`, maupun `odm_dlkm`. Detail arsitektur ada di
[SINGLE-BOOT-PLAN.md](../6.18/SINGLE-BOOT-PLAN.md).

| Artefak | Sumber | Partisi / catatan |
|---|---|---|
| `boot-single-6.18-lts-rama982.img` | `tools/build-single-boot.sh` (setelah `build.sh user` + `gki`) | Partisi `boot` (`64 MiB`, `ramdisk_size = 0`, ~`21,7 MiB` ruang bebas KernelSU) |

Verifikasi wajib sebelum flash: `tools/verify-kmi-abi.py --kver 6.18 --strict-vermagic --single-boot-dir "$HOME/tmp/single-boot-work/stage/rd/lib/modules"` (**8/8 PASS**) dan `tools/scan-cfi-tracepoints.py` (`0` mismatch). Checksum MD5 build teruji & harian terbaru dirawat di [STATUS.md](../6.18/STATUS.md).

### 6.18-lts — 5-image (legacy / fallback)

Jalur 5-image dipertahankan sebagai *legacy/fallback* (mis. untuk debugging
terpisah atau bringup awal kernel major berikutnya). Buat tiga image modul
X6871 lewat [bagian 2](#2-membuat-image-vendor_boot--dlkm), lalu pasangkan
dengan dua image GKI dari build `./build.sh gki` yang sama karena keduanya
memakai kunci signing sementara.

| Artefak | Sumber | Partisi / catatan |
|---|---|---|
| `boot-lz4.img` | `KVER=6.18 ./build.sh gki` | Partisi `boot` (sepasang dengan `system_dlkm`) |
| `system_dlkm.flatten.erofs.img` | `KVER=6.18 ./build.sh gki` | Partisi `system_dlkm` |
| `vendor_boot.img` | `tools/repack-vendor-boot-latest.sh` | Partisi `vendor_boot` (`dtb` & `bootconfig` stock/base) |
| `vendor_dlkm.img` | `tools/repack-dlkm-latest.sh` | Partisi `vendor_dlkm` |
| `odm_dlkm.img` | `tools/repack-dlkm-latest.sh` | Partisi `odm_dlkm` |

`dtbo.img` tidak termasuk set ini. Tetap gunakan DTBO stock dan jangan
mem-flash-nya. Untuk profil `6.18-lts`, `setup.sh` sudah memasang patch kernel
kompatibilitas `firmware_load`, sehingga system Android 16 tidak perlu diubah.
Kernel 6.18 lain tetap memerlukan [patch policy SELinux](SELINUX-6.18.md).

### 6.12 (KMI 6, baseline)

Pasangkan tiga image modul X6871 dengan dua image GKI resmi Google.

| Artefak | Sumber | Catatan |
|---|---|---|
| `boot-lz4.img` dan `system_dlkm.erofs.img` | [Artefak GKI Google `android16-6.12-2026-09_r16`](https://ci.android.com/builds/submitted/16901051/kernel_aarch64/latest) | Wajib KMI 6 (`6.12.92-android16-6`). Flash ke `boot` dan `system_dlkm`. |
| `vendor_boot.img` | `tools/repack-vendor-boot-latest.sh` | Referensi build uji `v19-kmi6`: 67.108.864 byte, MD5 `91eb249ff001d250fad855c40476f1b5`. 222 modul KMI 6. |
| `vendor_dlkm.img` | EROFS + AVB | 209 modul, MD5 `5f7b6cecb1c44a1ffc3280dd481fbfcf`. |
| `odm_dlkm.img` | EROFS + AVB | 57 modul, MD5 `6ee3cadceb5c4750dbbfe3d0056b6ea8`. |
| `dtbo.img` | Stock | Tidak diubah. |

MD5 di atas adalah referensi dari build uji `v19-kmi6`. Build Anda akan
menghasilkan checksum berbeda.

## 2. Membuat image vendor_boot & DLKM

> **Jalur utama `6.18-lts` (Single `boot.img`):** tidak perlu menjalankan langkah repack `vendor_boot`/DLKM di bawah. Cukup jalankan `tools/build-single-boot.sh` diikuti `tools/verify-kmi-abi.py --kver 6.18 --strict-vermagic --single-boot-dir "$HOME/tmp/single-boot-work/stage/rd/lib/modules"` (lihat [BUILD.md](BUILD.md#profil-uji-618-lts-android17-618-lts-61866-kmi-6-build-gki-lokal)). Bagian ini hanya untuk jalur **5-image legacy** dan baseline **6.12**.

### Yang perlu disiapkan

- Workspace sudah dibangun sesuai [panduan build](BUILD.md).
- Checkout `cfig/Android_boot_image_editor` yang sudah diberi [patch zstd](BUILD.md#setup-patch-zstd-untuk-android_boot_image_editor).
- Base recovery untuk X6871:
  - **6.18:** [`OrangeFox-X6871-k6.18-xos16.3.0.155.img`](https://github.com/transsion-custom-recovery-6-12/twrp-device_infinix_Infinix-X6871/releases/download/fox-16.0-k6.18-20261128/OrangeFox-X6871-k6.18-xos16.3.0.155.img), rilis `fox-16.0-k6.18-20261128`, MD5 `6503f225505f24bb18cd9453ae1abca4`.
  - **6.12:** rilis `k6.12` (`fox-16.0-20261128`) dari repo yang sama.
- Tool di `PATH`: `python3`, `llvm-strip`, `llvm-objcopy`, `readelf`, `depmod`, `modinfo`, `zstd`, `cpio`.

### Menyiapkan packer

1. Taruh base recovery sebagai `vendor_boot.img` di folder packer (`<dir-packer>`).
2. Jalankan `./gradlew unpack` dari folder tersebut.
3. Pastikan `build/unzip_boot/root.1` sudah ada dan dependensi Gradle tersedia untuk `pack --offline`.

### Menjalankan repack

Contoh 6.12 (default):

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

Untuk profil 6.18 default (KMI 5), arahkan `KERNEL_ROOT` ke workspace 6.18 dan
tambahkan `KVER=6.18` pada kedua skrip repack serta `--kver 6.18` pada
verifier. Profil ini hanya pembanding; jangan mencampurnya dengan image
6.18-lts KMI 6 atau 6.12 KMI 6.

#### 6.18-lts dengan `OUT_DIR` khusus

Profil 6.18-lts di [panduan build](BUILD.md#profil-uji-618-lts-android17-618-lts-61866-kmi-6-build-gki-lokal)
memakai `OUT_DIR="$PWD/out_bazel_6.18_lts"`. Skrip repack hanya mencari
`out_bazel` secara default, jadi staging harus diberikan eksplisit. Jalankan
build `user` dan `gki` terlebih dahulu, lalu:

```bash
cd "$HOME/x6871-kernel-manifest"
export KERNEL_ROOT="$HOME/x6871-6.18/ws"
export PACKER="<dir-packer>"
out="$HOME/x6871-out"
work="$out/dlkm-latest-work-6.18-lts"
staging=$(ls -dt "$KERNEL_ROOT"/out_bazel_6.18_lts/*/execroot/_main/bazel-out/*/bin/kernel_device_modules-6.18/mgk_64_k618_customer_modules_install.user/staging/lib/modules/6.18.* 2>/dev/null | head -1)

test -d "$staging" || { echo "staging 6.18-lts tidak ditemukan"; exit 1; }

KVER=6.18 ./tools/repack-vendor-boot-latest.sh \
  --skip-build --staging "$staging" \
  --out "$out/vendor_boot-6.18-lts.img" &&
KVER=6.18 ./tools/repack-dlkm-latest.sh \
  --staging "$staging" --out-dir "$out" --work-dir "$work" &&
./tools/verify-kmi-abi.py --kver 6.18 \
  --ws "$KERNEL_ROOT" \
  --out-dir "$KERNEL_ROOT/out_bazel_6.18_lts" \
  --vb-dir "$PACKER/build/unzip_boot/root.1/lib/modules" \
  --vd-dir "$work/vendor_dlkm/lib/modules" \
  --od-dir "$work/odm_dlkm/lib/modules"
```

Arti opsi yang mudah tertukar:

- `--staging` pada kedua skrip repack harus menunjuk direktori staging
  `lib/modules/6.18.*`, bukan root `out_bazel_6.18_lts/`.
- `--out-dir` pada `repack-dlkm-latest.sh` adalah folder hasil image, bukan
  root output Bazel.
- `--out-dir` pada `verify-kmi-abi.py` adalah root output Bazel. Verifier tidak
  punya opsi `--staging`.

### Catatan penting

- **Gunakan `--work-dir` kosong.** Jika direktori lama belum ditandai oleh skrip DLKM, pakai path baru. Direktori yang sudah ditandai akan dibuat ulang pada repack berikutnya.
- **Lanjut ke flash hanya jika semua langkah lulus.** Verifier harus 8/8 PASS.

## 3. Flash dan rollback

Prosedur ini hanya untuk X6871 dengan bootloader terbuka. Image tidak ditandatangani.

Cadangkan data dan siapkan set rollback sebelum mulai. Jalankan perintah satu per satu. Jika ada perintah yang gagal, **jangan** lanjut ke reboot Android.

### Flash 6.18-lts — Single `boot.img` (jalur utama)

```bash
# Dari bootloader fastboot (1 perintah, tanpa menyentuh vendor_boot / DLKM)
fastboot flash boot boot-single-6.18-lts-rama982.img
fastboot reboot
```

Rollback cukup 1 perintah: `fastboot flash boot <boot-stock.img> && fastboot reboot`.

### Flash 6.18-lts — 5-image (legacy / fallback)

```bash
# 1. Dari bootloader fastboot
fastboot flash boot boot-lz4.img
fastboot flash vendor_boot vendor_boot-6.18-lts.img

# 2. Masuk fastbootd untuk partisi logis
fastboot reboot fastboot
fastboot getvar is-userspace  # harus yes
fastboot flash system_dlkm system_dlkm.flatten.erofs.img
fastboot flash vendor_dlkm vendor_dlkm.img
fastboot flash odm_dlkm odm_dlkm.img

# 3. Boot Android
fastboot reboot
```

Kelima image harus berasal dari satu set build lokal. Jangan campur dengan image
Google CI, profil 6.18 default KMI 5, atau image 6.12.

### Flash 6.12 (GKI resmi + image modul)

```bash
# 1. Dari bootloader fastboot
fastboot flash boot boot-lz4.img
fastboot flash vendor_boot vendor_boot-test.img

# 2. Masuk fastbootd untuk partisi logis
fastboot reboot fastboot
fastboot getvar is-userspace  # harus yes
fastboot flash system_dlkm system_dlkm.erofs.img
fastboot flash vendor_dlkm vendor_dlkm.img
fastboot flash odm_dlkm odm_dlkm.img

# 3. Boot Android
fastboot reboot
```

### Rollback

Ulangi urutan di atas dengan satu set image lengkap.

| Tujuan | Yang di-flash |
|---|---|
| Rollback dari Single `boot.img` ke stock / boot sebelumnya | Hanya partisi `boot` (`fastboot flash boot <boot-stock.img>`) |
| Kembali ke set 5-image lain (KMI 5 atau 6.12 stabil) | Lima image (`boot`, `vendor_boot`, `system_dlkm`, `vendor_dlkm`, `odm_dlkm`) dari **satu** set build yang sama |
| Kembali ke stock dari set 5-image | Lima partisi yang sama, dengan image dari firmware bawaan yang sesuai. `dtbo` tidak diubah. |

## 4. Checklist boot per subsistem

Setelah boot, ambil `dmesg` penuh, lalu cek setiap subsistem. Kriteria lulus ada di kolom terakhir.

| Subsistem | Perintah cek | Lulus jika |
|---|---|---|
| Loader modul | `dmesg \| grep -E 'Unknown symbol\|disagrees about version\|version magic'` | Kosong |
| Storage/UFS | `dmesg \| grep -iE 'ufs\|scsi'`; `ls /dev/block/by-name` | UFS terdeteksi, semua partisi ada, `/data` ter-mount |
| Layar dan AOD | Matikan lalu nyalakan layar, uji AOD. `dmesg \| grep -iE 'lcm_prepare\|panel_doze\|underrun'` | Resume normal, mode 144/120/60/40 Hz dan AOD bersih, 0 underrun |
| Touch dan double-tap | `dmesg \| grep -iE 'goodix\|tran_touch'` | Touch normal. Double-tap memicu `got valid gesture type 0xcc` |
| Pengisian dan USB | Cabut dan colok kabel. `dmesg \| grep -iE 'tran_extcon\|ssusb_set_mode\|online=.*type=\|pullup\|gadget RESET'` | Cabut: role NONE. Colok: `online=1, type=1`, `pullup D+`, `gadget RESET`. ADB dan MTP kembali. |
| Fuel gauge | `dmesg` dari boot sampai pengisian selesai. Cari `X6871 fuelgauged ABI matched` dan `FG_DAEMON_CMD_SET_KERNEL_UISOC` | UI persentase ikut naik. Catat persentase saat `DONE` (`0x07`). Lihat [PRETEST §70](../archive/6.12/PRETEST.md#70-uji-fuel-gauge-mt6375--kmi-7). |
| Audio | `dmesg \| grep -iE 'mt6895-afe\|fs15xx\|snd'`; uji speaker | Card terdaftar, PA aktif, tidak ada timeout IPI |
| Kamera dan video | Foto dan rekam video 1080p, lalu simpan. `dmesg \| grep -iE 'check_codec_id\|venc\|LARB7'` | `check_codec_id ipi id 1 is correct`, `slbc_request 1`, 0 fault `LARB7_PORT24` atau `mva=0x0` |
| OTP kamera | Uji S5KHM6SX dan GC32E1, lalu cek log HAL | Catat operasi kamera dan pemakaian OTP secara terpisah. Kamera normal belum membuktikan HAL tidak memakai fallback. Lihat [PRETEST §69](../archive/6.12/PRETEST.md#69-uji-kamera-dengan-port-otp--kmi-7). |
| Konektivitas | `dmesg \| grep -iE 'wlan\|wmt\|bt'`; `ip link` | `wlan0` ada dan tersambung |
| Sensor dan thermal | `dmesg \| grep -iE 'thermal\|lvts\|sensorhub'` | Tidak ada trip panic |
| RTC dan PMIC | `dmesg \| grep -iE 'mt6685\|rtc\|spmi'` | RTC jalan, tidak ada error SPMI |
| Tombol | `getevent` | Volume dan power berfungsi |
| Sidik jari (FOD) | `ls -l /dev/goodix_fp`; `cat /sys/kernel/tran_fp/vendor_name`; `dmesg \| grep -iE 'tran_fp\|fp key finger\|notify fingerprint'` | `/dev/goodix_fp` ada, `vendor_name=goodix_opt_tee`, sentuh ikon FOD memicu `fp key finger` (key `195`) |
| tkv | `/proc/tkv` | Ada, atau log `refusing to map` (aman) |
| tnek | `/dev/tnek` | Ada |
| LED AW22XXX | `dmesg` untuk `aw22xxx_i2c_probe probe completed successfully!`; cek `/sys/class/leds/aw22xxx*`; coba efek dari UI | Catat probe dan efeknya secara terpisah. Node sysfs saja tidak membuktikan LED menyala. Lihat [PRETEST §71](../archive/6.12/PRETEST.md#71-uji-probe-aw22xxx--kmi-7). |
| Reboot dari TWRP | Reboot dari TWRP ke Android, lalu cek `dmesg \| grep -iE 'lcm_prepare\|panel\|underrun\|dsi'` | Boot normal. Layar tidak setengah hijau/biru dan tidak ada underrun. |
| Stabilitas hang senyap | `uptime -p`; `dmesg \| grep -E 'hang_detect\|HANG_KICK\|Internal error\|WARNING: CPU\|rcu_preempt'` | Tidak hang atau panic selama durasi uji. Catat durasi, build, dan MD5; jangan klaim PASS tanpa durasi. |
| Reboot dan suspend | `reboot`; `echo mem > /sys/power/state` | Tidak hang. Jika hang, ikuti [bagian 6](#kalau-sistem-hang-tanpa-panic). |

### Uji USB cabut-colok

1. Boot dengan USB debugging aktif. Pastikan `adb -d shell true` berhasil dari PC. Flag `-d` memastikan yang diuji adalah USB, bukan Wi-Fi.
2. Cabut sampai port berubah ke NONE, lalu colok lagi. Ulangi minimal tiga kali tanpa `stop/start adbd` atau mengubah mode USB. Setiap siklus harus kembali ke DEVICE, mengeluarkan `pullup D+` dan `gadget RESET`, lalu `adb -d shell true` berhasil.
3. Uji File Transfer (MTP), OTG, dan charger dinding secara terpisah. Mode charge-only tidak boleh mengekspor fungsi data.
4. Jika port DEVICE tetapi PC tidak mengenali perangkat, ambil `dmesg` dan `logcat -b all`. Catat status ini sebelum dan sesudah kegagalan:

   ```sh
   getprop sys.usb.config
   getprop sys.usb.state
   getprop sys.usb.ffs.ready
   cat /config/usb_gadget/g1/UDC
   cat /sys/class/udc/11201000.usb0/state
   ```

   Pesan `new device session without pullup (gadget bound=0)` berarti tidak ada gadget aktif saat replug. Lihat [PRETEST §65](../archive/6.12/PRETEST.md) untuk membedakan dengan kegagalan pullup saat gadget masih terikat.

Untuk 6.18, `tranhalconfig` masih menghasilkan AVC userspace dan `audit_lost`.
Itu isu terbuka, bukan kegagalan baru dari modul kernel. Lihat
[tracker §5.5](../6.18/TRACKER.md#55-tranhalconfig--userspacesepolicy).

## 5. Perbedaan yang wajar terlihat

Hal berikut **bukan** bug:

- **20 modul stock tidak ada di build.** Penyebabnya: 2 driver panel, 3 modul MMC/SD, 7 fork storage/UFS, 4 modul yang butuh `transsion_tranlog`, dan 3 fitur independen (`tkv_recovery`, `tran_rhi`, `tran_expand_key`).
- **Storage memakai stack GKI/MTK**, bukan fork Transsion. `ufs-mediatek-mod.ko` hanya bergantung pada `ufs-mediatek-dbg`, `irq-dbg`, `blocktag`, dan `rpmb`.
- **`modules.load` 165 entri dan `modules.load.recovery` 216 entri (`215` di 6.18 karena `mkp.ko` dihapus).** Entri stock yang modulnya tidak ada dibuang. Modul build-only ditambahkan.
- **`mtk-socinfo.ko` ada dua kali** (di `kernel/` dan `extra/`). Skrip sengaja memilih salinan `kernel/`, karena itu yang sudah terbukti boot.
- **Staging KMI 6 berisi 553 file / 552 nama unik** setelah pemangkasan. Daftar 222 modul `vendor_boot` dikunci oleh `tools/recovery-modules.txt`, bukan dari nama stock.
- **Set runtime 6.18-lts memuat 488 modul** = 221 `vendor_boot` + 210 `vendor_dlkm` (`+1` `elliptic-ultrasound.ko`) + 57 `odm_dlkm`; staging penuh berisi 549 `.ko` pada v5+ (`548` pada pin `c22205f6c5bc` v0–v4; 546 `.ko` pada baseline `r13`). Angka ini berbeda dari build referensi 6.12 (`v19-kmi6`) karena profil dan daftar modulnya berbeda.
- **DTB dari base recovery dan DTBO bawaan** dipakai apa adanya. Jika driver melaporkan properti Device Tree yang tidak dikenal, cek apakah properti itu cocok dengan driver yang dibangun.
- **API hardware baru** di `clk-common`, `tran_ldo`, dan `tran_usb_ctrl`. Pantau probe-nya.

## 6. Kalau boot gagal

Cek satu per satu:

1. Cari simbol yang hilang atau CRC yang beda:

   ```text
   dmesg | grep -iE 'Unknown symbol|disagrees about version of symbol|no symbol version'
   ```

   Pesan `version magic ... should be` saja tidak cukup. Yang dibandingkan hanya bagian ` SMP preempt mod_unload modversions aarch64`, bukan release.
2. Cek kernel yang berjalan dengan `uname -r`. Pastikan `boot.img` dan `system_dlkm.img` berasal dari rilis GKI yang sama dengan modul.
3. Tidak ada `/dev/block/by-name`: UFS tidak terdeteksi. Cek `dmesg | grep -i ufs` dan `phy-mtk-ufs`.
4. Layar mati tapi sistem hidup: cek panel dan DTB. Cari `dmesg | grep -i dsi`.
5. Ambil `pstore` atau `ramoops` (`/sys/fs/pstore`) atau UART untuk melihat panic.
6. Rollback ke image stock sebelum mencoba varian berikutnya.

### Kalau modul gagal dimuat: periksa `modules.dep`

Gejala di `pstore` atau `dmesg`:

```text
init: Loading module /lib/modules/usb_dp_selector.ko with args ''
usb_dp_selector: Unknown symbol mtk_dp_SWInterruptSet (err -2)
init: Failed to insmod '/lib/modules/usb_dp_selector.ko' with args '': No such file or directory
init: Loaded 54 modules from /lib/modules
init: Failed to load kernel modules
init: InitFatalReboot: signal 6
reboot: Restarting system with command 'bootloader'
```

Penyebabnya adalah `modules.dep` yang kurang lengkap. `usb_dp_selector` memakai simbol `mtk_dp_*` dari `mediatek_drm_v1.ko`. Jika dependensi itu hilang, init gagal memuat modul pertama yang bergantung padanya, lalu reboot ke bootloader.

Versi awal skrip membuat `modules.dep` dari `modinfo -F depends`. Field itu berisi nama modul (`mediatek-drm`), bukan nama file (`mediatek_drm_v1.ko`), sehingga dependensi hilang tanpa peringatan. Skrip sekarang memakai `depmod` yang berbasis simbol dan CRC, sama seperti stock. Dependensi naik dari 318 ke 783.

Cek cepat sebelum flash:

```bash
grep '^/lib/modules/usb_dp_selector.ko:' lib/modules/modules.dep
# harus memuat /lib/modules/mediatek_drm_v1.ko
```

`Loaded N modules` yang kecil (misalnya 54 dari 163 di `modules.load`) berarti init berhenti di modul pertama yang gagal. Itu bukan berarti ramdisk hanya berisi N modul.

### Kalau sistem hang tanpa panic

1. **Jangan tekan power lama.** `hang_detect` mengirim kick setiap 3 detik dengan timeout 300 detik. Tunggu minimal 5 menit agar deteksi sempat menulis panic. Reset sebelum timeout tidak menghasilkan dump yang bisa dianalisis.
2. Jika `adb` masih merespons saat layar beku, ambil `dmesg`, `logcat -b all -d`, dan `/proc/<pid>/stack` sebelum reboot. Catat baris `hang_detect HANG_KICK` terakhir.
3. Setelah reboot, segera ambil `/sys/fs/pstore`. Ring buffer `dmesg` cepat tergulir, dan `console-ramoops` hanya menyimpan bagian terakhir. Cek `ro.boot.bootreason`. Nilai `reboot_longkey` berarti reset manual.
4. Cek `/data/vendor/aee_exp` untuk KE baru. Jika kosong, tidak ada dump.
5. Untuk isolasi di 6.18, uji dengan `echo 0 > /sys/kernel/sched_proxy_exec/enable` (root). Ini memisahkan pengaruh fix proxy execution.

Catat setiap hang di [tracker 6.18](../6.18/TRACKER.md#510-stabilitas-hang-senyap-29-november-2026).
