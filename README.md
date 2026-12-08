# Kernel Infinix GT 20 Pro (X6871) — Port Linux 6.12 & 6.18 Tidak Resmi

Repo ini berisi manifest dan skrip untuk membangun **kernel Linux** untuk Infinix GT 20 Pro (X6871, MediaTek MT6895). Repo ini **bukan** untuk membangun ROM Android (`system.img`, `vendor.img`, dan sejenisnya).

Hasil build dipasang di atas firmware bawaan X6871. `dtb` dan `dtbo.img` tetap memakai bawaan perangkat.

Ini port tidak resmi. Driver diadaptasi dari source donor, dan sebagian bagian yang tidak dipublikasikan direkonstruksi dari modul `.ko` bawaan X6871. Kernel dasarnya adalah GKI dari AOSP: image resmi Google untuk 6.12, dan build GKI lokal untuk 6.18-lts.

## Pilih versi

| Versi | Status | Catatan |
|---|---|---|
| **6.18** (KMI 6, profil `6.18-lts`) | **Pemakaian harian** (pengalaman pengguna) | Cukup stabil, dengan catatan hang di bawah |
| **6.12** (KMI 6) | **Belum diuji ulang** | Commit sudah disamakan dengan 6.18, tetapi belum dibangun dan diuji ulang |

Jika Anda ingin kernel yang paling banyak diuji di perangkat, pakai **6.18-lts**. Jika ingin kernel dasar yang sudah lama dipakai, pakai **6.12** dan siap melakukan pengujian sendiri.

## Yang sudah teruji

**6.18-lts** sudah boot ke Android dan TWRP, dan dipakai sebagai perangkat harian oleh maintainer. Fitur yang sudah berfungsi:

- TWRP (sentuh dan getar), Wi-Fi, Bluetooth, audio
- Kamera foto dan rekam video 1080p, baca OTP/OIS kamera
- Pemutaran video H.264, VP8, VP9, dan AV1
- Sensor suhu, layar sentuh, SensorHub (kompensasi ALS OLED dan Elliptic Proximity)

**6.12** pernah boot ke Android dan TWRP dengan GKI resmi `android16-6.12-2026-09_r16` (`6.12.92`) pada build sebelum penyamaan commit. Fitur yang tercatat berfungsi pada build tersebut:

- Layar hingga 144 Hz dan Always-On Display (AOD)
- GPU, Wi-Fi, audio speaker dan earpiece
- Kamera foto dan video, senter, getar
- Ketuk dua kali untuk membangunkan layar
- Sidik jari di layar, pengisian daya cepat

Angka dan rincian lengkapnya ada di [riwayat pengujian](docs/archive/6.12/HANDOFF-HISTORY.md#hasil-uji-perangkat-sebelum-migrasi-kmi-5). Hasil itu belum berlaku untuk commit 6.12 yang sekarang.

## Yang perlu diketahui sebelum memakai 6.18

- **SELinux `firmware_load`:** profil `6.18-lts` memasang patch kompatibilitas kernel lewat `setup.sh`, jadi system Android 16 tidak perlu diubah. Catatan keamanan dan patch policy ada di [panduan SELinux](docs/guides/SELINUX-6.18.md).
- **Catatan stabilitas:** pernah terjadi hang tanpa panic pada build uji 29 November 2026 ([tracker](docs/6.18/TRACKER.md#510-stabilitas-hang-senyap-29-november-2026)); perbaikan scheduler sudah diterapkan dan sejak itu belum hang lagi.
- **Status uji terkini & keterbatasan:** daftar fitur teruji, item yang masih memerlukan verifikasi lanjutan atau catatan durasi, serta MD5 build rujukan dirawat di [status 6.18](docs/6.18/STATUS.md).

## Persiapan build

Anda memerlukan:

- Linux x86-64
- Git dan [Repo](https://gerrit.googlesource.com/git-repo/)
- Ruang disk yang cukup untuk source kernel GKI dan modul kernel (tidak perlu source Android penuh)

Build yang didukung hanya target **X6871** (`kernel/kleaf/x6871_modules.bzl`).
Baseline MediaTek generik (`mtk-base-latest`, `OVERLAYS=""`, atau `PLATFORM`
SoC lain) tidak lagi dibangun atau didukung.

## Build 6.12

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

Modul hasil build ada di folder ini, relatif terhadap `~/x6871-kernel`:

```text
out_bazel/*/execroot/_main/bazel-out/k8-fastbuild/bin/kernel_device_modules-6.12/mgk_64_k612_customer_modules_install.user/
```

Untuk detail konfigurasi, lihat [konfigurasi X6871](docs/guides/BUILD.md#konfigurasi-x6871).

## Build 6.18

Gunakan workspace terpisah dari 6.12. Ada dua profil:

| Profil | Manifest | Kernel | KMI | Catatan |
|---|---|---|---|---|
| `6.18-lts` (Single `boot.img`) | `local_manifest-6.18-lts.xml` | `6.18.66` | 6 | **Jalur utama** (1 file `boot-single-6.18-lts-rama982.img`) |
| `6.18-lts` (5-image) | `local_manifest-6.18-lts.xml` | `6.18.66` | 6 | Legacy / fallback |
| Default (`r13`) | `local_manifest-6.18.xml` | `6.18.32` | 5 | Pembanding |

Untuk jalur utama **`6.18-lts` Single `boot.img`**, ikuti [langkah di BUILD.md](docs/guides/BUILD.md#profil-uji-618-lts-android17-618-lts-61866-kmi-6-build-gki-lokal) (`build.sh user` → `build.sh gki` → `tools/build-single-boot.sh`). Detail arsitektur ada di [SINGLE-BOOT-PLAN.md](docs/6.18/SINGLE-BOOT-PLAN.md) dan perintah verifikasi ada di [status 6.18](docs/6.18/STATUS.md#perintah-kerja).

Untuk profil pembanding default (`r13`):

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

## Build Droidspaces melalui GitHub Actions

Jalankan workflow [Build X6871 Droidspaces boot](.github/workflows/droidspaces-boot.yml).
Workflow membangun kernel dan modul X6871 6.18 LTS dengan dukungan namespace
PID/IPC untuk Droidspaces. Unduh artefak hasil run yang berhasil untuk
mendapatkan `boot.img`, SHA-256, konfigurasi, dan revisi sumber.
Image memakai modul yang dibangun bersama kernel Droidspaces. Verifikasi
memeriksa kecocokan modul dengan kernel tersebut dan melaporkan selisih CRC
terhadap ABI GKI resmi. Gunakan modul yang disertakan dalam image ini.

Droidspaces tetap memerlukan akses root. Kompatibilitas boot dan perangkat
keras pada firmware SP22 perlu diuji pada perangkat.

## Sebelum flash

- **Jalur utama `6.18-lts` (Single `boot.img`):** cukup flash satu file `boot-single-6.18-lts-rama982.img` ke partisi `boot` (`fastboot flash boot ...`) tanpa mengubah `vendor_boot`, `system_dlkm`, `vendor_dlkm`, maupun `odm_dlkm`. Rollback cukup 1 perintah ke `boot.img` stock.
- **Jalur 5-image (legacy / `6.12`):** mengemas `vendor_boot`, `vendor_dlkm`, dan `odm_dlkm` lewat [panduan membuat image](docs/guides/FLASH-AND-TEST.md#2-membuat-image-vendor_boot--dlkm).

**Aturan penting:**

- **Jangan campur versi.** Jangan mencampur image dari 6.12 dengan 6.18, atau dari KMI 5 dengan KMI 6.
- **6.18 (`6.18-lts`, jalur utama):** flash `boot-single-6.18-lts-rama982.img` ke partisi `boot` (jika memakai jalur 5-image legacy, flash kelima image dari satu set build lokal yang sama).
- **6.12:** gunakan `boot-lz4.img` dan `system_dlkm.erofs.img` dari [artefak GKI resmi Google `android16-6.12-2026-09_r16`](https://ci.android.com/builds/submitted/16901051/kernel_aarch64/latest).
- **`dtb` dan `dtbo.img`:** tetap pakai bawaan perangkat, jangan diganti.
- **Cadangkan data** dan siapkan image bawaan untuk rollback sebelum flash. Lihat [komposisi image dan checksum](docs/guides/FLASH-AND-TEST.md#1-komposisi-artefak) serta [panduan flash dan rollback](docs/guides/FLASH-AND-TEST.md#3-flash-dan-rollback).

## Dokumentasi lanjutan

- **Build dan repack:** [panduan build](docs/guides/BUILD.md) dan [unduhan referensi](docs/guides/BUILD.md#unduhan-referensi). Build yang didukung hanya target X6871; baseline MediaTek generik tidak lagi dibangun.
- **Flash dan uji boot:** [prosedur flash, rollback, dan checklist](docs/guides/FLASH-AND-TEST.md).
- **Hardware dan DTBO:** [pemetaan hardware](docs/hardware/DEVICES.md) dan [overlay X6871](docs/hardware/DEVICES-OVERLAY.md).
- **Status 6.18:** [status](docs/6.18/STATUS.md), [single `boot.img`](docs/6.18/SINGLE-BOOT-PLAN.md), [tracker isu](docs/6.18/TRACKER.md), [audit API](docs/6.18/API-AUDIT.md), dan [patch SELinux](docs/guides/SELINUX-6.18.md).
- **Indeks dan arsip:** [peta dokumentasi](docs/README.md).

## Kredit dan lisensi

Port ini memakai:

- GKI dari [AOSP](https://android.googlesource.com/kernel/common)
- Basis MediaTek dari [Motorola](https://github.com/MotorolaMobilityLLC/kernel-kernel_device_modules-6.12)
- Modul tambahan dari [OPPO Reno12 (MT6896)](https://github.com/oppo-source/android_kernel_modules_oppo_mt6896/tree/oppo/mt6896_b_16.0_reno12)
- Driver Transsion dari [Infinix Open Source Center](https://opensource.dev.infinixmobility.com/)

Kode port ada di repo [modul perangkat](https://github.com/ramabondanp/alps-kernel_device_modules) dan [modul vendor](https://github.com/ramabondanp/alps-vendor_mediatek_kernel_modules). Branch `x6871-android16-6.12` berisi port 6.12, dan `x6871-android17-6.18` berisi port 6.18.

Repo ini berlisensi [GPL-2.0](LICENSE).
