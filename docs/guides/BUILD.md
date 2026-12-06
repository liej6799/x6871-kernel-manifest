# Panduan Build X6871

Panduan ini menjelaskan cara membangun modul kernel X6871 untuk dua jalur:

| Jalur | Peran | Rujukan status uji |
|---|---|---|
| **6.12** (KMI 6) | Baseline awal sebelum pembaruan 6.18 | Status rilis di [README](../../README.md); ringkasan terkini di [STATUS.md](../6.18/STATUS.md) |
| **6.18** (`6.18-lts`) | Pengembangan aktif & profil harian | Status uji terkini dan MD5 build rujukan di [STATUS.md](../6.18/STATUS.md) |

Setelah build selesai, lanjut ke [panduan flash dan uji](FLASH-AND-TEST.md). Status terbaru 6.18 ada di [STATUS.md](../6.18/STATUS.md).

## Sebelum mulai

Yang perlu disiapkan:

- Linux x86-64
- Git dan [Repo](https://gerrit.googlesource.com/git-repo/)
- Ruang disk untuk source kernel GKI dan modul (tidak perlu source Android penuh)

Aturan yang wajib diikuti:

1. **Jangan pakai `/tmp`.** Gunakan `~/tmp` atau `$TMPDIR`.
2. **Pisahkan workspace 6.12 dan 6.18.** Jangan campur keduanya dalam satu folder. Profil 6.18 default (KMI 5) dan 6.18-lts (KMI 6) boleh memakai workspace 6.18 yang sama, tetapi jalankan `repo sync` sesuai manifest aktif dan gunakan `OUT_DIR` terpisah.
3. **Jangan ubah tree GKI** (`kernel-6.12` atau `common`). Penyesuaian dilakukan di modul X6871 atau di manifest.
4. **`dtb` dan `dtbo.img` selalu dari stock.** Build ini tidak menghasilkan DTB atau DTBO perangkat.
5. **Jangan mencampur image dari versi berbeda.** Lihat [aturan flash](FLASH-AND-TEST.md#3-flash-dan-rollback).

Lokasi workspace yang dipakai di panduan ini:

| Workspace | Lokasi |
|---|---|
| 6.12 | `~/x6871-kernel` |
| 6.18 | `~/x6871-6.18/ws` |
| Manifest | `~/x6871-kernel-manifest` |

Jika `../vendor/mediatek` sudah dipakai workspace lain, buat checkout baru di folder induk yang berbeda (misalnya `~/x6871-build/kernel`). `setup.sh` tidak akan menimpa link workspace lain. Atur `KERNEL_ROOT` saat repack.

## Unduhan referensi

File berikut dipakai untuk porting, pembanding, dan membuat image. Jangan commit file ini ke repo.

| Sumber | Untuk apa | Catatan |
|---|---|---|
| [Repo modul OPPO Reno12 (MT6896)](https://github.com/oppo-source/android_kernel_modules_oppo_mt6896/tree/oppo/mt6896_b_16.0_reno12), branch `oppo/mt6896_b_16.0_reno12` | Donor driver dan media 6.12 | Modul donor sudah ada di repo modul vendor. Tidak perlu clone terpisah untuk build. |
| [Kernel OnePlus Ace (MT6895, 5.10)](https://github.com/OnePlusOSS/android_kernel_5.10_oneplus_mt6895/tree/oneplus/mt6895_v_15.0.0_ace), branch `oneplus/mt6895_v_15.0.0_ace` | Donor driver Pixelworks Iris5 (`iris_*.c/.h`) & referensi hook DRM v1 | 34 file `iris_*.c/.h` sudah di-vendor di `mediatek_v2/v1/` (commit `2b880e61`); hanya referensi porting (CMD-mode), bukan acuan perilaku stock X6871. |
| [Tarball MT6897 Infinix](https://d1wd32b69guoqm.cloudfront.net/opensource/android15_kernel_modules_and_devicetree_mt6897.tar.gz) dari [Infinix Open Source Center](https://opensource.dev.infinixmobility.com/) | Donor driver Transsion 6.1 | Hanya referensi porting, bukan dasar build. |
| [Dump firmware stock X6871](https://gitlab.com/rama-firmware-dumps/infinix/Infinix-X6871), branch `X6871-16.3.0.155SP20(OP008PF001AZ)` | Image bawaan, modul `.ko` stock, DTB/DTBO stock | Untuk rollback, pakai firmware bawaan yang sesuai dengan perangkat dan versi yang dipakai sebelumnya. |
| [OrangeFox X6871 k6.18](https://github.com/transsion-custom-recovery-6-12/twrp-device_infinix_Infinix-X6871/releases/download/fox-16.0-k6.18-20261128/OrangeFox-X6871-k6.18-xos16.3.0.155.img) | Base `vendor_boot` untuk 6.18 | Rilis `fox-16.0-k6.18-20261128`, 64 MiB. SHA-256 `3d194830507f4d350caf99f2181aaf4a303dff13271c0082cda67670e6edaa8c`, MD5 `6503f225505f24bb18cd9453ae1abca4`. Sudah berisi `permissive kernel;` untuk TWRP; Android tetap membutuhkan [patch SELinux](SELINUX-6.18.md). |

Untuk 6.12, gunakan rilis `k6.12` (`fox-16.0-20261128`) dari repo yang sama sebagai base recovery.

## Build

### Build 6.12 (stabil)

```bash
git clone https://github.com/ramabondanp/x6871-kernel-manifest ~/x6871-kernel-manifest

mkdir -p ~/x6871-kernel
cd ~/x6871-kernel
repo init -u https://android.googlesource.com/kernel/manifest \
  -b common-android16-6.12-2026-09
mkdir -p .repo/local_manifests
cp ~/x6871-kernel-manifest/local_manifest.xml .repo/local_manifests/x6871.xml
repo sync

~/x6871-kernel-manifest/setup.sh
~/x6871-kernel-manifest/build.sh user
```

Hasil modul ada di folder ini, relatif terhadap `~/x6871-kernel`:

```text
out_bazel/*/execroot/_main/bazel-out/k8-fastbuild/bin/kernel_device_modules-6.12/mgk_64_k612_customer_modules_install.user/
```

### Build 6.18 (profil default)

Profil default memakai tag GKI resmi `android17-6.18-2026-09_r13` (`6.18.32`, KMI 5). Gunakan workspace terpisah dari 6.12:

```bash
mkdir -p ~/x6871-6.18/ws && cd ~/x6871-6.18/ws
repo init -u https://android.googlesource.com/kernel/manifest \
  -b common-android17-6.18-2026-09 --depth=1
mkdir -p .repo/local_manifests
cp ~/x6871-kernel-manifest/local_manifest-6.18.xml .repo/local_manifests/x6871-6.18.xml
repo sync -j16

KVER=6.18 ~/x6871-kernel-manifest/setup.sh
KVER=6.18 ~/x6871-kernel-manifest/build.sh user
```

Profil ini hanya sebagai pembanding. Untuk uji harian, pakai profil `6.18-lts` di bawah.

Untuk build 6.18 default dengan output terpisah:

```bash
cd "$HOME/x6871-6.18/ws"
KVER=6.18 OUT_DIR="$PWD/out_bazel_6.18" \
  "$HOME/x6871-kernel-manifest/build.sh" user
```

Cek hasil build 6.18 dengan perintah di [STATUS.md](../6.18/STATUS.md#perintah-kerja).

### Profil uji `6.18-lts` (`android17-6.18-lts`, `6.18.66`, KMI 6, build GKI lokal)

Profil ini dipakai maintainer untuk uji harian. Ada dua manifest untuk 6.18:

| Manifest | Kernel | KMI | Peran |
|---|---|---|---|
| `local_manifest-6.18-lts.xml` | `6.18.66` | 6 | **Profil uji** (build GKI lokal terbaru) |
| `local_manifest-6.18.xml` | `6.18.32` | 5 | Pembanding (tag `android17-6.18-2026-09_r13`) |

Profil `6.18-lts` mem-pin `kernel/common` ke `8822b8a9b90c56af2a57c7e08510a3463c33ac06` (`android17-6.18-lts`). Ini adalah GKI yang di-build sendiri, bukan GKI resmi Google.

Lanjutkan dari workspace 6.18 default di atas. Overlay LTS membutuhkan
`local_manifest-6.18.xml`; menyalin overlay ini ke workspace kosong tidak cukup.
Setiap kali berganti profil 6.18, jalankan `repo sync` dan jangan memakai output
build dari KMI lain. Untuk kembali ke profil default, hapus atau rename
`zz-x6871-6.18-lts.xml` sebelum `repo sync`.

Langkah build:

```bash
cd "$HOME/x6871-6.18/ws"
manifest="$HOME/x6871-kernel-manifest"
cp "$manifest/local_manifest-6.18-lts.xml" .repo/local_manifests/zz-x6871-6.18-lts.xml
repo sync -j16
KVER=6.18 "$manifest/setup.sh"

# Build staging penuh (549 .ko / 548 unik pada v5+; 488 modul masuk set runtime)
KVER=6.18 OUT_DIR="$PWD/out_bazel_6.18_lts" "$manifest/build.sh" user
# Build GKI lokal
KVER=6.18 OUT_DIR="$PWD/out_bazel_6.18_lts" "$manifest/build.sh" gki

# Jalur utama: kemas single boot.img (64 MiB) & verifikasi 8/8 mandiri
"$manifest/tools/build-single-boot.sh" \
  --out "$HOME/x6871-out/boot-single-6.18-lts-rama982.img"
"$manifest/tools/verify-kmi-abi.py" --kver 6.18 --strict-vermagic \
  --ws "$PWD" --out-dir "$PWD/out_bazel_6.18_lts" \
  --single-boot-dir "$HOME/tmp/single-boot-work/stage/rd/lib/modules"
```

Hal yang wajib diperhatikan:

- **Jalur utama adalah Single `boot.img`.** `tools/build-single-boot.sh` mengemas kernel + `539` `.ko` (termasuk `111` `system_dlkm` bertanda tangan Kleaf) ke satu berkas `boot-single-6.18-lts-rama982.img` (`64 MiB`) dan diverifikasi mandiri lewat `verify-kmi-abi.py --single-boot-dir` (**8/8 PASS**), tanpa perlu `Android_boot_image_editor` maupun repack DLKM. Detail arsitektur ada di [SINGLE-BOOT-PLAN.md](../6.18/SINGLE-BOOT-PLAN.md).
- **Jalur 5-image (legacy/fallback).** Jika tetap ingin memakai 5 image terpisah, `boot-lz4.img` dan `system_dlkm.flatten.erofs.img` dari `./build.sh gki` memakai kunci signing sementara dan harus berasal dari satu set build yang sama; jangan dicampur dengan KMI 5. Lihat [Repack 5-image (legacy)](#repack-image-5-image-legacy--fallback) dan [FLASH-AND-TEST §2](FLASH-AND-TEST.md#2-membuat-image-vendor_boot--dlkm).
- **Patch sementara.** `setup.sh` menerapkan satu patch SHA-gated hanya pada pin `8822b8a9b90c`:
  - `patches/common-6.18-selinux-firmware-load-compat.patch`: melewati pemeriksaan SELinux `firmware_load` untuk pembacaan firmware kernel, sehingga policy Android 16/17 yang menolak akses kernel tidak memblokir firmware. Detail dan catatan keamanan ada di [SELINUX-6.18.md](SELINUX-6.18.md). *(Fix `blk_finish_plug()` sudah masuk upstream `6.18.66` melalui `b459d8fc7a59e`, sehingga patch `blk_plug_invalidate_ts` lama tidak lagi diperlukan.)*
- **Status uji & MD5 build rujukan.** Status uji terkini `6.18-lts` (termasuk status fix panel, tindak lanjut stabilitas di [TRACKER §5.10](../6.18/TRACKER.md#510-stabilitas-hang-senyap-29-november-2026), dan MD5 build terbaru) dirawat terpusat di [STATUS.md](../6.18/STATUS.md).
- **Opsional:** `patches/kleaf-localversion-suffix.patch` menambah env `LOCALVERSION_SUFFIX`. Tanpa env ini, tidak ada efek.

## Repack image (5-image, legacy / fallback)

> **Catatan:** untuk pemakaian harian `6.18-lts`, gunakan jalur utama **Single `boot.img`** (`tools/build-single-boot.sh` di atas) yang tidak membutuhkan `Android_boot_image_editor` maupun repack DLKM. Bagian repack 5-image di bawah dipertahankan sebagai **legacy/fallback** untuk baseline `6.12`, GKI resmi Google, dan bringup awal kernel major berikutnya (`android18-7.3`).

Repack menghasilkan tiga image partisi (`vendor_boot`, `vendor_dlkm`, `odm_dlkm`) untuk alur 5-image. Langkah lengkapnya ada di [FLASH-AND-TEST §2](FLASH-AND-TEST.md#2-membuat-image-vendor_boot--dlkm). Bagian ini menjelaskan apa yang dilakukan skrip.

### Repack vendor_boot (WAJIB dari build terbaru)

Gunakan `tools/repack-vendor-boot-latest.sh`. Skrip ini:

1. Menjalankan build Bazel di [Perintah build](#perintah-build).
2. Mengambil staging dari hasil build tersebut.
3. Menyalin 222 modul dari `tools/recovery-modules.txt` (221 untuk 6.18 di `tools/recovery-modules-6.18.txt`).
4. Menghapus debug info dan meregenerasi `modules.dep`, `modules.alias`, dan `modules.softdep`.
5. Mengemas image dengan `Android_boot_image_editor`.
6. Membongkar hasilnya dan **gagal** jika ada `.ko` yang berbeda dari staging.

Modul tidak pernah disalin dari image lama. Info commit dan MD5 ditulis ke `<out>.buildinfo`.

Jika build memakai `OUT_DIR` khusus, skrip tidak menemukan staging otomatis. Jalankan dengan `--skip-build --staging <direktori-staging>`; contoh lengkap ada di [FLASH-AND-TEST §2](FLASH-AND-TEST.md#2-membuat-image-vendor_boot--dlkm).

Untuk menambah atau mengurangi modul recovery, ubah sekaligus `tools/recovery-modules*.txt`, `tools/modules.load*`, dan `tools/modules.load.recovery*`.

#### Setup patch zstd untuk Android_boot_image_editor

Recovery OrangeFox/TWRP memakai ramdisk **zstd**, bukan lz4. Versi `cfig/Android_boot_image_editor` (commit `f692aff`) belum mendukungnya dan gagal dengan pesan `ramdisk is in unknown format`.

Terapkan patch dari repo ini:

```bash
git apply "$HOME/x6871-kernel-manifest/patches/abie-zstd-ramdisk.patch"
```

Patch ini menambah:

- Deteksi dan kompresi zstd di `ZipHelper.kt`.
- Cabang zstd di `Common.kt` untuk unpack dan pack ramdisk.
- Perbaikan ramdisk kosong di `AndroidCpio.kt` (ramdisk `emptyrecovery` 60 byte).

Gradle membutuhkan **JDK penuh** (memiliki `javac`). Jika Java default sistem hanya JRE (mis. `java-21-openjdk-amd64` tanpa `javac`), arahkan `gradle.properties` di folder packer ke JDK yang terpasang, misalnya `org.gradle.java.home=/usr/lib/jvm/java-17-openjdk-amd64`, agar `./gradlew unpack` dan `./gradlew pack --offline` berjalan tanpa `JAVA_HOME` manual.

### Repack DLKM dan verifikasi KMI/ABI

Untuk `vendor_dlkm` dan `odm_dlkm`, skrip memverifikasi AVB hashtree. Skrip DLKM menaruh hasil di `${OUT_DIR:-$(dirname "$KERNEL_ROOT")/out}`. Verifier mencari `out/*-work` di direktori induk workspace secara otomatis; jika `--work-dir` berada di tempat lain, berikan `--vd-dir` dan `--od-dir` eksplisit ke hasil repack.

Secara default, verifier memeriksa generasi KMI, page size, dan flag `vermagic`. Ini sesuai dengan kompatibilitas runtime GKI. Gunakan `--strict-vermagic` jika ingin string `vermagic` harus persis sama.

#### Checklist upgrade GKI

Ikuti langkah ini setiap kali GKI dinaikkan:

1. Cocokkan tag atau SHA `kernel/common` dengan `manifest_<build-id>.xml` dan banner `boot-lz4.img` CI. Periksa `CLANG_VERSION`, `RUSTC_VERSION`, dan `KMI_GENERATION` di `build.config.constants`.
2. Checkout GKI murni (tanpa edit) di `ws/kernel-6.12` atau `ws/common`. Audit `modules.bzl`, header yang dipakai DDK, dan `gki/aarch64/abi.stg.allowed_breaks`. Jika rule Kleaf belum mendukung target GKI, perbaiki rule di `build/kernel`, bukan di GKI.
3. Build target `mgk_64_k6<minor>_customer_modules_install.user` (`mgk_64_k612` untuk 6.12, `mgk_64_k618` untuk 6.18) dengan kedua fragment X6871. Pakai `OUT_DIR` terpisah dari KMI sebelumnya.
4. Repack dengan `./tools/repack-vendor-boot-latest.sh --skip-build --staging <staging-modul>` dan `./tools/repack-dlkm-latest.sh --staging <staging-modul>`. Jika build memakai `OUT_DIR` khusus, staging tidak ditemukan otomatis; arahkan `--staging` ke direktori `lib/modules/<versi>`. Opsi `--out-dir` pada skrip DLKM adalah folder hasil image, bukan root Bazel.
5. Jalankan verifier dengan `--kver <versi>`, `--ws <workspace>`, `--out-dir <root-output-bazel>`, serta `--vb-dir`/`--vd-dir`/`--od-dir` ke hasil repack. Semua pemeriksaan harus lulus. CRC ekspor harus cocok dengan `vmlinux.symvers`, `Module.symvers`, dan `system_dlkm` dari set GKI yang sama maupun `abi.stg` GKI.
6. Setelah lulus, pin tag atau SHA yang sama di manifest profil: `local_manifest.xml`, `local_manifest-6.18.xml`, atau `local_manifest-6.18-lts.xml`. Untuk 6.12 dan 6.18 default, pasangkan ketiga image modul dengan `boot-lz4.img` dan `system_dlkm.erofs.img` dari CI yang sama. Untuk 6.18-lts, gunakan `boot-lz4.img` dan `system_dlkm.flatten.erofs.img` dari build GKI lokal yang sama.

## Konfigurasi

### Konfigurasi X6871

Konfigurasi memakai dua fragment:

1. `entry_level_legacy.config` untuk modul legacy MT6895.
2. `X6871.config` untuk fitur perangkat, diterapkan setelahnya.

Opsi baru dideklarasikan di `kernel/configs/Kconfig.x6871` dan dibaca lewat `Kconfig.ext`. Tree GKI tidak diubah.

Ringkasan override dari audit 106 commit modul perangkat:

| Area | Hasil di build X6871 |
|---|---|
| Pengisian dan USB | `TC_CLASS_SUPPORT=m`, `TC_CHARGER=m` |
| Audio | `SND_SOC_FS1599=m`, `USB_SWITCH_ET7480=y` |
| Touch dan sidik jari | `TOUCHSCREEN_GOODIX_BRL_SPI`, `TRAN_FP_DRV_MODE_SPI`, `TRAN_HBM_NOTIFY_FINGERPRINT` aktif. Cabang SPI lama dihapus. |
| Display | `PXLW_IRIS` memilih source Iris. `TRANSSION_DOZE_BRIGHTNESS_SUPPORT` mengaktifkan doze brightness. |
| Senter | `TRAN_FLASHLIGHT_TELE_SUPPORT=y`. Dua opsi `MTK_FLASHLIGHT_PT*` dimatikan agar sama dengan stock. |
| LED | `CONFIG_TC_LEDS_CLASS` dihapus karena tidak dipakai source. |

Untuk port berikutnya:

- Deklarasikan opsi baru di Kconfig modul, lalu atur nilainya di `X6871.config`.
- Jangan pakai `-DCONFIG_*` di Bazel atau `#define`/`#undef` di C.
- Pakai `=m` untuk implementasi modular dan `IS_ENABLED()` jika kode harus aktif untuk `y` maupun `m`.
- Setelah pindah versi, cek `.config` akhir. Kconfig bisa membuang opsi jika dependensinya tidak terpenuhi.

Validasi 6.12 (`user`, KMI 6, build `v19-kmi6`): 553 file staging, 419 file flat; 488 modul di tiga image lulus 8 pemeriksaan `verify-kmi-abi.py`. Profil 6.18 memakai angka berbeda: staging 549 `.ko` pada v5+ (`548` pada pin `6.18-lts` awal `c22205f6c5bc`; 546 `.ko` pada baseline `r13`), dengan 488 modul runtime (`221` + `210` + `57`, termasuk `elliptic-ultrasound.ko`). Status per profil KMI 5/KMI 6 ada di [STATUS.md](../6.18/STATUS.md).

### Build baseline MTK generik (tidak lagi didukung)

Repo ini hanya membangun target **X6871** lewat allowlist
`kernel_device_modules-<KVER>/kernel/kleaf/x6871_modules.bzl`. Baseline MTK
generik (`mtk-base-latest`, `OVERLAYS=""`, atau `PLATFORM` untuk SoC lain)
**tidak lagi dibangun, diuji, maupun didukung**; hasilnya bukan bagian rilis
dan tidak boleh dipakai untuk menilai regresi X6871. Langkah baseline lama
sengaja tidak lagi didokumentasikan di sini.

## Status ringkas 6.12

| Item | Nilai |
|---|---|
| GKI | AOSP murni `android16-6.12-2026-09_r16` (`6.12.92`, **KMI 6**, tanpa patch) |
| `.ko` flat customer install | 419 (dipangkas ke 413 target X6871 lewat `kernel/kleaf/x6871_modules.bzl`) |
| `.ko` di staging | 553 file / 552 nama unik |
| Modul stock di firmware | 237 (`vendor_boot`) dan 288 (`vendor_dlkm` + `odm_dlkm`) |
| Nama stock `vendor_boot` yang tidak ada di build | 20 |
| Modul recovery `vendor_boot` | 222 |
| Modul DLKM | 266 pada build `v19-kmi6` (209 `vendor_dlkm` + 57 `odm_dlkm`); daftar `tools/dlkm/` saat ini 267 (210 + 57, ditambah `elliptic-ultrasound.ko`) |
| Target build | `//kernel_device_modules-6.12:mgk_64_k612_customer_modules_install.user` |
| Build terakhir | Sukses, 2026-11-22 |
| Runtime (`v19-kmi6`) | Lulus boot di GKI resmi KMI 6 sebelum penyamaan commit; status terkini lihat [STATUS.md](../6.18/STATUS.md) |

Klaim "dibangun dari source" berlaku untuk 488 modul `.ko` di tiga image rilis X6871, bukan seluruh isi image. Tidak ada `.ko` stock yang disalin. Image GKI Google dipakai tanpa modifikasi.

Source resmi X6871 tidak dipublikasikan. Port ini memakai tree modul Motorola `W1VO36.88-36-7` sebagai basis, mengadaptasi driver dari donor, dan merekonstruksi bagian yang belum ada lewat reverse engineering modul `.ko` stock.

## Lampiran: perintah build

### Perintah build

Perintah Bazel lengkap untuk 6.12 yang dipanggil `build.sh`. Pakai ini jika ingin menjalankan Bazel langsung:

```bash
cd ~/x6871-kernel
TMPDIR=~/tmp BAZEL_DO_NOT_DETECT_CPP_TOOLCHAIN=1 \
./tools/bazel --output_user_root="$PWD/out_bazel" build --config=stamp \
  --repo_manifest="$PWD/kernel_device_modules-6.12/fake_manifest.xml" \
  --experimental_writable_outputs --allow_ddk_unsafe_headers=1 \
  --user_ddk_unsafe_headers=//kernel_device_modules-6.12:mtk_use_gki_unsafe_headers \
  --repo_env=KERNEL_VERSION=kernel-6.12 --repo_env=KERNEL_BUILD_VARIANT=user \
  --repo_env=DEFCONFIG_OVERLAYS="entry_level_legacy.config X6871.config" \
  --repo_env=SUPPORT_PLATFORM=mt6895 --repo_env=SOURCE_DATE_EPOCH=0 \
  --//build/bazel_mgk_rules:kernel_version=6.12 \
  "//kernel_device_modules-6.12:mgk_64_k612_customer_modules_install.user"
```

## Lampiran: jebakan build

- `--user_ddk_unsafe_headers=...mtk_use_gki_unsafe_headers` **wajib**. Tanpa itu, puluhan header hilang.
- Target ABI `user_customer_abi` tidak bisa lulus (328 simbol duplikat dari driver multi-varian). Referensi MTK dan Samsung juga tidak menjalankannya.
- Label `//kernel_device_modules-{}` **wajib** diikuti `.format(kernel_version)`.
- Komentar Bazel memakai `#`, bukan `/* */`.
- `ko_deps` harus memuat **setiap** penyedia simbol yang diimpor. Jika tidak, `modpost` gagal dengan `"<sym>" undefined!`.
- Ekstraksi `tar` gzip satu inti bisa macet lebih dari 3 menit. Gunakan `pigz -dc file.tar.gz | tar -x -C dir`.
- **Jangan salin `.ko` dari image lama** sebagai baseline repack. Ini pernah membuat `usb-replug` memuat driver panel versi lama. Selalu pakai `tools/repack-vendor-boot-latest.sh`.

## Lampiran: resep verifikasi modul

Bandingkan modul hasil build dengan modul stock:

```bash
B="/path/ke/dir-modul-staging"
F="/path/ke/dir-modul-stock"
M="nama_modul"
# ekspor
diff <(readelf -sW "$B/$M.ko" | awk '$4=="FUNC"&&$7!="UND"&&$5=="GLOBAL"&&$8!=""{print $8}' | sort -u) \
     <(readelf -sW "$F/$M.ko" | awk '$4=="FUNC"&&$7!="UND"&&$5=="GLOBAL"&&$8!=""{print $8}' | sort -u)
# impor
diff <(readelf -sW "$B/$M.ko" | awk '$7=="UND"{print $8}' | sort -u) \
     <(readelf -sW "$F/$M.ko" | awk '$7=="UND"{print $8}' | sort -u)
# alias DT
diff <(strings -a "$B/$M.ko" | grep '^alias=' | sort) \
     <(strings -a "$F/$M.ko" | grep '^alias=' | sort)
```

Catatan saat membandingkan:

- Nama file tidak cukup. Cocokkan lewat simbol dan isi `.ko`.
- "Tidak ada `<nama>.c`" tidak berarti tidak ada source. Modul gabungan terdaftar di `Makefile` sebagai `<module>-objs`.
- `LOCAL FUNC` hanya menunjukkan inlining.
- Layout struct diukur dari `.ko`, bukan dari header saja. Tambahkan `_Static_assert` agar build gagal jika offset bergeser.
- Build hijau belum tentu berarti isi benar. Perbedaan simbol dan relokasi perlu dicek.
