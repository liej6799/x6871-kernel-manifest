# Rencana Penerapan SensorHub Transsion (`mediatek,tran_sensor`)

Diperbarui: 2026-12-01 (UTC)

> **Status dokumen & batasan verifikasi:** implementasi Tahap 1–3 berbasis analisis ulang `scp.img` (`6.291.456` B, MD5 `a797f979ef275d15e8dbdb23727930fb`, SHA-256 `3645e3a421a87cd773671a3b6e2685122430d4b57db0f6ad469873f500bea52e`) dan HAL stock `X6871-16.3.0.155SP20(OP008PF001AZ)` sudah diterapkan pada `alps-kernel_device_modules` branch `x6871-android17-6.18` (`964a8422777a`..`ff447152c5ca`) dan `alps-vendor_mediatek_kernel_modules` (`8e261b8`..`5233535`), serta disinkronkan ke `x6871-android16-6.12` (`854c59fc8c23`..`22964fe55ed8`, vendor `7d7e0bd`..`b57dfb8`). Build `6.18-lts` v3–v6 **PASS uji live** untuk enumerasi 25 sensor, CWB RGB/ALS OLED, IPI `cmd = 12`/`13`, action `8`, **`Elliptic Proximity`** (`/dev/elliptic0`), dan **OIS OTP `0xc0306911` (`gyro_gain_x=12035, gyro_gain_y=11409`) + SCP `700 MHz`**; build v7 (`5233535`, fix `X6871_CAM_CAL_QUERY` untuk PDAF/AF/AWB/LSC) lulus `8/8` `verify-kmi-abi.py` (`488` modul runtime) dan `3/3` `check-private-structs.py`. Detail bukti uji serta akar masalah ada di [`TRACKER.md` §5.11](TRACKER.md#511-sensorhub-transsion--hasil-uji-live-dan-gap-porting); status uji perangkat terkini, MD5 build terbaru, dan status `6.12` (belum dibangun/diuji ulang) dirawat terpusat di [`STATUS.md`](STATUS.md).
>
> Untuk hasil *reverse engineering* lengkap biner `.ko`, DTBO, dan `scp.img`, lihat [`SENSORHUB-RE.md`](SENSORHUB-RE.md). Untuk status uji perangkat terkini, lihat [`STATUS.md`](STATUS.md).

---

## 1. Hasil Analisa Ulang (`scp.img`, Userspace HAL Stock, & Tree `6.18`)

### 1.1 Verifikasi Ulang `scp.img`
Analisa ulang biner `scp.img` mengonfirmasi kecocokan penuh dengan [`SENSORHUB-RE.md`](SENSORHUB-RE.md):

- **Struktur partisi MKIMG:** `tinysys-scp-RV55_A` (`0x0`, `1.291.776` B / `0x13b600`, FreeRTOS `v10.1.0.1` LLVM RV55), `cert1` (`0x13b800`, `1.733` B), dan `cert2` (`0x13c0d0`, `1.047` B).
- **Driver & sensor terdaftar di SCP:** `stk35f62_als` (`stk3bfx` + `STKLIB` `AutoK mode1` dengan `calcOLEDNoise`, tanpa `stk_max_brightness_val` sehingga fallback skala brightness = `511`), `lsm6dsvq_acc`, `lsm6dsv_temp` (`AP 71`), `dw9828` + `ois_subdev` (`AP 73`), `mmc5603`/`af6133e`, `elliptic_fusion` (`AP 80`), `anti_touch_ultrasound` (`AP 91`), `head_posture` (`AP 93`), `pickup` (`AP 99`), dan `vehicle` (`AP 104`).
- **Handler IPI SCP:** `cmd = 4` (`calibration config`), `cmd = 12` (`transceiver debug`, menerima `len = 4` dengan log `ctrl invalid length` lalu tetap lanjut ke `stk3bfx_als_set_lcm_param`; panjang `8` B disarankan agar bebas log peringatan), `cmd = 13` (`transceiver recv host param` untuk RGB CWB ke `stk3bfx_als_set_cwb_param`), dan `cmd = 14` (no-op).

### 1.2 Verifikasi Userspace HAL Stock (Menutup Prasyarat [`SENSORHUB-RE.md` §7.1](SENSORHUB-RE.md#7-keamanan-hardware-guard-wajib--urutan-porting-bertahap))
Inspeksi langsung biner userspace dari dump firmware stock `X6871-16.3.0.155SP20(OP008PF001AZ)` memastikan prasyarat userspace terjawab:

| Biner Userspace Stock | Ukuran | Temuan Simbol / String Kunci | Kebutuhan Sisi Kernel |
|---|---:|---|---|
| `vendor/lib64/libhfmanager.so` | `85.008` B | Mengekspor `HfManager::sendRGBData(int, uint8_t*, uint32_t)` + `HfManager::controlScreenInfoSensorAidl(int, bool)` (AIDL `vendor.transsion.hardware.screeninfo.IScreenInfo`) dan kelas `HfStateLooper` (`createLooper`, `destroyLooper`, `runLooper`, `stopLooper`, `"state_monitor"`). | Membutuhkan ioctl `0x4008610b` (`_IOW('a', 11, 8 B)`) dan ioctl state monitor `'c' 1..4` (`0x40186301`, `0x6302`, `0xc0186303`, `0x6304`) pada `hf_manager.ko`. |
| `vendor/lib64/hw/sensors.mediatek.V2.0.so` | `383.592` B | Mendaftarkan `android.sensor.ois`, `android.sensor.anti_touch`, `android.sensor.anti_touch_ps`, `android.sensor.head_posture`, `android.sensor.pickup`, `android.sensor.vehicle`, serta `GLSDataProcessor::sendCaliInfoToScp` (`configCalibration`). | Membutuhkan `SENSOR_TYPE_SENSOR_MAX = 106` dan restore NV `cmd = 4`. |
| `vendor/lib64/hw/sensors.elliptic.so` | `259.968` B | HAL proximity virtual ultrasonik (`EllipticSensorHAL_*`). | Membutuhkan sensor `elliptic_fusion` (`AP 80`) lolos dari `sensor_list.c` & `transceiver.c`. |
| `vendor/lib64/libtran_sensorhub_oismgr.so` | `51.816` B | Consumer OIS berbasis sensorhub (`sensorhubOISDrv`). | Membutuhkan sensor `ois` (`AP 73`) lolos dari `sensor_list.c` & `transceiver.c`. |

### 1.3 Audit Partisi, Dependensi Bazel, & Bug CWB di Tree `6.18`
- **Penempatan partisi (`tools/modules.load-6.18` & `tools/dlkm/vendor_dlkm/modules.load`):**
  - `vendor_boot`: `mediatek_drm_v1.ko` (baris 144), `leds-mtk.ko` (baris 152), `leds-mtk-disp.ko` (153), `leds-mtk-pwm.ko` (154).
  - `vendor_dlkm`: `hf_manager.ko` (baris 159), `sensorhub.ko` (baris 160).
- **Bebas *circular dependency* & isolasi header:** `leds-mtk` (`drivers/leds/BUILD.bazel`) hanya bergantung pada `mtk_panel_ext` (bukan `mediatek_drm_v1`) dan deklarasi ekspor brightness ditaruh di `leds-mtk-tran.h` agar `sensorhub` (di `vendor_dlkm`) tidak menarik header `mtk_panel_ext.h`; menambahkan `leds-mtk` dan `mediatek_drm_v1` ke `ko_deps` `sensorhub` tidak mengubah urutan load `vendor_boot`.
- **Cakupan pemakai `hf_manager.h` pada X6871:** Hanya `hf_manager.ko` dan `sensorhub.ko` yang masuk set modul runtime X6871 (`dw9781c`, `dw9781d`, `lsm6dsm_secondary`, dan `mtk_nanohub` tidak ikut di-pack). Seluruh target OOT tetap dikompilasi ulang dalam satu set build agar bebas mismatch layout `struct hf_device` / KCFI.
- **Konfirmasi 3 bug CWB pada `drivers/gpu/drm/mediatek/mediatek_v2/v1/`:**
  1. `mtk_debug.c:1536–1538` (`set_cwb_info_buffer`): dereference `mtk_gem->dma_addr` / `mtk_gem->kvaddr` tanpa pengecekan `IS_ERR_OR_NULL(mtk_gem)`.
  2. `mtk_debug.c:2260` (`mtk_drm_cwb_enable`) & `mtk_debug.c:2311` (`mtk_drm_set_cwb_roi`): fungsi bertipe `bool` mengembalikan `-EINVAL` (terkonversi menjadi `true`) saat `drm_dev` tidak valid.
  3. `mtk_drm_crtc.c:21622` (`mtk_drm_cwb_copy_buf`): `memcpy(tmp, (void *)addr_va, size)` tanpa guard ukuran buffer terhadap kapasitas `.bss` `cwb_buffer` (`49.152` B / `0xc000`).

---

## 2. Batasan Ruang Lingkup

**Diterapkan (aktif di DTBO X6871 `fragment@23` & userspace HAL stock):**
1. Kenaikan `SENSOR_TYPE_SENSOR_MAX = 106`, ioctl `0x4008610b` (`'a', 11`), ioctl state monitor `'c' 1..4`, dan callback `transfer_hwc_cwb_data` pada `hf_manager.ko`.
2. Sinkronisasi brightness 13-bit (`leds-mtk.ko` -> `sensorhub.ko` -> SCP `cmd = 12`).
3. Backup & restore kalibrasi NV ALS/PS lintas SCP recovery (`sensorhub.ko` -> SCP `cmd = 4`).
4. Under-display ALS CWB (`mediatek_drm_v1.ko` <-> `sensorhub.ko` -> SCP `cmd = 13`) beserta 3 guard keamanan wajib di DRM `v1`.

**Di-skip (sesuai [`AGENTS.md`](../../AGENTS.md)):**
- Seluruh telemetri proprietary (`tranlog_local`, `trancare_sensor_sendData` / `libtid`, `tran_aee_notifier_call` / `tnek`, `sensorhub_cloud_engine_*`).
- Jalur DT nonaktif di X6871 (`hall_wq`, `charger_wq`, `tran-360-als-support`, `tran-sar-debug` / `aw_sar_ps_notify`, `tran-disp-notif-support`, `tran-lcm-supplier-info-support` / `cmd = 14`).
- Perubahan pada tree `common` (`kernel-6.18`) maupun `dtb`/`dtbo.img` stock.

---

## 3. Urutan Penerapan Bertahap

Setiap tahap diterapkan sebagai commit terpisah yang *bisectable* di `alps-kernel_device_modules` (`x6871-android17-6.18` dan `x6871-android16-6.12` per `AGENTS.md`).

### Tahap 1 — ABI `hf_manager` (`964a8422777a` / `854c59fc`)

| File Target (`alps-kernel_device_modules`) | Perubahan Spesifik |
|---|---|
| `drivers/misc/mediatek/sensor/2.0/core/hf_sensor_type.h` | Naikkan `SENSOR_TYPE_SENSOR_MAX` menjadi `106` agar 8 sensor `AP 71..104` dari `scp.img` tidak dibuang `sensor_list.c` & `transceiver.c`. |
| `drivers/misc/mediatek/sensor/2.0/core/hf_sensor_io.h` | Tambahkan struct paket & makro ioctl `0x4008610b` (`_IOW('a', 11, 8 B)`) serta state monitor `'c' 1..4` (`0x40186301`, `0x6302`, `0xc0186303`, `0x6304`). |
| `drivers/misc/mediatek/sensor/2.0/core/hf_manager.h` | Tambahkan callback `transfer_hwc_cwb_data` pada `struct hf_device`, `uint8_t state`, `state_report` pada `struct hf_manager`, dan state monitor pada `struct hf_client`, disertai `BUILD_BUG_ON` untuk ukuran paket ioctl. |
| `drivers/misc/mediatek/sensor/2.0/core/hf_manager.c` | Implementasikan ioctl `0x4008610b` (mentoleransi `length == 0` ala biner stock), set `device->state = 1` saat `hf_manager_create()`, serta handler state monitor `'c' 1..4` (`tx_buf` compare-and-exchange pada `0xc0186303`, wakeup di `hf_manager_state_report()`, return `0` + snapshot saat `stop_poll`, dan cleanup di `hf_manager_release()`). |

### Tahap 2 — Brightness `leds-mtk` (`7a0b01a525ed` / `9aa96a31`) & Core `tran_sensor` (`3a51eebcfb71` / `71facc3e`)

| File Target (`alps-kernel_device_modules`) | Perubahan Spesifik |
|---|---|
| `drivers/leds/leds-mtk-tran.h` *(baru)*, `leds-mtk.h`, `leds-mtk.c`, `BUILD.bazel` | Ekspor `g_tran_brightness_level` dan `update_tran_brightness()` (`EXPORT_SYMBOL_GPL`) dengan deklarasi terpisah di `leds-mtk-tran.h`. Di `mtk_set_brightness()` (tanpa mengubah `trans_level` hardware), petakan `max_brightness == 0x13ff` (`0..4095` -> `0..255`, clamp min `1` untuk `2..16`; `4096..5119` -> `256..510`) agar selaras dengan skala `511` di `scp.img`. |
| `drivers/misc/mediatek/sensor/2.0/sensorhub/sensor_comm.h` | Tambahkan `SENS_COMM_CTRL_HOST_PARAM_CMD = 13` setelah `SENS_COMM_CTRL_DEBUG_CMD = 12`. |
| `drivers/misc/mediatek/sensor/2.0/sensorhub/tran_sensor.c` & `tran_sensor.h` *(baru, SPDX `GPL-2.0-only`)* | Platform driver `mediatek,tran_sensor` parsing `/soc/tran_sensor_cust`, `brightness_wq` + `hrtimer` `25 ms` (berbasis *epoch* agar re-enable / recovery SCP mengirim ulang `cmd = 12` `8` B tanpa deadlock), serta `tran_sensor_transfer_hwc_cwb_data()`. Pada `x6871-android16-6.12`, inisialisasi hrtimer memakai `hrtimer_init()`. |
| `drivers/misc/mediatek/sensor/2.0/sensorhub/transceiver.c` | 1) Panggil `tran_sensor_init()` sebelum `host_ready_init()` dan sambungkan `manager->state_report()` pada `transceiver_ready_notifier_call()`.<br>2) Hook enable/disable ALS (`5`), cache NV (`cmd = 4`, `3 x 36` B ALS & `8` B PS) di `transceiver_config()`, dan pulihkan NV serta state ALS aktif di `transceiver_restore_sensor()`.<br>3) Hubungkan `hf_dev.transfer_hwc_cwb_data` ke IPI `cmd = 13` (`16` B). |
| `drivers/misc/mediatek/sensor/2.0/sensorhub/BUILD.bazel` & `Makefile` | Tambahkan `tran_sensor.c` dan `ko_deps` ke `//kernel_device_modules-{}/drivers/leds:leds-mtk`. |
| `kernel/configs/Kconfig.x6871` & `kernel/configs/X6871.config` | Tambahkan `CONFIG_TRAN_SENSORHUB_SUPPORT` (default `n`, aktifkan `=y` di `X6871.config`) dengan guard `IS_ENABLED()`. |

### Tahap 3 — Under-Display ALS CWB DRM (`5b664dfca549` / `8a3e93a8`) & SensorHub (`92ab4760bab7` / `3802e9e1`)

| File Target (`alps-kernel_device_modules`) | Perubahan Spesifik |
|---|---|
| `drivers/gpu/drm/mediatek/mediatek_v2/v1/mtk_debug.c` & `tran_cwb.h` *(baru)* | 1) **Guard wajib:** cek `IS_ERR_OR_NULL(mtk_gem)` + release GEM/framebuffer rollback menyeluruh di `set_cwb_info_buffer()`, dan ubah `return -EINVAL;` menjadi `return false;` di `mtk_drm_cwb_enable()` & `mtk_drm_set_cwb_roi()`.<br>2) **Wrapper CWB:** ekspor `transsion_cwb_*`, buffer statis `49152` B, serta rata-rata RGB ROI aman di bawah `tran_cwb_rgb_mutex`. |
| `drivers/gpu/drm/mediatek/mediatek_v2/v1/mtk_drm_crtc.c` | **Guard wajib** di `mtk_drm_cwb_copy_buf()`: validasi overflow perkalian dimensi serta batas `49152` B sebelum `memcpy()`, dan lewati `copy_done()` pada `mtk_drm_cwb_give_buf()` bila `copy_buf` gagal. |
| `drivers/misc/mediatek/sensor/2.0/sensorhub/tran_sensor.c`, `BUILD.bazel`, `Makefile` | Tambahkan `/proc/rgb_screeninfo` (`0644`), `cwb_timer` (`20 ms`, maks `50` retry) -> `transsion_cwb_enable(1, 0)` dengan pembatalan timer ganda aman saat disable, kirim RGB via `cmd = 13` (`16` B) saat berubah, dan `ko_deps` ke `mediatek_drm_v1`. |

---

## 4. Verifikasi Build & Uji Perangkat

1. **Verifikasi Build & Statis (`6.18-lts` v7, sudah lulus):**
   - Build `6.18-lts` v7 menghasilkan `488` modul runtime (`221` `vendor_boot` + `210` `vendor_dlkm` + `57` `odm_dlkm`, termasuk `elliptic-ultrasound.ko` dan fix `camera_eeprom_v4l2.ko`), tanpa warning compiler baru di target yang diubah maupun perubahan `common/`.
   - `tools/verify-kmi-abi.py --kver 6.18`: **8/8 PASS** (`9.877` simbol ABI, `0` unresolved/CRC mismatch).
   - `tools/scan-cfi-tracepoints.py`: **0 mismatch** (`97` pasangan diperiksa dari `2.931` tracepoint pada baseline `6.18-lts`).
   - `tools/check-private-structs.py --kver 6.18`: **3/3 PASS**.
   - `checkpatch.pl`: **0 error** pada seluruh commit (`6.18` maupun `6.12`).
   - Status uji live, status build `6.12`, dan MD5 image terbaru dicatat di [`STATUS.md`](STATUS.md).
2. **Uji Perangkat Bertahap:**
   - **Batch A (Tahap 1 + 2 + v4–v7) — PASS inti, `Elliptic Proximity`, & OIS OTP `700 MHz`; fix `X6871_CAM_CAL_QUERY` v7 siap uji:**
     modul termuat; `/proc/hf_manager` mendaftarkan `71`, `73`, `80`, `87`,
     `91`, `93`, `99`, `104`; `dumpsys sensorservice` menampilkan `25`
     hardware sensor; ALS `stk35f62_als` mengalir tiap `200 ms`; kprobe
     IPI `cmd = 12` (`5119 → 510`, `216 → 13`, `ret=0`) & `cmd = 13`
     (`ret=0`) serta kompensasi OLED ALS (`32–35 lux` stabil pada sweep
     `200 → 5119`) **PASS**; pada uji v4–v6, `snd-soc-mtk-scp-ultra`
     (`135c3df81301`), **`Elliptic Proximity`** (`305b402141a2`,
     `ff447152c5ca`, `/dev/elliptic0`, `5.00` ↔ `0.00`, uji manual OK), dan
     **OIS OTP `0xc0306911` + SCP `700 MHz`** (`1ec1b647e9c3`, `8e261b8`,
     `2bdddd8`, `gyro_gain_x=12035, gyro_gain_y=11409`) **PASS**. **Fix v7
     (belum di-flash):** `camera_eeprom_v4l2` (`5233535` / 6.12 `b57dfb8`)
     menyelaraskan `X6871_CAM_CAL_QUERY` (`0xac306914`) dengan
     `get_if_use_legacy()` stock agar `X6871_CAM_CAL_READ` (`0xec30690f`)
     terpanggil untuk PDAF/AF/AWB/LSC.
   - **Batch B (Tahap 3, CWB aktif) — PASS di device (build v3 `02eb46721357`):**
     setelah follow-up WDMA IRQ wake (`d530936c62aa`), guard 2-buffer
     callback (`b1cd5d98a255`), non-secure LARB/CMDQ guard
     (`536205472255`), dan demote log per-frame (`02eb46721357`),
     `/proc/rgb_screeninfo` melaporkan RGB live dinamis (`68:82:109:5` ↔
     `64:78:106:5` ↔ `0:0:0:5` ↔ `74:63:57:5`), IRQ WDMA kiri/kanan
     serempak, 2x siklus Doze/AOD bersih (`underrun_cnt=0`), `0`
     UBSAN/`hung_task`/`EMIMPU`/`MIUMPU`, dan `0` flood `[capture]`. Sisa
     uji: siklus screen-off penuh (`Asleep`, `bl=0`) CWB.
   - **Action `8` (telemetry) — PASS di device:**
     follow-up `c7166229547b` / 6.12 `517f483ab9cc` membuang action `8`
     sebelum validasi event biasa; `0` kemunculan `invalid sensor event`
     pada uji live v3–v6.
3. **Penutupan:**
   - Setelah flash `vendor_dlkm.img` v7 (MD5 di [`STATUS.md`](STATUS.md)),
     verifikasi pembacaan OTP PDAF/AF/AWB/LSC (`0xec30690f`), uji fokus &
     stabilisasi fisik lensa OIS, serta siklus screen-off penuh CWB, lalu
     mutakhirkan [`STATUS.md`](STATUS.md) dan [`TRACKER.md`](TRACKER.md).
