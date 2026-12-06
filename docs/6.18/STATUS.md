# Status Eksekusi Port 6.18

Diperbarui: 2026-12-06 (UTC)

> Dokumen ini adalah **sumber tunggal status uji perangkat terkini, checklist item belum terverifikasi, dan MD5 build terbaru** untuk port 6.18 (dokumen lain merujuk ke sini tanpa menduplikasi status uji).

- Analisis akar masalah, bukti log, commit fix, dan *known limitation*: [`TRACKER.md`](TRACKER.md)
- Audit statis commit modul OOT (`P0`–`P2`, P3 ditutup, dan batch pasca-hang): [`COMMIT-AUDIT.md`](COMMIT-AUDIT.md)
- Syarat SELinux `firmware_load` untuk boot sistem 6.18: [`SELINUX-6.18.md`](../guides/SELINUX-6.18.md)
- Kronologi bringup `test1`–`test13` dan analisa yang sudah ditutup: [`BRINGUP-LOG.md`](../archive/6.18/BRINGUP-LOG.md)

## Status Uji Terkini & Image Rujukan

- **6.18-lts (`6.18.66`, KMI 6 build GKI lokal — jalur utama: Single `boot.img`):**
  dipakai sebagai perangkat harian oleh maintainer. **Single `boot.img`**
  (`boot-single-6.18-lts-rama982.img`, metode `initramfs_last` + loader 2-fase)
  menjadi **jalur utama `6.18-lts`**, sedangkan set **5 image** (`vendor_boot`
  + DLKM) dipertahankan sebagai **legacy/fallback** (untuk `6.12`, GKI resmi,
  atau bringup awal kernel major berikutnya). Tiga hari pemakaian sejak fix
  (30 November–3 Desember 2026) tanpa hang senyap berulang meskipun perangkat
  di-reboot lebih dari 10 kali dari TWRP; akar masalah pasti hang 29 November
  belum dibuktikan. Build yang dipakai dalam periode: `6.18.65` build
  **`ce7029e8c275`** (SensorHub v10 `0ef1be65910c`) dan single-boot v2
  `6.18.66` **`89065264eb5cf7ea55c36dec65927d46`** (**PASS fresh boot live
  Wi-Fi/BT & TWRP**). Profil manifest `local_manifest-6.18-lts.xml` kini
  menunjuk ke `8822b8a9b90c` (`6.18.66`, KMI 6) dengan satu patch SHA-gated
  `patches/common-6.18-selinux-firmware-load-compat.patch` (menghasilkan
  `2b579a354616`; fix `blk_finish_plug()` sudah masuk upstream `6.18.66`
  melalui `b459d8fc7a59e`). Set 5 image legacy `6.18.66` telah lulus build dan
  verifikasi statis, tetapi **belum diuji boot di perangkat**.
- **6.12 (`android16-6.12-2026-09_r16`, KMI 6):** pernah lulus boot di
  perangkat sebelum commit disamakan dengan 6.18, tetapi **belum dibangun dan
  diuji ulang** pasca-penyamaan commit (`d304c6d8` / vendor `422b53f`).

| Set build | Peran | Artefak & MD5 | Verifikasi build |
|---|---|---|---|
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`5e4eccc2` + vendor `6ed2725`, 6 Des 2026) | **Single Boot Image `64 MiB` (Pixelworks Iris5 Tahap 2 v3: I2C boot preload paritas stock `5e4eccc2`) — PASS uji reboot live ADB (bebas glitch *boot animation*, `0` `WARNING: CPU`, `0` error I2C/CMDQ)** | `boot-single-6.18-lts-rama982.img`: `68a15cc90c64980d87d579093a46938f` (`67.108.864` B / `64 MiB` tepat `boot_a`, `Image.lz4` `44.065.200` B / `42 MiB`, `Image` uncompressed `66.746.880` B; `502` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2)<br>`boot-single-6.18-lts-rama982-kernelsu.img`: `9f8f31aa7471d1f9e79a2f84f2e492f0` (`67.108.864` B, ramdisk `499.069` B) | `8/8` `verify-kmi-abi.py --strict-vermagic --single-boot-dir` (`502` modul, `10.030` simbol ABI, `0` unresolved/`0` CRC mismatch), `3/3` `check-private-structs.py`, `avbtool verify_image` PASS, `0` warning baru, `kernel_dirty_files=0`; **uji reboot live ADB (6 Des 2026, `boot_a` `9f8f31aa7471d1f9e79a2f84f2e492f0`, SELinux `Enforcing`)**: **bebas glitch saat *boot animation*** (konfirmasi visual pengguna), `507` modul (`0` Oops/panic/`WARNING: CPU`/UBSAN/KCFI), `iris_send_cont_splash enter i2c preload` PASS di background (`chip version: 0x6935, chip id: 0x1`, `enter PT 1 us, light up 983509 us, exit PT 0 us`, `0` error I2C, `power down other domains` + `power down mipi`), `abyp status gpio: 1`, HAL `IRIS_LOG_SERV`/`IRIS_LOG_IO` aktif; **fitur userspace XOS Display/Video Enhancement/MEMC/HDR & boot TWRP pada v3 belum diuji; backport `6.12` (`d304c6d8`) belum dibangun** |
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`ca490228` + vendor `6ed2725`, 6 Des 2026) | **Single Boot Image `64 MiB` (Pixelworks Iris5 Tahap 2 v2: `4fee4081` + `ca490228`) — PASS uji live ADB (`0` `WARNING: CPU`, `0` timeout CMDQ screen-off); ditemukan glitch sekilas *boot animation* (diperbaiki di v3)** | `boot-single-6.18-lts-rama982.img`: `8cc372e5c64ced25446ca9138402f433` (`67.108.864` B / `64 MiB` tepat `boot_a`, `Image.lz4` `44.058.266` B / `42 MiB`, `Image` uncompressed `66.746.880` B; `502` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2)<br>`boot-single-6.18-lts-rama982-kernelsu.img`: `239be9babae3ebc3079ce46fd05af1a7` (`67.108.864` B, ramdisk `499.069` B) | `8/8` `verify-kmi-abi.py --strict-vermagic --single-boot-dir` (`502` modul, `10.030` simbol ABI, `0` unresolved/`0` CRC mismatch), `3/3` `check-private-structs.py`, `avbtool verify_image` PASS, `0` warning baru, `kernel_dirty_files=0`; **uji live ADB (6 Des 2026, `boot_a` `239be9babae3ebc3079ce46fd05af1a7`, SELinux `Enforcing`)**: boot normal `507` modul (`0` Oops/panic/`WARNING: CPU`/UBSAN/KCFI), `iris_prepare()` + `iris_read_chip_id()` (`0x6935`/`0x1`) + boot `iris_send_cont_splash()` (`201 ms`, `Enter abyp done`) PASS tanpa warning, HAL `IRIS_LOG_SERV`/`IRIS_LOG_IO` aktif (`SetActiveConfig 60↔120 Hz`), **screen-off `iris_lightoff()` selesai `55 us` (`0` timeout CMDQ `event 313`)**, **wake `iris_enable()` `36,4 ms` (`lcm_panel_init end error=0`)**; uji reboot mengungkap glitch sekilas saat *boot animation* (`t=13.73s`–`13.93s`) karena `iris_send_cont_splash()` memakai MIPI VDO→CMD burst (diperbaiki di v3 `5e4eccc2`) |
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`e7ec4acf` + vendor `6ed2725`, 6 Des 2026) | **Single Boot Image `64 MiB` (Pixelworks Iris5 Tahap 2 v1: `e64168c3` + `e7ec4acf`) — PASS uji live ADB (boot/I2C/VDO→CMD/screen-off-on/HAL ioctl/ABYP↔PT); ditemukan 2 bug non-fatal (diperbaiki di v2)** | `boot-single-6.18-lts-rama982.img`: `d0eb245b9c509eb63d65e3504c6519e4` (`67.108.864` B / `64 MiB` tepat `boot_a`, `Image.lz4` `44.058.587` B / `42 MiB`, `Image` uncompressed `66.746.880` B; `502` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2)<br>`boot-single-6.18-lts-rama982-kernelsu.img`: `2da2d8accc4dde781307f323d7af67c7` (`67.108.864` B, ramdisk `499.069` B) | `8/8` `verify-kmi-abi.py --strict-vermagic --single-boot-dir`, `3/3` `check-private-structs.py`, `0` warning baru; **uji live ADB (6 Des 2026, `boot_a` `2da2d8accc4dde781307f323d7af67c7`, SELinux `Enforcing`)**: boot normal `507` modul (`0` Oops/panic/UBSAN/KCFI), `iris_read_chip_id()` PASS (`chip version: 0x6935, chip id: 0x1`), boot `iris_send_cont_splash()` via VDO→CMD burst PASS (`184,7 ms`, `0` error CMDQ, `Enter abyp done`), 3× screen off/on PASS (`iris_enable` ~57 ms), HAL Pixelworks `IRIS_LOG_SERV`/`IRIS_LOG_IO` aktif via ioctl `0x40106498` (`0` error), round-trip live `ABYP→PT→ABYP` (`echo 24`/`25`, 5 detik PT + backlight passthrough) PASS tanpa retry/blackout (kilatan garis putih 1 frame sekilas saat `echo 24` unsynced, kembali ke ABYP mulus); mengungkap `8× WARNING: CPU __flush_work` (`vfr_update_work`) & timeout CMDQ 1 detik `event 313` di `iris_lightoff()` (keduanya diperbaiki di v2 `4fee4081`/`ca490228`) |
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`f17506b9` + vendor `6ed2725`, 6 Des 2026) | **Single Boot Image `64 MiB` (Pixelworks Iris5 Tahap 1 v2 ABYP-only: `afc58bba` + `0e998e1d` + `f17506b9`) — PASS uji live ADB (boot/I2C/FDT/LUT/debugfs/GPIO); TWRP belum diuji pada v2** | `boot-single-6.18-lts-rama982.img`: `ebef99aeb0da7cc2a2ea3b41c986e3dd` (`67.108.864` B / `64 MiB` tepat `boot_a`, `Image.lz4` `44.055.954` B / `42 MiB`, `Image` uncompressed `66.746.880` B; `502` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2)<br>`boot-single-6.18-lts-rama982-kernelsu.img`: `e4deb722f461d68a19695aa685bb65cb` (`67.108.864` B, ramdisk `499.069` B) | `8/8` `verify-kmi-abi.py --strict-vermagic --single-boot-dir` (`502` modul, `10.030` simbol ABI), `3/3` `check-private-structs.py`, `avbtool verify_image` PASS, `0` warning baru, `kernel_dirty_files=0`; **uji live ADB (6 Des 2026, `boot_a` `e4deb722f461d68a19695aa685bb65cb`)**: boot normal `507` modul (`0` Oops/panic/`WARNING: CPU`), I2C `0-0022` & `0-0026` terikat, `iris_prepare()` **PASS** dalam `~11,8 ms` memuat FDT `pxlw-rm69220_..._x6871.fw` (`25.625` B, `VER:20240718.`, `chip_ver=0x6935`, `dtsi_cmds=283`, `i2c_switch=true`) + `iris5.fw`/`iris5_ccf1.fw`/`iris5_ccf2.fw` (`load firmware: success, state: 0x7`, `fw version: 14572`, `lut_cmds=3106`, `fw_calibrated_status=514`), `abyp status gpio: 1`, `display_mode: ABYPASS`; **boot TWRP pada v2 belum diuji; backport `6.12` `d5ca2e4b` belum dibangun** |
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`0e998e1d` + vendor `6ed2725`, 6 Des 2026) | **Single Boot Image `64 MiB` (Pixelworks Iris5 Tahap 1 v1 ABYP-only: `afc58bba` + `0e998e1d`) — uji live PASS boot/I2C/debugfs/GPIO, mengungkap urutan `component_add()`** | `boot-single-6.18-lts-rama982.img`: `1bd136d3d662cab046253ce40c4971b1` (`67.108.864` B)<br>`boot-single-6.18-lts-rama982-kernelsu.img`: `b1cc23a5904e9b94cfc24908e12cc257` (`67.108.864` B, ramdisk `499.069` B) | `8/8` `verify-kmi-abi.py --strict-vermagic --single-boot-dir`, `3/3` `check-private-structs.py`, `0` warning baru; **uji live ADB (6 Des 2026, `boot_a` `b1cc23a5904e9b94cfc24908e12cc257`)**: boot normal `507` modul, `0` Oops/panic/`WARNING: CPU`, kedua I2C fisik terikat (`0-0022` `pixelworks-i2c` & `0-0026` `pixelworks`), `56` node `<debugfs>/iris/` aktif (`abyp status gpio: 1`, `display_mode: ABYPASS`, bacaan I2C saat tidur `-ENXIO`); mengungkap `iris_parse_param()` terlewat karena `iris_set_chip_supported(true)` dipanggil setelah `component_add()` (diperbaiki di `f17506b9`) |
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`ea5ef71e55c9` + vendor `6ed2725`, 6 Des 2026) | **Single Boot Image `64 MiB` (fix paritas stock kamera/post-processing: `s5khm6sx_mipi_raw` & `mtk-mml` M2M cache sync) — boot live PASS, belum muncul foto hitam (pemantauan lanjut)** | `boot-single-6.18-lts-rama982.img`: `74b946598b03409e488fc94563fc1444` (`67.108.864` B / `64 MiB` tepat `boot_a`, `Image.lz4` `44.336.354` B / `42,3 MiB`, `Image` uncompressed `67.074.560` B; `539` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2) | `vmlinux.symvers` (`9.836` simbol) & `certs/signing_key.x509` 100% byte-identical dengan Kleaf, `0` unresolved/`0` CRC mismatch (`15.658` simbol, `539` `.ko`), `avbtool verify_image` PASS, `8/8` `verify-kmi-abi.py --strict-vermagic --single-boot-dir` (`539` modul, `10.030` simbol ABI), `3/3` `check-private-structs.py`, `0` warning baru pada file diubah; **uji live (laporan pengguna, 6 Des 2026): boot normal dan belum muncul gejala foto hitam** (karena sifat intermiten, pemantauan pemakaian harian berlanjut; `6.12` `c6da71519460` / vendor `422b53f` belum dibangun) |
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`750173b998c9` + vendor `0f7a30c`, 5 Des 2026) | **Single Boot Image `64 MiB` (fix SuperCharge TFCP/RFC 45W: `tc_hl7139a`, `tc_tfcp_ta`, `pca_tfcp_ta`, `tc_pep50`/`tc_charger`) — compile/ABI PASS; live PD/PPS 68 W terukur ~22 W (MID), stock >30 W; TFCP 45 W ditunda** | `boot-single-6.18-lts-rama982.img`: `b8d8b3d9ecc093cc2548263daa3e603e` (`67.108.864` B / `64 MiB` tepat `boot_a`, `Image.lz4` `44.340.225` B / `42,3 MiB`, `Image` uncompressed `67.074.560` B; `539` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2) | `vmlinux.symvers` (`9.836` simbol) & `certs/signing_key.x509` 100% byte-identical dengan Kleaf, `0` unresolved/`0` CRC mismatch (`15.658` simbol, `539` `.ko`), `avbtool verify_image` PASS, `8/8` `verify-kmi-abi.py --strict-vermagic --single-boot-dir` (`539` modul, `10.030` simbol ABI), `3/3` `check-private-structs.py`, `0` warning baru; **live di perangkat dengan modul fix aktif (`srcversion` `tc_hl7139a` cocok stage single-boot); PD/PPS 68 W terukur ~22 W (di bawah stock >30 W); TFCP 45 W belum divalidasi (ditunda)** |
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`0ef1be65910c` + vendor `0f7a30c`, 5 Des 2026) | **Single Boot Image `64 MiB` (re-build pasca fix cold-build `MODULE_SIG_KEY` `63775d1`) — compile/ABI/KCFI PASS, belum diuji boot di perangkat** | `boot-single-6.18-lts-rama982.img`: `fff397fd21ebdf0f0b8a0dd8cb8cabcd` (`67.108.864` B / `64 MiB` tepat `boot_a`, `Image.lz4` `44.324.245` B / `42,3 MiB`, `Image` uncompressed `67.009.024` B; `539` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2) | `vmlinux.symvers` (`9.836` simbol) & `certs/signing_key.x509` 100% byte-identical dengan Kleaf sebelum & sesudah relink, `0` unresolved/`0` CRC mismatch (`15.658` simbol, `539` `.ko`), `0` mismatch KCFI (`97` pasang), `avbtool verify_image` PASS, `8/8` `verify-kmi-abi.py --strict-vermagic --single-boot-dir` (`539` modul, `10.030` simbol ABI) & 5-image legacy (`488` modul); **belum diuji boot di perangkat** |
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`0ef1be65910c` + vendor `0f7a30c`, 2 Des 2026) | **Single Boot Image `64 MiB` v2 (jalur utama harian — PASS uji fresh boot live Wi-Fi/BT & TWRP)** | `boot-single-6.18-lts-rama982.img`: `89065264eb5cf7ea55c36dec65927d46` (`67.108.864` B / `64 MiB` tepat `boot_a`, `Image.lz4` `44.324.372` B / `42,3 MiB` + `~21,7 MiB` headroom KernelSU; `Image` uncompressed `67.009.024` B; `539` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2) | `vmlinux.symvers` (`9.836` simbol) & `certs/signing_key.x509` 100% byte-identical dengan Kleaf, `0` unresolved/`0` CRC mismatch (`15.658` simbol, `539` `.ko`), `0` mismatch KCFI (`97` pasang), `avbtool verify_image` PASS; **uji fresh boot live ADB (2 Des 2026)**: `stage1 done: loaded=317 failed=0` (`1287 ms`), `stage2 starting after 127 ms (/vendor/firmware ready, sb=0xe0f5e1e2)` (`6 ms` pasca `/vendor` erofs mount), `stage2 done: loaded=16 failed=0` (`312 ms`), `507` modul aktif, `0` error `conninfra.cfg`/`Get conf fail`, Bluetooth `State: ON` (`crashed 0 times`) & Wi-Fi (`wlan0`) langsung normal sejak fresh boot; **uji TWRP/Recovery PASS** (laporan pengguna, 5 Des 2026; [`SINGLE-BOOT-PLAN.md`](SINGLE-BOOT-PLAN.md)) |
| `6.18.66-android17-6-g2b579a354616-rama982-4k` (`0ef1be65910c` + vendor `0f7a30c`, 2 Des 2026) | **Single Boot Image `64 MiB` v1 (`initramfs_last` + 2-fase DLKM, `LOCALVERSION_SUFFIX=-rama982`) — boot live PASS, ditemukan race `6 ms` Fase 2 pada `connfem`/`conninfra` saat fresh boot** | `boot-single-6.18-lts-rama982.img`: `bd16d210947ba9c8b67289d85d5786b7` (`67.108.864` B / `64 MiB` tepat `boot_a`, `Image.lz4` `44.331.566` B / `42,3 MiB` + `~21,7 MiB` headroom patcher; `Image` uncompressed `67.009.024` B; `539` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2) | Uji fresh boot live (2 Des 2026): `stage1` `317` & `stage2` `16` modul `0 failed`, `bluetooth.ko` `system_dlkm` (`B883E9B5093AB3E4B82428F`, PKCS#7 valid), `mali`/`aw22xxx`/`fs1599`/`apusys`/`gt9916`/`richtap` PASS; mengungkap `vendor_firmware_ready()` terpicu `0 ms` oleh salinan `/vendor/firmware/conninfra.cfg` di ramdisk OrangeFox sehingga `connfem.cfg`/`conninfra.cfg` `-2` `6 ms` sebelum `/vendor` erofs mount (`Get conf fail` / `ret=-4369` pada Wi-Fi/BT; diperbaiki pada `89065264eb5cf7ea55c36dec65927d46`) |
| `6.18.66-android17-6-g2b579a354616-4k` (`0ef1be65910c` + vendor `0f7a30c`, 2 Des 2026) | **Prototipe Single Boot Image (`tools/build-single-boot.sh`, `initramfs_last` + 2-fase DLKM) — PASS boot live di atas modul stock `6.12` (laporan pengguna, 2 Des 2026)** | `boot-single-6.18-lts.img`: `8a71e52be9968e39a51091b1441df744` (`44.462.080` B / `42,4 MiB` dari `64 MiB` `boot_a`; `Image` uncompressed `67.009.024` B / `63,9 MiB` dari celah `124,5 MiB` `dtb`; `539` `.ko`: `165+1` first-stage, `215` recovery, `317` Fase 1, `16` Fase 2 post-`/vendor`) | `vmlinux.symvers` (`9.836` simbol) & `certs/signing_key.x509` 100% byte-identical dengan Kleaf, `0` unresolved/`0` CRC mismatch (`15.658` simbol, `539` `.ko`), `0` mismatch KCFI (`97` pasang), `avbtool verify_image` PASS, `cpio` hanya `lib/modules/*`, `common/` utama bersih; **uji boot live 2 Des 2026**: boot normal di atas modul stock `6.12` (detail `dmesg`/subsistem penuh belum dilampirkan; [`SINGLE-BOOT-PLAN.md`](SINGLE-BOOT-PLAN.md)) |
| `6.18.66-android17-6-g2b579a354616-4k` (`0ef1be65910c` + vendor `0f7a30c`, 2 Des 2026) | **Build 5 image penuh `6.18-lts` (`8822b8a9b90c`, Linux `6.18.66`) — compile/ABI PASS, belum diuji boot di perangkat** | `boot-lz4.img`: `bf7fdd8c82dbcabe03dd9c6da1636d25` (`21.274.624` B)<br>`system_dlkm.flatten.erofs.img`: `fd95b7e39008ffaeb0566af508e73809` (`16.044.032` B)<br>`vendor_boot-6.18-lts.img`: `1d937dc2891741dbbb8354cd843c8c83` (`67.108.864` B; `221` modul)<br>`vendor_dlkm.img`: `aa6a813b902af961f9a214f7c69863e8` (`24.551.424` B; `210` modul, `192` di `modules.load`)<br>`odm_dlkm.img`: `14d4422971344c927a76ef1c4c0a28a9` (`4.206.592` B; `57` modul) | `8/8` `verify-kmi-abi.py --strict-vermagic` (`10.030` simbol ABI, `488` modul runtime, `549` `.ko` staging / `548` unik), `3/3` `check-private-structs.py`, `0` mismatch KCFI (`99` pasang), `kernel_dirty_files=0`; hanya 1 patch GKI (`selinux-firmware-load-compat`; `blk_finish_plug()` sudah upstream di `b459d8fc7a59e`); **belum diuji boot di perangkat** |
| `6.18.65-android17-6-g15b092a2c7fb-4k` (`0ef1be65910c` + vendor `0f7a30c`, 1 Des 2026) | **Build SensorHub hardening v10: diagnosa NV/CWB/HWC dan guard CWB — PASS live untuk stats/HWC/state monitor/CWB; restore NV setelah SCP recovery belum diuji** | `vendor_boot.img`: `aaaec5e73459a4cef91f59b1435a81af` (`67.108.864` B; `221` modul)<br>`vendor_dlkm.img`: `9af8c5da91e3bbaed9fd09681f00d50d` (`24.551.424` B; `210` modul, `192` di `modules.load`)<br>`odm_dlkm.img`: `06ff802d6247f783706b1ef7847cca12` (`4.206.592` B; `57` modul)<br>*(dipakai bersama `boot-lz4.img` `3876f5d0887c5c9924dccb7ac8eb3149` + `system_dlkm.flatten.erofs.img` `a783683175798e74783dcf1305fa379e`)* | `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `488` modul runtime), `3/3` `check-private-structs.py`, `0` warning/error baru pada file diubah, `kernel_dirty_files=0`; menambah `/proc/tran_sensor_stats` + `/proc/hf_manager_stats` (0600), fallback CWB saat registrasi ROI gagal, outer `DISP_VIDLE_USER_CRTC` + serialisasi CWB, validasi length ioctl HWC; **uji live 2 Des 2026**: `/proc/tran_sensor_stats` + `/proc/hf_manager_stats` aktif, HWC ioctl valid `ret=0` dan invalid length `-EINVAL`, state monitor init/poll/stop/destroy `ret=0` (`type=5 state=1`), CWB `active=1` dengan `cwb_enable ok=1 fail=0`, `brightness_tx ok=49 fail=0`, `cwb_rgb_tx ok=3628 fail=0`, `hwc_cwb ok=6 fail=0`, `nv_store=3`; `nv_restore=0` karena SCP recovery belum dipicu. Backport 6.12: `013d5383b19d`, `a7b92ae5ae92`, `342ec9d1c97e` (belum dibangun) |
| `6.18.65-android17-6-g15b092a2c7fb-4k` (`bc0a9b5e493d` + vendor `0f7a30c`, 1 Des 2026) | **Build v9: fix orientasi terbalik kamera makro/depth (`gc02m3*` `IMAGE_HV_MIRROR`) — compile/ABI PASS; fix diuji live pada 6.18.66** | `vendor_dlkm.img`: `f3af7ef433fb06b70e7661343f007300` (`24.551.424` B; `210` modul, `192` di `modules.load`)<br>*(memakai `vendor_boot.img` `ac34755c981d8fa00bbef99e0dd19ee6` & `odm_dlkm.img` `06ff802d6247f783706b1ef7847cca12` identik dari v8, plus `boot-lz4.img` `3876f5d0887c5c9924dccb7ac8eb3149` + `system_dlkm.flatten.erofs.img` `a783683175798e74783dcf1305fa379e`)* | `0` warning/error baru pada `gc02m3*`, `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `488` modul runtime), `3/3` `check-private-structs.py`; `0x0101=0x03` + `IMAGE_HV_MIRROR` terverifikasi di `.data` `imgsensor.ko`; **fix diuji live pada `6.18.66` (laporan pengguna, 3 Desember 2026); `6.12` (`78ddc2f`) belum dibangun** |
| `6.18.65-android17-6-g15b092a2c7fb-4k` (`bc0a9b5e493d` + vendor `5233535`, 1 Des 2026) | **Build SensorHub/CWB v8: fix urutan byte `[B, G, R]` `tran_cwb_copy_done()` & format/mode `/proc/rgb_screeninfo` (diuji live di perangkat)** | `vendor_boot.img`: `ac34755c981d8fa00bbef99e0dd19ee6` (`67.108.864` B; `221` modul)<br>`vendor_dlkm.img`: `c0544c18606b40952b2be869bc56c81f` (`24.551.424` B; `210` modul, `192` di `modules.load`)<br>`odm_dlkm.img`: `06ff802d6247f783706b1ef7847cca12` (`4.206.592` B; `57` modul)<br>*(dipakai bersama `boot-lz4.img` `3876f5d0887c5c9924dccb7ac8eb3149` + `system_dlkm.flatten.erofs.img` `a783683175798e74783dcf1305fa379e`)* | `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `488` modul runtime), `3/3` `check-private-structs.py`. Uji live (`vendor_boot_a`/`vendor_dlkm_a`/`odm_dlkm_a` cocok): boot normal (`506` modul, `25` sensor), **`/proc/rgb_screeninfo` & kanal R/G/B CWB PASS** (`0666`, R=`5:232:38:4`, G=`5:71:239:33`, B=`5:65:45:245`), **Camera Foto+Video (`237.399` B JPEG, `16` MB MP4, AF `afState=2`, OIS `12035`/`11409` + SCP `700 MHz`) PASS**, **siklus layar mati `bl=0` (`5:0:0:0` → `5:1:1:1` AOD → bangun `5:13:10:8`) PASS**, `0` UBSAN/Oops/`hung_task`/EMIMPU/MIUMPU (`1x` `WARNING: CPU` non-fatal `mtk_cam_vb2_buf_prepare` saat alokasi Video); sisa penilaian fisik OIS/PDAF pengguna & deep suspend tanpa USB |
| `6.18.65-android17-6-g15b092a2c7fb-rama982-4k` (`ff447152c5ca` + `5233535`, 1 Des 2026) | **Build SensorHub v7: fix `X6871_CAM_CAL_QUERY` untuk PDAF/AF/AWB/LSC (diuji live di perangkat)** | `vendor_dlkm.img`: `0fe650472def6b0c523e07854453c8b1` (`24551424` B; `210` modul, `192` di `modules.load`)<br>*(dipakai bersama `vendor_boot.img` v3 `72042d23b9b2f82b193ea639131abc4e`)* | `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `488` modul runtime), `3/3` `check-private-structs.py`. Uji live: boot normal (`506` modul), **`X6871_CAM_CAL_READ` PASS** (`ret=0x0` untuk `3A_GAIN` / `SHADING_TABLE` / `PDAF`; `0` `ERR_NO_PDAF`), **OIS OTP `0xc0306911` + `2.421` event `dw9828` (`~250 Hz`) + SCP `700 MHz` PASS**, `/dev/elliptic0` aktif (`Elliptic Proximity`); sisa uji manual pengguna (kecepatan fokus AF/PDAF & stabilisasi fisik OIS) |
| `6.18.65-android17-6-g15b092a2c7fb-rama982-4k` (`ff447152c5ca` + `2bdddd8`, 1 Des 2026) | **Build SensorHub v6: fix header EEPROM OTP OIS (diuji live di perangkat)** | `vendor_dlkm.img`: `786a4acda126bafdcd3693bc9389d323` (`24551424` B; `210` modul, `192` di `modules.load`) | `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `488` modul runtime). Uji live: boot normal (`506` modul), **OIS OTP `0xc0306911` PASS** (`0x3716` terbaca, `transceiver_config(73)` mengirim `gyro_gain_x=12035, gyro_gain_y=11409` + SCP `700 MHz`); mengungkap `X6871_CAM_CAL_QUERY` (`0xac306914`) masih ditolak `-EPERM` saat `sid=0` sehingga PDAF/AF belum terbaca (diperbaiki di v7) |
| `6.18.65-android17-6-g15b092a2c7fb-rama982-4k` (`ff447152c5ca` + `8e261b8`, 1 Des 2026) | **Build SensorHub v5: `elliptic-ultrasound.ko` & OIS OTP ioctl (diuji live di perangkat)** | `vendor_dlkm.img`: `405d27f8b5d357f81cb990cf67cb6ad6` (`24551424` B; `210` modul, `192` di `modules.load`) | `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `488` modul runtime). Uji live: boot normal (`506` modul), **`Elliptic Proximity` PASS** (`/dev/elliptic0`, `0` `Unsupport mixer ctl`, event `5.00` ↔ `0.00` di `dumpsys sensorservice` & uji manual pengguna); mengungkap `x6871_read_header()` menolak header EEPROM `0x00000000` (diperbaiki di v6) |
| `6.18.65-android17-6-g15b092a2c7fb-rama982-4k` (`1ec1b647e9c3`, 1 Des 2026) | **Build SensorHub v4: fix `scp-ultra` & OIS SCP freq (diuji live di perangkat)** | `vendor_dlkm.img`: `00e5dfa782e1d90ad9818ae344a1fe14` (`24551424` B; `209` modul)<br>*(dipakai bersama `vendor_boot.img` v3 `72042d23b9b2f82b193ea639131abc4e`)* | `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `487` modul). Uji live: boot normal (`505` modul, `0` UBSAN/`hung_task`/`WARNING: CPU`), `scp-ultra` transisi `ON→START→STOP→OFF` PASS, OIS SCP boost `700 MHz` PASS; mengungkap 2 celah yang diperbaiki di v5 (ioctl OIS OTP `0xc0306911` & modul `elliptic-ultrasound.ko`) |
| `6.18.65-android17-6-g15b092a2c7fb-rama982-4k` (`02eb46721357`, 1 Des 2026) | **Build SensorHub/CWB v3 (diuji live di perangkat)** | `boot-lz4.img`: `3876f5d0887c5c9924dccb7ac8eb3149`<br>`system_dlkm.flatten.erofs.img`: `a783683175798e74783dcf1305fa379e`<br>`vendor_boot.img`: `72042d23b9b2f82b193ea639131abc4e` (`221` modul)<br>`vendor_dlkm.img`: `c7f198d51306bb85eb883f1ded21479c` (`24551424` B; `209` modul)<br>`odm_dlkm.img`: `21e72d8d1b6cbbe72e58039de3e9503b` (`4206592` B; `57` modul) | `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `487` modul). Uji live: boot normal (`505` modul), CWB RGB + IPI `cmd = 12`/`13` + kompensasi OLED ALS + 2x Doze/AOD PASS, `0` UBSAN/`hung_task`/`invalid sensor event` *(perangkat memakai `odm_dlkm_a` `3c2a747fe58a06b4edfb0f3b19a82c2d` yang isi modulnya identik)* |
| `6.18.65-android17-6-g15b092a2c7fb-rama982-4k` (1 Des 2026) | **Build lts awal dengan bypass `firmware_load` & SensorHub v0** | `boot-lz4.img`: `3876f5d0887c5c9924dccb7ac8eb3149`<br>`system_dlkm.flatten.erofs.img`: `a783683175798e74783dcf1305fa379e`<br>`vendor_boot.img`: `8ab4fbf151bf3ef9f577dc79a006e620`<br>`vendor_dlkm.img`: `aa2bf302028338556e542b8f87b80097`<br>`odm_dlkm.img`: `3c2a747fe58a06b4edfb0f3b19a82c2d` | `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `487` modul), `3/3` `check-private-structs.py`, `0` mismatch KCFI (`97` pasang), `548` `.ko`; boot normal |
| `6.18.65-android17-6-gc985884f48da` (`ce7029e8c275`) | **Build harian terakhir yang diuji** | `vendor_boot.img`: `514e4b59e6482123c23bc60f920c926b` (`221` modul)<br>`vendor_dlkm.img`: `72c95eb2800f535a1be0468b9d139aa6` (`24551424` B; `209` modul)<br>`odm_dlkm.img`: `8451185081b81f123677c4a733971bc0` (`4206592` B; `57` modul)<br>*(dipakai bersama `boot-lz4.img` + `system_dlkm.flatten.erofs.img` dari satu set build `./build.sh gki` yang sama)* | `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `487` modul), `3/3` `check-private-structs.py`, `0` mismatch KCFI |
| `6.18.65-android17-6-g39d19ad1a460-rama982-4k` (25 Nov 2026) | **Set 5 image terakhir dengan uji live penuh terdokumentasi** | `boot-lz4.img`: `b62605570ef07c9ffe5a7fe4aaf1040d`<br>`system_dlkm.flatten.erofs.img`: `8857cbd0d7de0bbaf087cbe80e0253ec`<br>`vendor_boot.img`: `d66511af5d0b1df39a3f670fd5d7f938`<br>`vendor_dlkm.img`: `540b0a7cda2cf90ed2197ee061f1be78`<br>`odm_dlkm.img`: `c1f97ae3fe5cf030f2b9e3e416055e58` | `8/8` `verify-kmi-abi.py` (`9.843` simbol ABI), `495` modul termuat saat boot |

**Item terbuka, belum terverifikasi penuh, atau di-skip:**

- **Foto post-processing intermiten hitam (`s5khm6sx_mipi_raw` `6ed2725` /
  `6.12` `422b53f` + `mtk-mml` `ea5ef71e55c9` / `6.12` `c6da71519460`):**
  kedua perbaikan paritas stock sudah live pada single-boot
  `boot-single-6.18-lts-rama982.img` (`74b946598b03409e488fc94563fc1444`,
  `8/8` `verify-kmi-abi.py --strict-vermagic`, `3/3`
  `check-private-structs.py`, `0` warning baru). **Uji live awal (laporan
  pengguna, 6 Desember 2026): boot PASS dan gejala foto hitam belum muncul.**
  Karena gejala sebelumnya bersifat intermiten dan belum sempat terekam log
  ADB, pemantauan pemakaian kamera berlanjut dan perlu tangkapan
  `dmesg`/`logcat` bila gejala berulang (`6.12` belum dibangun;
  [`TRACKER.md` §5.15](TRACKER.md#515-foto-post-processing-intermiten-hitam-s5khm6sx_mipi_raw--mtk-mml)).

- **SuperCharge TFCP/RFC 45W (`a61bedecd305`..`750173b998c9`, backport `6.12`
  `4454becdd918`..`e9eadd402e74` belum dibangun):** keempat perbaikan lintas
  modul (`tc_hl7139a`, `tc_tfcp_ta`, `pca_tfcp_ta`, `tc_pep50` + `tc_charger`)
  sudah live di build single-boot `boot-single-6.18-lts-rama982.img`
  (`b8d8b3d9ecc093cc2548263daa3e603e`, `kernel_commit` `750173b9` + vendor
  `0f7a30c`) dan lulus `8/8` `verify-kmi-abi.py` serta `3/3`
  `check-private-structs.py`. **Uji PD/PPS 68 W (5 Desember 2026): terukur
  ~22 W, di bawah stock (>30 W)**; penyebab terkonfirmasi `chg_speed=MID`
  (`tpcb_curlmt_1` level 14 @45 °C → `ita=2000 mA`). Menulis `1:1` ke
  `/sys/devices/platform/charger/chgspeed_ctl` menaikkan daya ke ~30 W
  (`tpcb_curlmt_0` level 13 @45 °C → `ita=3600 mA`). Perbaikan permanen
  mengikuti jalur stock `persist.sys.mutilelvel.charge=1`/service, bukan
  mengubah default thermal kernel. **Validasi charger ori 45 W TFCP
  ditunda/di-skip sementara** karena identitas adaptor uji belum dikonfirmasi,
  sehingga status TFCP tetap belum PASS/FAIL
  ([`TRACKER.md` §5.13](TRACKER.md#513-supercharge-tfcprfc-45w-gagal-terdeteksi--pengisian-lambat)).

- **Akar masalah hang senyap 29 November (`ce7029e8c275`):** rekurensi tidak
  teramati selama tiga hari pemakaian (30 November–3 Desember 2026) dan >10
  reboot TWRP, tetapi penyebab pasti hang `39m22s` pada
  `2b0728cc9b7b5ff1f6603fa4cb990dc7` belum dibuktikan dan uptime kontinu
  tidak diukur karena reboot
  ([`TRACKER.md` §5.10](TRACKER.md#510-stabilitas-hang-senyap-29-november-2026)).
- **Verifikasi `dmesg` boot awal `spmi-mtk-pmif` & `tc_gauge` (`ce7029e8c275`):**
  kedua fix (`efe9fd0a24e5`, `c57b6faadd68`) sudah masuk build harian, tetapi
  tangkapan `dmesg` detik-detik awal boot belum diambil pasca-flash.
- **Display C3D dual-pipe & Pixelworks Iris5 (`ac19f94d5e3e`, `175efc9f11d7`, `afc58bba`, `0e998e1d`, `f17506b9`, `e64168c3`, `e7ec4acf`, `4fee4081`, `ca490228`, `5e4eccc2`):**
  boot & PQ normal di pemakaian harian, tetapi *half tint* kembali muncul
  sekali pada **sisi kiri** layar saat *boot animation* pasca reboot dari
  TWRP (6 Desember 2026; normal kembali setelah 1× screen off/on). Audit
  stock mengungkap bahwa chip fisik **Pixelworks Iris5 (`0x6935`)** aktif di
  DTBO stock (`fragment@19`/`45`, `ro.odm.transsion.pixelworks.support=1`).
  **Tahap 2 v2 (`ca490228`)** sudah **PASS uji live ADB** (`boot_a`
  `239be9babae3ebc3079ce46fd05af1a7`: `0` `WARNING: CPU`, `0` timeout CMDQ
  screen-off `55 us`, wake `36,4 ms`, HAL `IRIS_LOG_SERV`/`IRIS_LOG_IO`
  aktif), namun uji reboot mengungkap glitch sekilas saat *boot animation*
  karena `iris_send_cont_splash()` masih keluar ABYP lewat MIPI VDO→CMD.
  **Tahap 2 v3 (`5e4eccc2`, backport `6.12` `d304c6d8` belum dibangun)**
  sudah **PASS uji reboot live ADB** (`boot_a`
  `9f8f31aa7471d1f9e79a2f84f2e492f0`, `8/8` `verify-kmi-abi.py`, `3/3`
  `check-private-structs.py`): **bebas glitch saat *boot animation***,
  `iris_send_cont_splash enter i2c preload` selesai mulus di background
  (`enter PT 1 us, light up 983509 us, exit PT 0 us`, `0` error I2C, `0`
  `WARNING: CPU`). Sisa verifikasi: uji fitur userspace XOS Display/Video
  Enhancement/MEMC/HDR, pemantauan *half tint* pasca reboot TWRP, dan boot
  TWRP pada v3 ([`IRIS-RE.md`](IRIS-RE.md)).
- **Touch `report_rate_switch=1`:** pengukuran terpisah recovery report rate
  pasca sleep/wake belum dijalankan.
- **`tranhalconfig` (terbuka, userspace/SELinux):** `222` AVC & `audit_lost:
  21` ([`TRACKER.md` §5.5](TRACKER.md#55-tranhalconfig--userspacesepolicy)).
- **Patch kernel `firmware_load` (6.18-lts):** bypass penuh untuk pembacaan
  firmware kernel dan fallback loader **PASS boot normal** pada
  `6.18.65-android17-6-g15b092a2c7fb-rama982-4k` (laporan pengguna,
  1 Desember 2026). Pemeriksaan `dmesg` khusus `mali_csffw`/`haptic_ram`
  belum dilampirkan; AVC userspace lain tetap terpisah.
- **`6.12` belum dibangun & diuji ulang** sejak commit disamakan.
- **SensorHub Transsion, CWB ALS, Elliptic Proximity, CAM_CAL OTP & OIS (`964a8422777a`..`bc0a9b5e493d`, vendor `8e261b8`..`5233535` / `6.12` `854c59fc8c23`..`f62f200a4f93`, vendor `7d7e0bd`..`b57dfb8`):**
  uji live v3–v7 (`vendor_boot` `72042d23b9b2f82b193ea639131abc4e`,
  `vendor_dlkm` v7 `0fe650472def6b0c523e07854453c8b1`) **PASS** untuk
  enumerasi 25 sensor, capture CWB RGB live, IPI `cmd = 12`/`13`, kompensasi
  OLED ALS (`32–35 lux` stabil), 2x siklus Doze/AOD (`underrun_cnt=0`),
  **`Elliptic Proximity` (`AP 80`)** (`/dev/elliptic0`, `0` `Unsupport mixer
  ctl`, event nyata `5.00` ↔ `0.00` terverifikasi di `dumpsys sensorservice`
  dan uji manual), pembacaan penuh **CAM_CAL OTP (`X6871_CAM_CAL_QUERY` +
  `X6871_CAM_CAL_READ` `ret=0x0` untuk `3A_GAIN` / `SHADING_TABLE` /
  `PDAF`, `0` `ERR_NO_PDAF`)**, serta **OIS OTP `0xc0306911` + `dw9828`
  (`AP 73`, `gyro_gain_x=12035, gyro_gain_y=11409`, `2.421` event / `~250 Hz`
  saat preview) + SCP `700 MHz`**.
  Uji live & uji otomatis ADB v8 (`b6cc7bc0b92c` + `bc0a9b5e493d`,
  `vendor_boot_a` `ac34755c981d8fa00bbef99e0dd19ee6`, `vendor_dlkm_a`
  `c0544c18606b40952b2be869bc56c81f`, `odm_dlkm_a`
  `06ff802d6247f783706b1ef7847cca12`) **PASS di device** untuk boot penuh
  (`506` modul, `25` hardware sensor, `0` UBSAN/Oops/`hung_task`/EMIMPU/
  MIUMPU/`rcu_preempt`), `/proc/rgb_screeninfo` mode `0666` (`-rw-rw-rw-`,
  baca non-root OK, `0` AVC `proc_rgb_screeninfo`), verifikasi kanal murni
  R/G/B (`bl=4095`: `5:232:38:4` / `5:71:239:33` / `5:65:45:245`), siklus
  layar mati penuh (`Display State=OFF`, `brightness=0` → `5:0:0:0`) → AOD
  (`Dozing`, `5:1:1:1`) → bangun penuh (`Awake`, `5:13:10:8`), serta Camera
  Foto + Video otomatis (`afState=2` `isFocused=1`, OIS OTP `12035`/`11409`,
  SCP `175 → 700 → 175 MHz`, foto `237.399` B JPEG & video `16` MB MP4
  bersih tanpa hang stream-off).
  Sisa uji terbuka: penilaian subjektif/genggam tangan pengguna atas
  **kecepatan fokus PDAF/AF dan stabilisasi fisik OIS** di Camera, serta
  *deep suspend* penuh (`Asleep`) tanpa kabel USB.
  Lihat [`TRACKER.md` §5.11](TRACKER.md#511-sensorhub-transsion--hasil-uji-live-dan-gap-porting)
  dan [`SENSORHUB-PLAN.md` (arsip)](../archive/6.18/SENSORHUB-PLAN.md).
- **SensorHub hardening v10 (`14239d347358`, `0866ffd4ec29`, `0ef1be65910c`):**
  **PASS live parsial (2 Des 2026).** `/proc/tran_sensor_stats` dan
  `/proc/hf_manager_stats` aktif; HWC ioctl valid `ret=0`, length invalid
  `-EINVAL`; state monitor init/poll/stop/destroy `ret=0` dengan
  `type=5 state=1`; CWB `active=1`, `cwb_rgb_tx`/`brightness_tx` sukses tanpa
  fail; `dmesg` tanpa `cmdq_sec_pkt_wait_complete`, `hung_task`, `UBSAN`,
  `Oops`, `invalid cwb`, atau `WARNING: CPU`. `nv_store=3` tetapi
  `nv_restore=0` karena SCP recovery belum dipicu; fallback CWB gagal
  registrasi juga belum diuji. Setelah SCP recovery, `dmesg` harus memuat
  `transceiver restored 3 NV block(s) type=5`.
- **Observasi `WARNING: CPU` non-SensorHub saat uji kamera:**
  - *(v3)* `mtk_ccd_remoteproc` (`__file_ref_put_badval` saat
    `mtk_cam_ctx_stream_off` pasca `mtk_ctx_watchdog_stop: complete timeout`)
    dan `scheduler` (`deactivate_task`/`dequeue_task_rt` di
    `drain_rq_cpu_stop` / `migration/2`) — `0` kemunculan saat uji v8.
  - *(v8, transisi Foto → Video)* `mtk_cam_vb2_buf_prepare+0x1c0/0x1d4
    [mtk_cam_isp]` (`videobuf2-core.h:1231` `WARN_ON_ONCE` setelah `plane
    size is too small:15122432<24000000`; `vb2_set_plane_payload()` meng-clamp
    aman dan perekaman Video tetap berhasil).
  Detail ada di [`TRACKER.md` §5.11](TRACKER.md#511-sensorhub-transsion--hasil-uji-live-dan-gap-porting).
- **Known limitation / skip:** ADSP (`disabled` di DTB stock), wrapper
  `fpsgo`/`trans_sched`, dan TEE/Widevine (`DRM Info` & DRM playback dilewati).

## Status Subsistem Saat Ini

| Subsistem / Area | Status | Keterangan |
|---|---|---|
| Boot GKI 6.18 + TWRP (touch Goodix & vibrator) | **PASS di device** | Memakai policy TWRP `kernel` permissive di `vendor_boot` (`test12`/`test13-clean`) |
| Boot Android + SELinux `firmware_load` | **PASS di device (patch kernel lts)** | Boot normal dengan `6.18.65-android17-6-g15b092a2c7fb-rama982-4k` tanpa patch policy `system`/`vendor`; patch melewati `firmware_load` untuk firmware kernel dan fallback loader ([SELINUX-6.18.md](../guides/SELINUX-6.18.md)) |
| Single Boot Image (`initramfs_last` + 2-fase DLKM) | **PASS fresh boot live & TWRP (jalur utama `6.18-lts`)** | Metode standar built-in `initramfs_last` (`ramdisk_size = 0`, `64 MiB` padding `boot_a`, `zstd -19 -T0`, fix `path_on_real_fs()` `89065264eb5cf7ea55c36dec65927d46`): `stage1` `317` & `stage2` `16` (`sb=0xe0f5e1e2`, `127 ms`) `0 failed`, `507` modul aktif, `0` error `conninfra.cfg`/`Get conf fail`, Wi-Fi & BT langsung normal sejak fresh boot, serta **TWRP/Recovery PASS** (laporan pengguna, 5 Des 2026; [SINGLE-BOOT-PLAN.md](SINGLE-BOOT-PLAN.md)) |
| Wi-Fi & Bluetooth (`conninfra`) | **PASS di device** | Berfungsi setelah allow `connsys_vendor_file` (`firmware_load`) |
| Audio (`mt6895-mt6368`, FS1599) | **PASS di device** | Fix 17 link DPCM dua arah di `mt6895-mt6368.c`; speaker & amplifier aktif |
| Touch (`gt9916_common` + `adaptive-ts`) | **PASS di device** | `~352–354 Hz` (`getevent -lt`), `/proc/report_rate_switch`, `/proc/tp_report_rate_switch`, `/proc/border_suppression`, `/dev/tppolldrv`, `vendor.hardware.trantp-service`, dan `charger mode in/out` + `resume restore charger mode` PASS (`004169f83006`..`80f4abf529e2`, `0` error kirim); recovery sleep/wake pada `report_rate_switch=1` belum diukur terpisah |
| APU IOMMU + MIUMPU/RCU stall | **PASS di device** | `mtk_iommu_hw_program()` saat resume RCX (`6ebc4934a74a`) + hook stage-1; `0` `[MIUMPU]srinfo_r 3`, `EMIMPU`, maupun RCU stall di `6.18.65` |
| Video V4L2/H.264/VENC, Kamera & AIE | **PASS di device (pemantauan intermiten foto hitam berlanjut)** | `priv == NULL` (`050d89c`/`41f442c`/`29ba44c`), AIE `96f4120` (`STREAM STOP` bersih), kamera `s5khm6sx_mipi_raw`, flashlight `ocp81375_v4l2`, VENC `1920x1080@30fps` PASS (`0` Oops/`MTK_V4L2_ERR`), dan orientasi makro/depth `gc02m3*` (`0f7a30c`) PASS di perangkat (3 Des 2026). Fix paritas stock `s5khm6sx` + `mtk-mml` (`6ed2725` + `ea5ef71e55c9`, `74b946598b03409e488fc94563fc1444`) **boot PASS dan belum muncul foto hitam** (laporan pengguna, 6 Des 2026); pemantauan jangka panjang berlanjut |
| Thermal LVTS (`soc_temp_lvts`) | **PASS di device** | Tabel 25 sensor stock (`cbabf0ea8c34`); `0` `Failed to register lvts tz`, `40` thermal zone aktif (`soc_max` `59.5°C` -> `72.6°C`; `apu2` `No data available` saat idle; `camera0..4` belum didaftarkan `imgsensor`) |
| DPE `v4l2_fh` & CMDQ `vote mminfra` | **PASS di device** | `b83dca0` (`0` `v4l2_open` WARN, `[DPE]DPE open`/`release` bersih) & `a71cfd2` (`0` `vote mminfra on err`) |
| Video VP8 / VP9 / AV1 | **PASS di device** | `213a184315ef` + `a719a23cee6d` + `ac2e63fe0411` (`VDEC_VP8 = 5`); VP9 (`25` sesi s.d. `1080x1920`), VP8 720p (`c2.mtk.vpx.decoder`, 120/120 frame, `132.0 fps`), dan AV1 720p/1080p (`c2.mtk.av1.decoder`, 120/120 frame, `228.0 / 110.5 fps`) PASS (`0` error) |
| Display dual-pipe (`mediatek_drm_v1` & `panel-rm69220`) | **C3D boot PASS; fix panel PASS (10+ reboot TWRP tanpa half-tint)** | C3D (`ac19f94d5e3e` / `b0786849b492`) boot `6.18.65` PASS (`0` `skip flip`/`SRAM config`/`flush failed`); fix `panel-rm69220` pasca reboot TWRP (`175efc9f11d7` / `175263d9b928`) terverifikasi pada 10+ reboot dari TWRP tanpa layar setengah hijau/biru (laporan pengguna, 3 Desember 2026) |
| Error minor kernel | **4 fixed (2 PASS, 2 belum dicek `dmesg`); 9 skip** | `kthread_run_worker()` (`7d92fc24ce41`) & `/proc/mtk_typec` (`112de113630b`) PASS; `spmi-mtk-pmif` (`efe9fd0a24e5`) & `tc_gauge` (`c57b6faadd68`) masuk `ce7029e8c275`, belum dicek di `dmesg` boot awal; 9 item lain paritas stock/userspace |
| Stabilitas jangka panjang | **Fix terpasang (`ce7029e8c275`); 3 hari tanpa hang & >10 reboot TWRP** | Hang senyap 29 November 2026 (`39m22s`) pada build `gc985884f48da`; 4 fix scheduler/`task_turbo` (`6fbdc0abdbe2`..`ce7029e8c275`) sudah dibuild (`8/8` KMI/ABI). Tiga hari pemakaian (30 November–3 Desember 2026) tanpa hang berulang meski >10 reboot TWRP; akar masalah pasti belum dibuktikan dan uptime kontinu tidak diukur ([TRACKER §5.10](TRACKER.md#510-stabilitas-hang-senyap-29-november-2026)) |
| SensorHub Transsion (`hf_manager`, brightness sync, NV restore, CWB, OIS, ultrasound) | **CWB R/G/B + `bl=0` + ALS OLED + `Elliptic Proximity` + CAM_CAL OTP + OIS `dw9828`/`700 MHz` + hardening v10 PASS live parsial; sisa uji fisik fokus/OIS, deep suspend, & restore NV pasca SCP recovery** | Uji live v3–v8 (`02eb46721357`..`bc0a9b5e493d`, vendor `5233535`) & hardening v10 (`0ef1be65910c`, vendor `0f7a30c`, `vendor_boot` `aaaec5e73459a4cef91f59b1435a81af`, `vendor_dlkm` `9af8c5da91e3bbaed9fd09681f00d50d`): `25` h/w sensor, CWB RGB murni R/G/B (`5:232:38:4` / `5:71:239:33` / `5:65:45:245`), siklus layar mati `bl=0` (`5:0:0:0`) → AOD → bangun, `/proc/rgb_screeninfo` `0666`, **`Elliptic Proximity` PASS** (`/dev/elliptic0`, `5.00` ↔ `0.00`), **`X6871_CAM_CAL_READ` PASS** (`ret=0x0` untuk `3A_GAIN`/`SHADING_TABLE`/`PDAF`), **OIS OTP & `dw9828` PASS** (`12035`/`11409`, `~250 Hz`, SCP `700 MHz`), serta v10 `/proc/tran_sensor_stats`, `/proc/hf_manager_stats`, HWC ioctl valid/invalid, dan state monitor PASS (`nv_store=3`, `nv_restore=0` belum dipicu SCP recovery) ([`TRACKER.md` §5.11](TRACKER.md#511-sensorhub-transsion--hasil-uji-live-dan-gap-porting)) |
| `tranhalconfig` | **Terbuka (userspace)** | Service/sepolicy vendor belum aktif (`222` AVC di `dmesg`, `audit_lost: 21`) |
| ADSP / `fpsgo`/`trans_sched` / TEE Widevine | **Known limitation / skip** | ADSP disabled di DTB stock (`total 0` core; early boot `t=5.77s` mencatat 1x `adsp_system_bootup fail ret(-14)` + 80x `invalid cid` lalu berhenti); `trans_sched`/`fpsgo` wrapper tanpa source; TEE/Widevine isu provisioning/TA (di-skip) |

## Riwayat Uji Terverifikasi (25 November–5 Desember 2026)

- **Uji pengisian PD/PPS 68 W (5 Desember 2026):** build single-boot
  `b8d8b3d9ecc093cc2548263daa3e603e` (`kernel_commit` `750173b9` + vendor
  `0f7a30c`; `srcversion` `tc_hl7139a` di perangkat
  `12ABFC3BC23222209A99D6C` cocok dengan stage single-boot) **terukur ~22 W,
  di bawah stock (>30 W)**. Adaptor PD 68 W (PDO `20 V/3,35 A` ≈ 67 W + PPS
  APDO) terdeteksi `USB_DCP`, `sink vbus 9460 mV 2000 mA`, algoritma
  `PE50_PPS`, `chg_type=10` (`TRAN_USB_TYPE_PD_PPS`), VBUS ~`9,1 V` / IBUS
  ~`1,3–1,5 A`, baterai ~`4,49 V` / `2,2 A` (75–78 %, `41,7 °C`).
  `chg_speed=2` (MID) dan `tpcb 45 °C` → `tpcb_curlmt_1=2600` → `ita=2000 mA`
  (~22 W). Menulis `1:1` ke `/sys/devices/platform/charger/chgspeed_ctl`
  menaikkan daya ke ~30 W (tabel HIGH `tpcb_curlmt_0` di 45 °C →
  `ita=3600 mA`, ~34–40 W); perbaikan permanen mengikuti jalur stock
  `persist.sys.mutilelvel.charge`/service. Jalur TFCP/RFC tidak dipakai
  adaptor PD. **Validasi charger ori 45 W TFCP ditunda** karena identitas
  adaptor uji belum dikonfirmasi.
- **Uji orientasi kamera makro/depth `gc02m3*` (3 Desember 2026):** fix
  `IMAGE_HV_MIRROR` (`0f7a30cc7da5` / `6.12` `78ddc2f`) sudah diuji di
  perangkat dan hasilnya aman; hasil bidikan/pratinjau makro/depth tidak
  lagi terbalik 180° (laporan pengguna, perangkat harian single-boot v2
  `6.18.66` `89065264eb5cf7ea55c36dec65927d46`). `6.12` tetap belum
  dibangun/diuji ulang.
- **Uji harian tiga hari & reboot TWRP (3 Desember 2026):** perangkat
  harian `6.18.65` (`ce7029e8c275`) lalu single-boot v2 `6.18.66`
  (`89065264eb5cf7ea55c36dec65927d46`) dipakai tiga hari sejak fix
  (30 November–3 Desember 2026) tanpa hang senyap berulang meskipun
  perangkat di-reboot >10 kali dari TWRP; fix `panel-rm69220`
  (`175efc9f11d7` / `175263d9b928`) juga tidak lagi menampilkan layar
  setengah hijau/biru pada 10+ reboot tersebut (laporan pengguna). Akar
  masalah pasti hang 29 November belum dibuktikan dan uptime kontinu tidak
  diukur karena reboot.
- **Uji boot live & TWRP Single Boot Image metode `initramfs_last` (`6.18.66`, 2–5 Desember 2026):**
  prototipe awal (`8a71e52be9968e39a51091b1441df744`) dan varian `64 MiB` v1
  (`bd16d210947ba9c8b67289d85d5786b7`) **PASS boot normal di atas modul stock
  `6.12`**, namun uji fresh boot v1 mengungkap race `6 ms` Fase 2 terhadap
  salinan `/vendor/firmware/conninfra.cfg` di ramdisk OrangeFox. Setelah fix
  `path_on_real_fs()` (`077caf9`), **v2 (`89065264eb5cf7ea55c36dec65927d46`)
  PASS uji fresh boot live ADB** (`stage1` `317` & `stage2` `16` modul,
  `sb=0xe0f5e1e2`, `127 ms`, `0 failed`, `507` modul aktif, `0` error
  `conninfra.cfg`/`Get conf fail`, Bluetooth `State: ON` `crashed 0 times`,
  Wi-Fi `wlan0` langsung normal) serta **PASS uji TWRP/Recovery** (laporan
  pengguna, 5 Desember 2026). Eksperimen separated `--ramdisk` dihentikan
  setelah analisis biner `preloader.img`/`lk.img` membuktikan batas keras
  `mb_ramdisk = 64,00 MiB` (`0x4000000`) dan konflik `LZ4_LEGACY` `vendor_boot`
  stock tanpa terminator `0x00000000` pada `unlz4()`. Single `boot.img`
  ditetapkan sebagai jalur utama `6.18-lts` dan 5-image sebagai legacy/fallback
  ([`SINGLE-BOOT-PLAN.md`](SINGLE-BOOT-PLAN.md)).
- **Uji live SensorHub hardening v10 (`0ef1be65910c` + `0f7a30c`, 2 Desember 2026):**
  `vendor_boot_a` `aaaec5e73459a4cef91f59b1435a81af`, `vendor_dlkm_a`
  `9af8c5da91e3bbaed9fd09681f00d50d`, `odm_dlkm_a`
  `06ff802d6247f783706b1ef7847cca12` (`0` `cmdq_sec_pkt_wait_complete`,
  `hung_task`, `UBSAN`, `Oops`, `invalid cwb`, maupun `WARNING: CPU`)
  **PASS live parsial**: `/proc/tran_sensor_stats` dan
  `/proc/hf_manager_stats` (`0600`) aktif; HWC ioctl valid `ret=0` dan
  `length=2` ditolak `-EINVAL`; state monitor `init/poll/stop/destroy`
  `ret=0` (`type=5 state=1`); CWB `active=1` (`cwb_enable ok=1 fail=0`,
  `brightness_tx ok=49 fail=0`, `cwb_rgb_tx ok=3628 fail=0`,
  `hwc_cwb ok=6 fail=0`, `nv_store=3`); `nv_restore=0` karena SCP recovery
  belum dipicu, dan fallback CWB gagal registrasi belum diuji.

- **Uji live SensorHub/CWB v8 (`bc0a9b5e493d` + `5233535`, 1 Desember 2026):**
  `vendor_boot_a` `ac34755c981d8fa00bbef99e0dd19ee6`, `vendor_dlkm_a`
  `c0544c18606b40952b2be869bc56c81f`, `odm_dlkm_a`
  `06ff802d6247f783706b1ef7847cca12` (`506` modul, `25` sensor, `0`
  UBSAN/Oops/`hung_task`/EMIMPU/MIUMPU) **PASS**: `/proc/rgb_screeninfo`
  mode `0666` (`stype:r:g:b`, baca non-root OK, `0` AVC), uji kanal murni
  R/G/B (`bl=4095`: `5:232:38:4` / `5:71:239:33` / `5:65:45:245`), siklus
  layar mati `bl=0` (`5:0:0:0` → AOD `5:1:1:1` → bangun `5:13:10:8`), serta
  Camera Foto (`237.399` B JPEG) + Video (`16` MB MP4, AF `afState=2`, OIS
  `12035`/`11409`, SCP `700 MHz`) dengan `1x` `WARNING: CPU` non-fatal
  `mtk_cam_vb2_buf_prepare` saat transisi Foto → Video.

- **Uji live SensorHub v7 (`ff447152c5ca` + `5233535`, 1 Desember 2026):**
  `vendor_dlkm_a` `0fe650472def6b0c523e07854453c8b1` (`506` modul, `/dev/elliptic0`
  aktif, `0` UBSAN/`hung_task`/`Oops`/`rcu_preempt`/`MIUMPU`) memverifikasi
  pembacaan penuh OTP kamera dan streaming OIS `dw9828`:
  (1) `X6871_CAM_CAL_QUERY` (`0xac306914`) lolos sehingga HAL memanggil
  `X6871_CAM_CAL_READ` (`0xec30690f`) dan `x6871_cam_cal_read()` (`sid=6870`)
  mengembalikan **`0x0`** (`CAM_CAL_ERR_NO_ERR`) untuk `cmd=3` (`3A_GAIN`,
  AWB+AF), `cmd=2` (`SHADING_TABLE`, LSC), dan `cmd=4` (`PDAF`), dengan `0`
  kemunculan `ERR_NO_PDAF` (`cmd=0` `MODULE_VERSION` mengembalikan `0x1`,
  paritas stock `tbl[0].Include=0`); (2) `x6871_cam_cal_read_ois()` membaca
  `0x3716`, `SensorProviderService` mengirim `value=12035`/`11409` ke
  `transceiver_config(type=73)`, `transceiver_enable(73, en=1)` mengaktifkan
  OIS dengan SCP di `cur=700MHz, expect=700MHz, kernel=700MHz`, dan
  `hf_manager_report_event` mencatat **`2.421` event OIS (`type=73`)**
  selama preview `~9,68 s` (`4 ms` / `~250 Hz`) dengan konvergensi hall loop
  tertutup; uji fisik fokus & OIS menunggu konfirmasi manual pengguna.
  *(Pre-existing di luar SensorHub: 2 boot warning `regulator`/`mtk_scpsys` +
  `WARNING: CPU` `mtk_ccd_remoteproc` `__file_ref_put_badval` saat stream-off.)*

- **Uji live SensorHub v6 (`ff447152c5ca` + `2bdddd8`, 1 Desember 2026):**
  `vendor_dlkm_a` `786a4acda126bafdcd3693bc9389d323` (`506` modul, `0`
  UBSAN/`hung_task`/`Oops`) **PASS** untuk **OIS OTP (`0xc0306911`)**:
  `x6871_cam_cal_read_ois()` membaca 4 byte dari `0x3716`,
  `transceiver_config(type=73)` mengirim **`gyro_gain_x=12035` (`d3`)** dan
  **`gyro_gain_y=11409` (`d4`)** ke `dw9828`, dan SCP naik ke `700 MHz`.
  Sesi ini sekaligus mengungkap penyebab tersisa `CamCalCamCal: Return
  ERROR ERR_NO_PDAF`: `X6871_CAM_CAL_QUERY` (`0xac306914`) dipanggil sebelum
  `sensor_id` diset (`sid=0x0`) sehingga `x6871_cam_cal_matches(pdata, 0)`
  mengembalikan `-EPERM` dan HAL melewati `X6871_CAM_CAL_READ`
  (`0xec30690f`). Diperbaiki di v7 (`5233535` / 6.12 `b57dfb8`,
  `vendor_dlkm.img` `0fe650472def6b0c523e07854453c8b1`, **belum di-flash**).

- **Uji live SensorHub v5 (`ff447152c5ca` + `8e261b8`, 1 Desember 2026):**
  `vendor_dlkm_a` `405d27f8b5d357f81cb990cf67cb6ad6` (`506` modul) **PASS**
  untuk **`Elliptic Proximity` (`AP 80`)**: `elliptic_ultrasound.ko` termuat
  (refcount `3`), `/dev/elliptic0` dan `/dev/elliptic1` terbentuk
  (`u:object_r:sensors_device:s0`), `[ELUS] Opened device elliptic0`, `0`
  `Unsupport mixer ctl`, event nyata `5.00003` (FAR) ↔ `0.000000` (NEAR)
  tercatat di `dumpsys sensorservice` dan terkonfirmasi pada uji manual
  pengguna. Untuk fokus & OIS, kprobe pada `x6871_cam_cal_read_ois+0x130`
  dan dump langsung `/dev/camera_eeprom0` membuktikan header `0x0001` pada
  unit S5KHM6SX asli berisi `0x00000000` (bukan template `0x010b00ff`)
  sehingga `x6871_read_header()` menolak seluruh bacaan OTP (`OIS`, `AF`,
  `PDAF`, `AWB`, `LSC`) meski seluruh checksum EEPROM valid (`AWB 0xb3`,
  `LSC 0xa5`, `PDAF 0x0d`, `AF 334..744`). Diperbaiki di v6 (`2bdddd8` /
  6.12 `962b812`, `vendor_dlkm.img` `786a4acda126bafdcd3693bc9389d323`,
  **belum di-flash**). Catatan non-SensorHub: `WARNING: CPU` `mtk_ccd_remoteproc`
  `__file_ref_put_badval` (isu terbuka sejak v3) kembali teramati saat
  `mtk_cam_ctx_stream_off`.

- **Uji live SensorHub v4 (`1ec1b647e9c3`, 1 Desember 2026):** `vendor_dlkm_a`
  `00e5dfa782e1d90ad9818ae344a1fe14` (`505` modul, `0` UBSAN/`hung_task`/
  `WARNING: CPU`) memverifikasi dua fix v4: (1) `snd-soc-mtk-scp-ultra`
  bebas `scp not support`, membuka `ADDA` + `DL7` (`48 kHz`) + `VUL3`
  (`48 kHz`), dan mengeksekusi transisi `mtk_scp_ultra_engine_state_set()`
  penuh `ON (0) → START (1) → STOP (2) → OFF (3)` (`ret=1, ack_return=2` dari
  SCP); (2) kamera memicu `sensor_control_scp(id=1, val=700)`, menaikkan
  `/proc/scp_dvfs/scp_dvfs_ctrl` ke `cur=700MHz, expect=700MHz, kernel=700MHz`
  dan turun kembali ke `cur=350MHz` (`freq=290`) saat kamera ditutup, dengan
  `dw9828` mengalirkan `830` event (`~250 Hz`). Sesi ini sekaligus
  membuktikan dua celah tersisa yang diperbaiki di v5 (`vendor_dlkm`
  `405d27f8b5d357f81cb990cf67cb6ad6`, **belum di-flash**): kegagalan
  `ioctl(/dev/camera_eeprom0, 0xc0306911)` (`ret=-1`) yang membuat
  `gyro_gain_x/y = 0` pada OIS, dan ketiadaan modul `elliptic-ultrasound.ko`
  (`/dev/elliptic0` + kontrol mixer ALSA `Ultrasound *`) sehingga `Elliptic
  Proximity` belum mengeluarkan event near/far.

- **Uji live SensorHub (`g15b092a2c7fb-rama982-4k`, 1 Desember 2026):**
  modul `sensorhub`/`hf_manager`/`leds_mtk`/`mediatek_drm_v1` termuat;
  `/proc/hf_manager` mendaftarkan sensor `71`, `73`, `80`, `87`, `91`,
  `93`, `99`, dan `104`; ALS melaporkan `38–48 lux` setiap `200 ms` dan
  akselerometer mengalir. Temuan awal: `/proc/rgb_screeninfo` masih nol
  dan action `8` tercatat invalid.
- **Build follow-up SensorHub v1 (1 Desember 2026):** CWB WDMA IRQ wake
  dan filter telemetry action `8` dibangun; uji perangkat **PANIC** dengan
  `UBSAN: array index out of bounds` di `mtk_drm_cwb_monitor_thread`
  (`buf_idx = 3`, `next_idx = 0xfffffffe`).
- **Uji live SensorHub/CWB v3 (`02eb46721357`, 1 Desember 2026):** fix
  non-secure CWB LARB/CMDQ (`536205472255` / 6.12 `435809b332c3`) dan demote
  log `[capture]` per-frame (`02eb46721357` / 6.12 `460bb43ebd9c`) lulus
  `8/8` `verify-kmi-abi.py` (`9.877` simbol ABI, `487` modul; `vendor_boot`
  MD5 `72042d23b9b2f82b193ea639131abc4e`, `vendor_dlkm`
  `c7f198d51306bb85eb883f1ded21479c`, `odm_dlkm`
  `21e72d8d1b6cbbe72e58039de3e9503b`). Uji live di perangkat (`505` modul,
  uptime teramati `5 min`): `/proc/rgb_screeninfo` dinamis sesuai konten
  layar (`68:82:109:5` ↔ `64:78:106:5` ↔ `0:0:0:5`), IRQ WDMA pipe kiri &
  kanan serempak (`+62..73 Hz`), `underrun_cnt=0`, `0` UBSAN, `0`
  `hung_task`/`blocked for more than`/`cmdq_sec_pkt_wait_complete`, `0`
  `invalid sensor event`, `0` flood `[capture]` (hanya `17` baris setup
  awal), OIS `sensor:73` teraktivasi/nonaktif via Camera HAL, dan
  `scp core0 sleep count` tetap naik normal (`+49` sleep per 2 detik).
  Di luar SensorHub, sesi uji kamera mencatat 2 `WARNING: CPU` terpisah
  (`mtk_ccd_remoteproc` `__file_ref_put_badval` dan `scheduler`
  `drain_rq_cpu_stop`)
  ([`TRACKER.md` §5.11](TRACKER.md#511-sensorhub-transsion--hasil-uji-live-dan-gap-porting)).
- **Build follow-up SensorHub v2 (1 Desember 2026):** guard `buf_idx`
  callback ditambahkan (`b1cd5d98a255` / 6.12 `08def58c8ac0`);
  `vendor_boot` MD5 `50f57fea1e172df666c072f37d1167ef`, `vendor_dlkm`
  `c7f198d51306bb85eb883f1ded21479c`, `odm_dlkm`
  `21e72d8d1b6cbbe72e58039de3e9503b`; `8/8` `verify-kmi-abi.py`.
  Uji perangkat bebas UBSAN tetapi mengungkap hung-task pada
  `cmdq_sec_pkt_wait_complete()` dan flood log `[capture]` per-frame
  (diselesaikan di v3).
- **Uji live penuh (`g39d19ad1a460`, 25 November 2026):** `0` kemunculan
  `Internal error`, `WARNING: CPU`, `rcu_preempt detected stalls`,
  `[MIUMPU]srinfo_r 3`, `EMIMPU`, maupun `Failed to register lvts tz`. VP9
  (`25` sesi `Init Vdec OK bs VP90` s.d. `1080x1920`), VP8 720p (`132.0 fps`
  surface / `129.4 fps` bytebuffer), AV1 720p/1080p (`228.0 fps` / `110.5 fps`),
  H.264/VENC 1080p@30fps, kamera (`s5khm6sx_mipi_raw`), AIE (`96f4120`),
  flashlight (`ocp81375_v4l2`), DPE `v4l2_fh` (`b83dca0`), CMDQ `vote mminfra`
  (`a71cfd2`), `40` thermal zone (`soc_max` `59.5°C` -> `72.6°C`), touch GT9916
  (`~352–354 Hz` + `charger mode`), `kthread_run_worker()` (`7d92fc24ce41`),
  `/proc/mtk_typec` (`112de113630b`), dan PQ C3D (`persist.vendor.sys.pq.disp.c3d.bypass=0`)
  terverifikasi berjalan dengan `0` error.
- **Build pertama fix panel (`c985884f48da`, pin `c22205f6c5bc`):**
  `vendor_boot.img` `56f9d11ba8a44c348d96de2b8cabdc43` (`9.877` simbol ABI,
  `8/8` `verify-kmi-abi.py`) menjadi build pertama yang memuat fix
  `panel-rm69220`.
- **Uji boot proxy execution (`gc985884f48da`, 28–29 November 2026):**
  `vendor_boot` `2b0728cc9b7b5ff1f6603fa4cb990dc7`, `vendor_dlkm`
  `54283b9f32b0f25a7f5a075f7235f834`, dan `odm_dlkm`
  `5a7163405eecdd5139ee4c4a9ba05e4e` (`8/8` PASS) boot penuh ke Android (`505`
  modul termuat, `sys.boot_completed=1`, `vendor.all.modules.ready=1`, `0`
  `WARNING:`/`Oops` baru), lalu sistem hang senyap setelah `39m22s`
  (`t=2362.409636`, boot `00:31:48` WIB; long-press `01:14:23` WIB hanya `193`
  detik setelah hang, di bawah timeout `hang_detect` `300` detik). Tindak lanjut
  ada di [`TRACKER.md` §5.10](TRACKER.md#510-stabilitas-hang-senyap-29-november-2026).

## Ringkasan Fase

| Fase | Status | Catatan |
|---|---|---|
| 0 — Manifest, branch, workspace | **Selesai** | Workspace 6.18 terisolasi dari baseline 6.12 (`local_manifest-6.18.xml`) |
| 1 — Kleaf/MGK + device tree 6.18 | **Selesai** | Kernel `6.18.32` (`android17-6.18-2026-09_r13`), target `mgk_64_k618` |
| 2 — Codemod API 6.13–6.18 | **Selesai** | Build penuh 546 `.ko` berhasil |
| 3 — Milestone `vendor_boot` | **Selesai** | 221 modul (tanpa `mkp.ko`), `emi-mpu-hook-v1.ko` di stage-1 |
| Gerbang boot #1 | **Lulus** | TWRP PASS (touch + vibrator); boot sistem PASS setelah patch SELinux; Wi-Fi/BT PASS |
| 4 — DLKM berat | **Selesai** | Sched, Mali, WLAN, cam/vcodec/audio |
| 5 — Repack + verifier 8 gerbang | **Selesai** | 8/8 PASS, 488 modul runtime (`221` + `210` + `57`) |

## Komposisi Build & Verifikasi 8 Gerbang

- **Target build:** `//kernel_device_modules-6.18:mgk_64_k618_customer_modules_install.user`
- **Staging penuh:** `549` `.ko` pada v5 (`380` device OOT + `39` vendor OOT + `130` GKI, termasuk `elliptic-ultrasound.ko`); `548` `.ko` (`547` unik) pada pin `6.18-lts` `c22205f6c5bc` v0–v4; `547` `.ko` (`129` GKI) pada set uji live `g39d19ad1a460`; `546` `.ko` (`128` GKI) pada baseline `r13`
- **Set runtime:** 488 `.ko` = **221** `vendor_boot` (tanpa `mkp.ko`) + **210** `vendor_dlkm` (`+1` `elliptic-ultrasound.ko`) + **57** `odm_dlkm`
- **Verifier (`tools/verify-kmi-abi.py --kver 6.18`):** **8/8 PASS** pada kedua profil (0 mismatch CRC, 0 impor `vmlinux` non-KMI, 0 kolisi `CONFIG_MODULE_SIG_PROTECT`, 0 unresolved symbol):
  - Baseline default `r13` (`6.18.32-android17-5-gecdaacc9a0ee-4k`, KMI 5): `abi.stg` `9.593` simbol.
  - Profil uji `6.18-lts` (KMI 6): `abi.stg` `10.030` simbol pada pin `8822b8a9b90c` (`6.18.66`, `g2b579a354616`), `9.877` simbol pada pin `c22205f6c5bc` (`6.18.65`, `gc985884f48da`/`g15b092a2c7fb`), dan `9.843` simbol pada set teruji live penuh awal (`g39d19ad1a460`).

## Perintah kerja

Untuk panduan lengkap lingkungan, repack, dan konfigurasi `X6871.config`, lihat
[`BUILD.md`](../guides/BUILD.md).

```bash
cd "$HOME/x6871-6.18/ws"

# build profil utama 6.18-lts (modul + GKI lokal)
KVER=6.18 OUT_DIR="$PWD/out_bazel_6.18_lts" \
  "$HOME/x6871-kernel-manifest/build.sh" user
KVER=6.18 OUT_DIR="$PWD/out_bazel_6.18_lts" \
  "$HOME/x6871-kernel-manifest/build.sh" gki

# kemas single boot.img (jalur utama, 64 MiB)
"$HOME/x6871-kernel-manifest/tools/build-single-boot.sh" \
  --out "$HOME/x6871-out/boot-single-6.18-lts-rama982.img"

# verifikasi akhir 8 gerbang (mandiri untuk single-boot, tanpa repack 5-image)
cd "$HOME/x6871-kernel-manifest"
./tools/verify-kmi-abi.py --kver 6.18 --strict-vermagic \
  --ws "$HOME/x6871-6.18/ws" \
  --out-dir "$HOME/x6871-6.18/ws/out_bazel_6.18_lts" \
  --single-boot-dir "$HOME/tmp/single-boot-work/stage/rd/lib/modules"
```

## Catatan risiko

- `X6871.config` menonaktifkan simbol config yang **namanya dipakai bersama**
  Kconfig in-tree dan OOT (`clk-*`, `pinctrl-*`). Target OOT tetap dibangun
  karena tidak memakai `kconfig`/`defconfig`, namun setiap perubahan config wajib
  melewati 8 gerbang `verify-kmi-abi.py` dan uji boot.
- Jangan pernah mencampur image KMI 6 (6.12) dengan image 6.18.
- `kernel-6.18` / `common` **tidak boleh diedit** untuk adaptasi modul; seluruh
  adaptasi berada di device modules, vendor modules, atau overlay manifest
  (pengecualian sementara hanya untuk profil uji `6.18-lts`: `setup.sh`
  menerapkan satu patch SHA-gated
  `patches/common-6.18-selinux-firmware-load-compat.patch`).
- Profil `6.18-lts` memakai patch kernel `firmware_load` agar policy Android 16
  tidak perlu diubah; kernel 6.18 lain tetap memerlukan patch policy
  ([`SELINUX-6.18.md`](../guides/SELINUX-6.18.md)).

## Dokumen 6.18 terkait

- [`TRACKER.md`](TRACKER.md) — analisis akar masalah, bukti log, commit fix, dan *known limitation*
- [`COMMIT-AUDIT.md`](COMMIT-AUDIT.md) — audit statis commit porting 6.12 & bringup 6.18 pada modul OOT
- [`API-AUDIT.md`](API-AUDIT.md) — audit perubahan semantik API 6.13–6.18 dan scan KCFI
- [`SENSORHUB-RE.md`](SENSORHUB-RE.md) — hasil analisis RE `sensorhub` Transsion (`mediatek,tran_sensor`) dan kelayakan porting X6871
- [`SINGLE-BOOT-PLAN.md`](SINGLE-BOOT-PLAN.md) — arsitektur & panduan Single Boot Image `6.18-lts` (metode standar built-in `initramfs_last`, loader 2-fase in-kernel, dan batas `preloader`/`lk`)
- [`PMX110-REFERENCE.md`](../archive/6.18/PMX110-REFERENCE.md) — arsip referensi biner `.ko` OPPO PMX110 (MediaTek 6.18, Fase 2)
- [`SELINUX-6.18.md`](../guides/SELINUX-6.18.md) — patch policy SELinux `firmware_load`
- [`PLAN-INITIAL.md`](../archive/6.18/PLAN-INITIAL.md) — arsip rencana awal Fase 0–5
- [`BRINGUP-LOG.md`](../archive/6.18/BRINGUP-LOG.md) — arsip kronologi bringup `test1`–`test13`, analisa MIUMPU/APU, dan regresi audio DPCM
- [`SENSORHUB-PLAN.md`](../archive/6.18/SENSORHUB-PLAN.md) — arsip rencana & catatan penerapan bertahap `sensorhub` Transsion (Tahap 1–3, hardening v10)
