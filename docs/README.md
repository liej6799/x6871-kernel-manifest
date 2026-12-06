# Peta Dokumentasi X6871

Indeks seluruh dokumentasi di `docs/`, dikelompokkan berdasarkan tujuan pembaca. Untuk ringkasan rilis stabil **6.12** dan langkah cepat memulai, baca [README utama](../README.md).

## Panduan Operasional (`guides/`)

- [BUILD.md](guides/BUILD.md) — lingkungan workspace, `X6871.config`, perintah build `6.18-lts` (jalur utama single `boot.img`), profil pembanding & `6.12`, repack 5-image legacy (`vendor_boot`/DLKM + patch zstd `Android_boot_image_editor`), serta aturan keras build.
- [FLASH-AND-TEST.md](guides/FLASH-AND-TEST.md) — komposisi artefak single `boot.img` (utama) & 5-image legacy (`6.18-lts`/`6.12`), prosedur flash & rollback, checklist subsistem, dan debugging `modules.dep`.
- [SELINUX-6.18.md](guides/SELINUX-6.18.md) — patch kompatibilitas kernel `firmware_load` otomatis untuk profil `6.18-lts`, plus prosedur patch policy untuk kernel 6.18 lain.

## Referensi Hardware (`hardware/`)

- [DEVICES.md](hardware/DEVICES.md) — pemetaan lengkap node DTBO + base DTB stock ke driver/modul (berlaku lintas 6.12 & 6.18).
- [DEVICES-OVERLAY.md](hardware/DEVICES-OVERLAY.md) — tabel ringkas node spesifik X6871 yang hanya berasal dari overlay DTBO.

## Pengembangan Aktif 6.18 (`6.18/`)

- [STATUS.md](6.18/STATUS.md) — sumber tunggal status uji terkini, MD5 build rujukan, checklist item terbuka, status subsistem & fase, komposisi 488 modul, verifier 8 gerbang, dan perintah cepat 6.18.
- [TRACKER.md](6.18/TRACKER.md) — analisis akar masalah, bukti log, commit fix, dan *known limitation* pada port 6.18.
- [API-AUDIT.md](6.18/API-AUDIT.md) — audit perubahan semantik API Linux 6.13–6.18 dan hasil pemindaian KCFI tracepoint.
- [COMMIT-AUDIT.md](6.18/COMMIT-AUDIT.md) — audit statis commit porting 6.12 & bringup 6.18 serta ringkasan batch perbaikan *forward-fix* pada kedua repo modul OOT.
- [SENSORHUB-RE.md](6.18/SENSORHUB-RE.md) — hasil analisis *reverse engineering* `sensorhub` Transsion (`mediatek,tran_sensor`), firmware SCP (`scp.img`), ekstensi `hf_manager`/`leds-mtk`, CWB `mediatek_drm_v1`, dan kelayakan porting X6871.
- [IRIS-RE.md](6.18/IRIS-RE.md) — hasil analisis *reverse engineering* Pixelworks Iris5 (`X5 Turbo`, `0x6935`), DTBO `fragment@19`/`45`, firmware `pxlw-rm69220*.fw`/`iris5*.fw`, DRM ioctl `0x40106498` (`0x58`), dan rencana penerapan bertahap X6871.
- [SINGLE-BOOT-PLAN.md](6.18/SINGLE-BOOT-PLAN.md) — arsitektur & panduan profil utama single `boot.img` (`6.18-lts`: metode standar built-in `initramfs_last`, loader 2-fase in-kernel, paritas kunci signing `system_dlkm`, dan analisis batas `preloader`/`lk` X6871).

## Persiapan Migrasi 7.3 (`7.3/`)

- [PORTING-ANALYSIS.md](7.3/PORTING-ANALYSIS.md) — analisa statis awal migrasi `6.18-lts` → `common-android18-7.3` (delta permanen Linux `6.19 → 7.3`, Kleaf `main-kernel-2027`, perubahan GKI `cfg80211`/`zram`, patch single-boot, dan gap pra-KMI-freeze untuk persiapan KMI freeze 2027).

## Arsip Historis (`archive/`, read-only)

### Porting 6.12 (`archive/6.12/`)
- [HANDOFF-HISTORY.md](archive/6.12/HANDOFF-HISTORY.md) — riwayat rilis `v1`–`v19-kmi6`, audit gap 20 modul, detail 4 modul fitur, Storage/UFS Opsi A, dan catatan teknis awal.
- [REPACK-HISTORY.md](archive/6.12/REPACK-HISTORY.md) — arsip percobaan repack manual awal (`cfig`/zstd) dan ringkasan histori DLKM `v1`–`v19-kmi6`.
- [PLAN.md](archive/6.12/PLAN.md) — arsip rencana porting awal 6.12 dan catatan kalibrasi kamera/fuel gauge/AW22XXX.
- [PRETEST.md](archive/6.12/PRETEST.md) — log kronologis analisis statis, RE biner, dan investigasi boot 6.12.

### Arsip 6.18 (`archive/6.18/`)
- [PLAN-INITIAL.md](archive/6.18/PLAN-INITIAL.md) — arsip rencana awal migrasi X6871 ke `android17-6.18-2026-09_r13` (Fase 0–5).
- [BRINGUP-LOG.md](archive/6.18/BRINGUP-LOG.md) — kronologi eksekusi Fase 0–2, uji boot `test1`–`test13`, serta analisa MIUMPU/APU IOMMU dan regresi audio DPCM yang sudah ditutup.
- [PMX110-REFERENCE.md](archive/6.18/PMX110-REFERENCE.md) — snapshot referensi biner modul `.ko` dump OPPO PMX110 (MediaTek 6.18, Fase 2).
- [SENSORHUB-PLAN.md](archive/6.18/SENSORHUB-PLAN.md) — arsip rencana & catatan penerapan bertahap `sensorhub` Transsion (Tahap 1–3, hardening v10); status uji terkini ada di [STATUS.md](6.18/STATUS.md).
