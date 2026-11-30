# Analisis Reverse Engineering Sensorhub Transsion (`mediatek,tran_sensor`)

Diperbarui: 2026-11-30 (UTC)

> **Status dokumen & batasan verifikasi:** dokumen ini adalah hasil **analisis statis (*reverse engineering*) biner `.ko` dan DTBO firmware stock `X6871-16.3.0.155SP20(OP008PF001AZ)`** terhadap tree sumber `6.18` saat ini. **Belum ada perubahan kode, build modul, maupun uji perangkat** yang dilakukan dari hasil analisis ini.
>
> Untuk status uji perangkat terkini dan item terbuka lainnya, lihat [`STATUS.md`](STATUS.md). Untuk pemetaan node hardware `/tran_sensor_cust`, lihat [`DEVICES.md`](../hardware/DEVICES.md#2-node-tanpa-driver-sendiri-7--mana-yang-penting).

---

## 1. Ringkasan Eksekutif & Kelayakan Porting X6871

Seluruh kustomisasi `sensorhub` Transsion pada Infinix GT 20 Pro (**X6871**) tidak berada di satu driver tunggal, melainkan tersebar pada **empat modul OOT**: `sensorhub.ko`, `hf_manager.ko`, `leds-mtk.ko`, dan `mediatek_drm_v1.ko`. Di tree `6.12` maupun `6.18` saat ini, **keempatnya belum memiliki patch `tran_sensor` / `transsion_cwb` sama sekali** (komponen SCP sisi kernel tetap berjalan normal sebagai driver MediaTek standar, tetapi tanpa sinkronisasi kecerahan layar, sampel piksel CWB under-display ALS, pemulihan kalibrasi NV, dan ekstensi ioctl `hf_manager`).

| Aspek | Temuan RE pada Stock `X6871-16.3.0.155SP20(OP008PF001AZ)` | Kelayakan Porting ke X6871 (`6.18` / `6.12`) |
|---|---|---|
| **DT `/soc/tran_sensor_cust`** (`fragment@23`) | Hanya mengaktifkan **4 jalur aktif** (brightness -> SCP, vrefresh flag, under-display ALS CWB, restore NV ALS) + diagnosa 4 sensor aktif; 10 fitur lain bernilai `0` atau absen. | **Sangat layak**, karena lingkup aktif X6871 jauh lebih kecil daripada total isi biner `sensorhub.ko` stock. |
| **Brightness -> SCP & scaling LED** | `leds-mtk.ko` mengonversi kecerahan 13-bit (`max_brightness = 0x13ff` / `5119`) ke `g_tran_brightness_level`; `sensorhub.ko` mengirimkannya ke SCP via IPI `cmd = 12` (`SENS_COMM_CTRL_DEBUG_CMD`). | **Mudah / risiko rendah** (protokol IPI standar, tidak menyentuh pipeline display). |
| **Under-display ALS CWB** | `sensorhub.ko` mengaktifkan capture ROI display `(836, 46, 58, 58)` via API `transsion_cwb_*` di `mediatek_drm_v1.ko`, menerima rata-rata RGB, lalu mengirim IPI `cmd = 13` atau menerima dorongan HWC via ioctl `0x4008610b`. | **Layak tetapi berisiko sedang**: API dasar `mtk_drm_cwb_*` & pemetaan dual-pipe `MMSYS_MT6895` (`WDMA0` -> `WDMA2`) sudah ada di `6.18`, tetapi writeback WDMA (`x = 836 >= 540` di pipe kanan) + guard ukuran buffer `49.152` B harus diuji cermat pada panel dual-pipe X6871. |
| **Pemulihan kalibrasi NV (`ml_nv_info`)** | Menyimpan payload `config_cali` (`cmd = 4`) untuk ALS (`5` / `0x55`) serta PS (`8`) dan mengirim ulang saat SCP restart (`transceiver_restore_sensor`). | **Mudah / risiko rendah** (murni kernel-to-SCP state cache). |
| **Ekstensi `hf_manager.ko`** | Menambah `SENSOR_TYPE_SENSOR_MAX = 106` (`69` di `6.18`), 5 ioctl kustom (`0x4008610b`, `0x40186301`, `0x6302`, `0xc0186303`, `0x6304`), `gsen_fifo_x/y/z`, dan notifier charger SAR (`aw_sar_ps_*`). | **Layak**; wajib cocok jika HAL sensor userspace stock (`libhfmanager*.so`) memanggil ioctl atau tipe sensor `> 68`. |
| **Telemetri & logging Transsion** | `tranlog_local`, `trancare_sensor_sendData` (`libtid`), `tran_aee_notifier_call` (`tnek`), dan `sensorhub_cloud_engine_*`. | **Skip** (sesuai prinsip `AGENTS.md`: modul dependensi eksternal tanpa fungsi hardware nyata tidak perlu di-stub). |

> **Temuan kunci protokol SCP (`sensor_comm.c`):** pada source `6.18`, `sensor_comm_ctrl_seq_send()` menghitung CRC8 dan mengirim `ctrl->command` langsung lewat `ipi_comm_sync()` **tanpa batas atas `cmd < MAX_SENS_COMM_CTRL_CMD`**. Karena firmware SCP bawaan (`scp.img` stock) adalah firmware Transsion asli, host Linux dapat mengirim IPI `cmd = 12` dan `cmd = 13` tanpa memodifikasi protokol SCP maupun tree GKI.

---

## 2. Delta Empat Modul Stock vs Tree `6.18`

Perbandingan simbol ELF dilakukan antara modul unstripped dump stock (`X6871-16.3.0.155SP20(OP008PF001AZ)`) dan hasil build unstripped `kernel_device_modules-6.18`:

| Modul | Ukuran Biner Stock | Fungsi Tambahan Transsion | Impor Simbol Tambahan Stock | Fungsi Ubah Ukuran (MTK) | Fungsi Hanya di `6.18` | Perubahan Inti |
|---|---:|---:|---:|---:|---:|---|
| `sensorhub.ko` | `252.032` B | `53` | `54` | `33` | `0` | Driver `mediatek,tran_sensor`, `/proc/rgb_screeninfo`, timer/workqueue CWB/brightness/vrefresh/hall/charger, cache NV, callback `[hf_device+0x58]` |
| `hf_manager.ko` | `92.072` B | `11` | `11` | `26` | `0` | `SENSOR_TYPE_SENSOR_MAX = 106`, ioctl `'a' 11` & `'c' 1..4`, state monitor (`hf_client+0x1120`), `gsen_fifo_*`, notifier charger SAR (`0x48`) |
| `leds-mtk.ko` | `47.864` B | `1` (`update_tran_brightness`) | `4` | — | `0` | Ekspor `g_tran_brightness_level` + `update_tran_brightness()`, scaling 13-bit (`0x13ff`) di `mtk_set_brightness()` |
| `mediatek_drm_v1.ko` | `8.233.856` B | `transsion_cwb_*`, `tran_*` | — | `1.100` | `61` | Wrapper CWB (`transsion_cwb_init/registor/config_ring/enable/check_roi`, `transsion_get_cwb_rgb_info`), kalkulasi RGB/ring di `user_copy_done_function()`, debugfs CWB di `process_dbg_opt()`, pemanggilan `update_tran_brightness()` dari `tran_lcm_node_store()` |

---

## 3. Peta Konfigurasi DT `/soc/tran_sensor_cust` (`fragment@23`)

Fungsi `tran_sensor_get_dts_info()` dan `tran_sensor_probe()` pada `sensorhub.ko` stock membaca **13 properti boolean/u32** ke array global `sensor_props` (`52` byte = `13 x 4` byte) serta array `cust_sensor_info[4]` (`272` byte = `4 x 0x44` byte). Berikut status setiap properti pada DTBO stock X6871 (`fragment@23`, target `/soc/tran_sensor_cust`):

### 3.1 Fitur yang Aktif pada DTBO X6871

| Properti DTBO X6871 | Nilai di X6871 | Offset / Variabel Tujuan | Perilaku pada `sensorhub.ko` Stock |
|---|---|---|---|
| `tran-get-brightness-level-support` | `<0x01>` | `sensor_props+0xc` | Mengaktifkan timer `25 ms` (`tran_get_lcm_info_timer = 0x19`) via `brightness_wq` / `brightness_work_func()` saat sensor ALS aktif; mengirim `g_tran_brightness_level` ke SCP via `cmd = 12` (`len = 4`) hanya bila nilainya berubah. |
| `tran-get-vrefresh-support` | `<0x01>` | `sensor_props+0x10` | Mengalokasikan hrtimer & `vrefresh_wq` di `transceiver_features_init()` (`vrefresh_work_func()` di stock hanya mencetak `" 6[vrefresh] Vrefresh work function executed."`); modul tetap mengekspor `als_get_vrefresh()` (IPI `cmd = 12`, `sensor_type = 5`, `len = 4`). |
| `tran-cwb-support` | `<0x01>` | `sensor_props+0x24` | Mengaktifkan jalur under-display ALS CWB bersama `un_als_support` (`cwb_wq`, `/proc/rgb_screeninfo`, pemanggilan `transsion_cwb_*`, timer retry `20 ms`, kirim IPI `cmd = 13`). |
| `un_als_support` | `<0x01 0x00 0x00 0x00>` | `cust_sensor_info[0..3].support_state` (`+0x00`) | Hanya indeks `0` (`ML` = ALS utama, `sensor_type = 5`) yang aktif (`1`); slot `1..3` (`MSL`, `SL`=`0x55`, slot 3) bernilai `0`. |
| `ml_lcm_info` | `<0x344 0x2e 0x3a 0x3a>` | `cust_sensor_info[0]+0x04..+0x10` | ROI area sensor ALS di layar: `offset_x = 836`, `offset_y = 46`, `clip_w = 58`, `clip_h = 58` (diteruskan ke `transsion_cwb_registor()`). |
| `ml_nv_info` | `<0x01 0x01 0x01>` | `cust_sensor_info[0]+0x1c..+0x24`, `tran_sensor_ml_nv_state_get` | Mengaktifkan backup kalibrasi NV untuk ALS (`vendor = 1`, `algo = 1`, `ver = 1`). |
| `nv_restore_time` | `<0x03>` | `nv_restore_times` | Menyimpan `3` paket NV ALS (`sensor_type = 5`, masing-masing `36` byte pada `nvcfg+0x04/+0x28/+0x4c`) dalam `transceiver_handle_sensor_config()` dan mengirimnya kembali via `transceiver_restore_config()`. |
| `sensor_type` | `<0x01 0x02 0x04 0x05 0x00 0x00>` | `dts_types[6]` | Daftar tipe sensor aktif untuk `check_sensor_status()`: `ACC = 1`, `MAG = 2`, `GYRO = 4`, `ALS = 5`; `PS = 0` dan `SAR = 0` dilaporkan sebagai `[NOT SUPPORTED]`. |

### 3.2 Fitur yang Nonaktif atau Absen pada DTBO X6871

Properti berikut tetap ada di kode `sensorhub.ko` stock untuk kompatibilitas perangkat Transsion lain, namun **bernilai `0x00` atau tidak didefinisikan (default `0`)** pada X6871:

- **Explisit `0x00` di DTBO X6871:**
  - `sensor-get-screen-power-state` (`sensor_props+0x00`): diparsing di `tran_sensor_get_dts_info()` dan tidak dibaca fungsi lain di biner `sensorhub.ko` stock.
  - `tran-charger-poll` (`sensor_props+0x04`): menonaktifkan polling power-supply charger (`charger_wq` / `charger_work_func()`, IPI `sensor_type = 2`, `cmd = 12`).
  - `tran-sensor-debug` (`sensor_props+0x20`): menonaktifkan log/mode debug tambahan (`g_tran_debug_mode`).
- **Absen di DTBO X6871 (otomatis `0` / dilewati saat probe):**
  - `tran-360-als-support` (`sensor_props+0x08`)
  - `tran-get-hall` (`sensor_props+0x14`, `hall_wq` untuk `g_tran_hall_sensor_type = 0x4f` / `79`)
  - `tran-cloud-tracking-sensor-data` (`sensor_props+0x18`, `sensorhub_cloud_engine_*`)
  - `tran-sar-debug` (`sensor_props+0x1c`, `accdet` raw notifier `0x470` serta pengawalan kalibrasi khusus tipe `0x48` di `transceiver_calibration()`)
  - `tran-tnek-support` (`sensor_props+0x28`)
  - `tran-disp-notif-support` (`sensor_props+0x2c`, `mtk_disp_notifier_register("Sensor")` -> `tran_disp_work_func()`)
  - `tran-lcm-supplier-info-support` (`sensor_props+0x30`, membaca `/chosen` `touch,lcm_name` / `bootargs` `lcm_name=` dan membandingkan `supplier-%d` -> IPI `cmd = 14`, `len = 12`)
  - `extra_ml_lcm_info` (`Lsensor_x/y/w/h`, `ratio_in`, `ratio_out` untuk ring-averaging), `msl_lcm_info`, `sl_lcm_info`, serta `sl_nv_info`

---

## 4. Rincian Mekanisme per Subsistem

### 4.1 Sinkronisasi Brightness (`leds-mtk.ko` -> `sensorhub.ko`)

1. **`leds-mtk.ko` (`g_tran_brightness_level`, `update_tran_brightness`)**
   - `leds-mtk.ko` mendeklarasikan dan mengekspor simbol global `int g_tran_brightness_level` serta fungsi `update_tran_brightness(int id, int brightness)`.
   - Baik alur inline di dalam `mtk_set_brightness()` maupun `update_tran_brightness()` (yang juga diimpor dan dipanggil dari `tran_lcm_node_store()` di `stock-drm.ko`) memeriksa `leds_info->leds[idx]->max_brightness`:
     - Jika **`max_brightness == 0x13ff` (`5119`, backlight 13-bit X6871)**: melakukan pemetaan *piecewise linear*: rentang `0..4095` diskalakan ke `0..255` (dengan pembulatan min `1` untuk nilai `2..16`), sedangkan rentang `4096..5119` dihitung melalui `((255 * val - (0xff << 12)) >> 10) + 256` (`256..510`).
     - Jika `max_brightness != 0x13ff`: menulis nilai `brightness` mentah langsung ke `g_tran_brightness_level`.
2. **`sensorhub.ko` (`brightness_timer_func` -> `brightness_work_func`)**
   - Ketika ALS diaktifkan lewat `transceiver_handle_als_enable()` atau `transceiver_handle_sensor_enable(sensor_type == 5)`, `tran_get_lcm_info_timer` (`25`, dikali `1_000_000 ns` = **`25 ms`**) dijalankan sebagai `hrtimer` yang mengantrekan `brightness_work` ke `brightness_wq`.
   - `brightness_work_func()` mengabaikan update jika `g_tran_debug_mode == 2`, membandingkan `g_tran_brightness_level` dengan nilai terakhir (`.bss+0x2fdc`), dan **jika berubah** langsung mengirim IPI:
     - `sensor_type = tran-cwb-support ? cwb_ctrl.sensor_type : 5` (`cwb_ctrl+0x0` bernilai `5` pada ALS utama)
     - `cmd = 12` (`0xc`, `SENS_COMM_CTRL_DEBUG_CMD`)
     - `data = &brightness` (`4` byte)

> **Catatan `vrefresh`:** `als_get_vrefresh(uint32_t vrefresh)` di `sensorhub.ko` mengirim IPI `sensor_type = 5`, `cmd = 12`, `len = 4`, dan `als_set_brightness(int val)` mengirim paket brightness yang identik; namun pada biner stock `X6871`, **kedua simbol ekspor tersebut tidak diimpor oleh `stock-drm.ko`, `stock-leds-mtk.ko`, maupun `stock-hf_manager.ko`**, dan `vrefresh_work_func()` di `sensorhub.ko` hanya mencetak log tanpa membaca vrefresh dari DRM.

### 4.2 Under-Display ALS Color Write-Back / CWB (`sensorhub.ko` <-> `mediatek_drm_v1.ko`)

Mekanisme ini membaca rata-rata piksel RGB tepat di area layar di atas sensor cahaya bawah layar (*under-display ALS*) agar algoritma ALS SCP dapat mengompensasi cahaya piksel OLED.

```
Userspace HWC (opsional) ──ioctl 0x4008610b──▶ hf_manager.ko ──[hfdev+0x58]──▶ tran_sensor_transfer_hwc_cwb_data()
                                                                                        │ (cmd = 13, 16 B)
ALS enable (5) ──▶ transceiver_handle_als_enable()                                      ▼
                     ├─ hrtimer 25 ms (brightness_wq + polling tran_sensor_cwb_rgb_get) ──▶ SCP
                     └─ cwb_timer (20 ms, maks 50 retry) ──▶ cwb_work_func()
                                                                 │
                                                                 ▼
                                                      transsion_cwb_enable(1, lcm_id) [mediatek_drm_v1.ko]
                                                        ├─ mtk_drm_set_cwb_roi(836, 46, 58, 58)
                                                        ├─ mtk_drm_cwb_enable(1, &user_cwb_funcs, IMAGE_ONLY)
                                                        ├─ mtk_drm_set_cwb_user_buf(buf_48KB, IMAGE_ONLY)
                                                        ├─ tran_get_buffer() [.get_buffer] -> buf_48KB kontinyu
                                                        └─ user_copy_done_function() [.copy_done] -> rata-rata RGB ROI + ring
```

Detail teknis yang terverifikasi dari disassembly:

1. **Inisialisasi & registrasi (`sensorhub.ko`):**
   - `tran_sensor_cwb_init()` membuat procfs `/proc/rgb_screeninfo` (`mode 0666`, `cwb_status_read` / `cwb_status_write` -> menulis `g_tran_debug_mode`) dan memanggil `transsion_cwb_init()`.
   - `tran_sensor_cwb_register()` mendaftarkan tiap entri `cust_sensor_info[0..3]` aktif ke `transsion_cwb_registor()`. Pada X6871 hanya indeks `0` (`lcm_id = 0`, `offset_x = 836`, `offset_y = 46`, `clip_w = 58`, `clip_h = 58`) yang aktif.
2. **Siklus hidup capture (`cwb_timer_func` / `cwb_work_func` & `transsion_cwb_enable`):**
   - Saat ALS (`sensor_type = 5`) diaktifkan, `transceiver_handle_als_enable()` mengaktifkan `brightness_work` dan memulai `cwb_timer` (`0x1312d00 ns = 20 ms`). `cwb_timer_func()` mengantrekan `cwb_work` (maks `50` / `0x32` percobaan) hingga `transsion_cwb_enable(1, lcm_id)` berhasil.
   - Pada `mediatek_drm_v1.ko`, `transsion_cwb_enable()` memanggil fungsi standar MTK: `mtk_drm_set_cwb_roi()`, `mtk_drm_cwb_enable(en, &user_cwb_funcs, IMAGE_ONLY)`, lalu mengisi buffer statis `.bss` berukuran **`49.152` byte (`0xc000`, `cwb_buffer`)** sekali via `mtk_drm_set_cwb_user_buf(buf, IMAGE_ONLY)` bila `cwb_info->user_buffer` masih kosong. Relokasi `.rodata` pada `user_cwb_funcs` mengisi `.get_buffer = tran_get_buffer()` (mengembalikan `cwb_buffer`) dan `.copy_done = user_copy_done_function()`. Karena `mtk_drm_cwb_give_buf()` memprioritaskan `funcs->get_buffer` daripada `cwb_info->user_buffer`, capture WDMA tetap berjalan kontinyu setiap frame selama CWB aktif tanpa perlu dipanggil ulang dari `brightness_work_func()`.
   - Baik pada biner stock maupun tree `6.18` (`mtk_drm_crtc.c`), `DDP_MUTEX_UNLOCK(&mtk_crtc->lock)` dijalankan sebelum memanggil `funcs->copy_done()`, sehingga jalur `cwb_roi_check` / multi-ROI di `user_copy_done_function()` yang memanggil `mtk_drm_cwb_enable()` + `msleep(50)` tidak langsung memicu self-deadlock `mtk_crtc->lock` (tetapi memblokir thread monitor CWB `>= 50 ms`).
   - Ketika ALS dimatikan, `transceiver_handle_als_disable()` menghentikan timer/workqueue dan `transceiver_handle_cwb_disable()` memanggil `tran_sensor_cwb_enable(type, 0)`.
3. **Perhitungan RGB & debugfs (`mediatek_drm_v1.ko`):**
   - `user_copy_done_function()` mengekstrak channel R/G/B pada ROI utama serta mendukung mode ring (`transsion_cwb_get_rgb_with_sensor`, dihitung bila `extra_ml_lcm_info` dikonfigurasi).
   - `transsion_get_cwb_rgb_info()` membungkus hasil di bawah `cwb_rgb_mutex` agar dapat dibaca baik oleh `tran_sensor_cwb_rgb_get()` di `brightness_work_func()` maupun `/proc/rgb_screeninfo` (format pembacaan: 4 baris `"%d:%d:%d:%d\n"`).
   - Pada `brightness_work_func()`, tiap slot aktif diuji perubahan nilainya terhadap `last_als_cwb_info` lalu dikirim ke SCP dengan `cmd = 13` (`0xd`) dan panjang **`16` byte** (`u32 r, g, b, sensor_type` di `tran_lcm_info`).
   - Jalur HWC langsung memakai ioctl **`0x4008610b`** pada `/dev/hf_manager`, yang memanggil `hf_device+0x58` (`tran_sensor_transfer_hwc_cwb_data` -> `transceiver_transfer_hwc_cwb_data` -> SCP `cmd = 13`, `16` byte).
   - `process_dbg_opt()` di stock DRM juga menambah perintah debugfs `cwb_reg:`, `cwben:`, `cwb_chk:`, `cwb_tho:`, dan `cwb_ring:` di samping `cwb_en:`/`cwb_roi:`/`cwb:` bawaan MTK.

### 4.3 Pemulihan Kalibrasi NV Lintas SCP Recovery

- `transceiver_alloc_nv_configs()` mengalokasikan struktur penyimpanan NV saat `transceiver_config()` dipanggil (`cmd = 4`, `SENS_COMM_CTRL_CONFIG_CMD`).
- `transceiver_handle_sensor_config()` mencegat konfigurasi yang masuk:
  - Untuk `sensor_type == 5` (jika `ml_nv_info = <1 1 1>`) dan/atau `0x55`: menyimpan hingga `3` blok (`36` byte per blok pada `nvcfg+0x04`, `+0x28`, `+0x4c`) berdasarkan indeks modulo `nv_restore_times`.
  - Untuk `sensor_type == 8` (`PROXIMITY`): menyimpan blok kalibrasi `8` byte pada indeks terkait.
- Saat SCP mengalami recovery/restart, `transceiver_restore_sensor()` memanggil `transceiver_restore_config(sensor_type)` yang mengirim ulang seluruh blok NV tersimpan ke SCP lewat `cmd = 4` sebelum mengaktifkan dan mengembalikan status batch sensor.

### 4.4 Ekstensi `hf_manager.ko`

| Komponen `stock-hf_manager.ko` | Beda vs Tree `6.18` | Detail Teknis Hasil Disassembly |
|---|---|---|
| `SENSOR_TYPE_SENSOR_MAX` | `106` (`69` di `6.18`) | Cek batas atas diubah menjadi `cmp #0x69` / `cmp #0x6a` di seluruh validasi ioctl, bitmap list sensor, dan `sensor_list_get_list(w1 = 0x6a)` di `sensorhub.ko`. |
| Ioctl **`0x4008610b`** (`_IOW('a', 11, 8 B)`) | Baru di stock | Menyalin 8 byte dari user (`packet[0]` = `sensor_type`, `packet[1..3]` = RGB), memvalidasi bitmap sensor aktif, lalu memanggil fungsi pointer **`[hf_device+0x58]`** (hash KCFI `0x266ad44f` di `sensorhub.ko`: `tran_sensor_transfer_hwc_cwb_data`). Slot ini menggeser offset field `device_poll..manager` pada `struct hf_device` sebanyak `+8` byte (`support_list` menjadi `+0x68` / `104`). |
| Ioctl **`0x40186301`** / **`0x6302`** / **`0xc0186303`** / **`0x6304`** | Baru di stock (`'c' 1..4`) | State monitor antarsensor/client pada `[hf_client+0x1120]` (`4384`, struct `0x48` / `72` byte): `init` mengalokasikan buffer array berukuran kelipatan 4 + waitqueue; `cmpxchg_poll` (`0xc0186303`) membandingkan array state dan tidur via `prepare_to_wait_event` hingga `hf_manager_state_report()` membangunkan waitqueue atau `stop_poll` (`0x6304`) dipanggil; `destroy` (`0x6302`) melepas list & membebaskan memori. |
| FIFO akselerometer `gsen_fifo_x/y/z` + `tran_get_g_sensor_val()` | Baru di stock | Di dalam `hf_manager_report_event()`, event akselerometer menggeser ring 10 sampel `s16` dan menyimpan sampel baru setelah penskalaan **`(val * 10) / 24`** (konstanta resiprokal `0x2aaaaaab`). Simbol `tran_get_g_sensor_val` diekspor agar modul lain dapat membaca 3 array sumbu tersebut. |
| Notifier charger SAR (`aw_sar_ps_*`) | Baru di stock | Saat `init_module`, mendaftarkan `power_supply_reg_notifier()` dan membaca `POWER_SUPPLY_PROP_PRESENT` pada `"charger"`. Perubahan status menjadwalkan `aw_sar_ps_notify_callback_work()` pada `system_wq` yang memanggil `hf_device->calibration(hfdev, 0x48)` (`+0x20`, tipe sensor `72`), dan di `sensorhub.ko` diteruskan ke `transceiver_calibration()` (`cmd = 3`). *(Catatan: pada X6871 `sensor_type[5]` untuk SAR bernilai `0` dan node AW SAR tidak aktif di DTBO.)* |

---

## 5. Fitur Nonaktif & Komponen Telemetri (Rekomendasi: Skip)

Bagian berikut hadir di `stock-sensorhub.ko`, tetapi **tidak aktif di DTBO X6871 atau murni telemetri proprietary** tanpa dampak fungsi sensor:

- **Telemetri & crash logger eksternal (`tranlog_local`, `trancare_sensor_sendData`, `tran_aee_notifier_call` / `tnek`, `sensorhub_cloud_engine_*`):** bergantung pada simbol modul vendor (`libtid`, `tnek_caller_api`, `cloudengine`) yang tidak ada di tree GKI/OOT. **Jangan dibuat stub palsu.**
- **Jalur `hall_wq` (`0x4f` / `79`), `charger_wq` (`sensor_type = 2`), `tran-360-als-support`, `tran-sar-debug` (`accdet`), `tran-disp-notif-support`, `tran-lcm-supplier-info-support`:** seluruh flag DT-nya bernilai `0` pada X6871 (`/soc/tran_sensor_cust`), sehingga tidak pernah berjalan pada hardware X6871 standar.

---

## 6. Keamanan Hardware, Guard Wajib, & Urutan Porting Bertahap

Hasil audit statis terhadap biner stock dan source `6.18` menyimpulkan **tidak ada jalur kerusakan hardware fisik/permanen** pada rancangan porting ini:

- **`leds-mtk.ko`:** nilai `trans_level` yang diteruskan ke `mtk_set_hw_brightness()` tidak diubah; patch hanya memperbarui variabel RAM `g_tran_brightness_level`.
- **`sensorhub.ko` & `hf_manager.ko`:** tabel simbol `UND` tidak memanggil regulator, PMIC, GPIO, I2C, PWM, maupun perintah DSI panel. IPI `cmd = 4`, `12`, dan `13` hanya berbicara ke firmware `scp.img` stock di SRAM; bila payload/firmware tidak cocok, dampaknya adalah timeout `100 ms` (`-ETIMEDOUT`) atau `scp_wdt_reset` yang pulih saat reboot.
- **`mediatek_drm_v1.ko` (CWB):** hanya melakukan writeback memory-to-memory lewat `WDMA`; risiko nyata berupa stabilitas software/display sementara (freeze, glitch tampilan, fault EMIMPU/MIUMPU, atau voter `mtk_vidle` `DISP_VIDLE_USER_CRTC` tertahan), bukan kerusakan panel OLED.

Jika suatu saat fitur kalibrasi `sensorhub` Transsion diputuskan untuk di-porting ke `x6871-android17-6.18` (dan `x6871-android16-6.12`), pendekatan pragmatis dan guard wajibnya adalah:

1. **Verifikasi prasyarat userspace (`libhfmanager*.so` & HAL sensor stock):** cek apakah HAL userspace stock X6871 memanggil ioctl `'c' 1..4` (`state_monitor`), `'a' 11` (`0x4008610b`), atau tipe sensor `> 68` (misalnya `0x55`, `0x56`, `0x63`). Tanpa kebutuhan ioctl tersebut, ekstensi `hf_manager.ko` yang tidak terpakai (terutama `aw_sar_ps_notify`) dapat dipertimbangkan ulang atau dijaga tetap aman bila charger power supply belum tersedia saat probe awal.
2. **Tahap 1 — Sync Brightness & Backup NV (risiko terendah):**
   - Tambahkan `g_tran_brightness_level` dan `update_tran_brightness()` dengan scaling 13-bit (`max_brightness == 0x13ff`) di `leds-mtk.c` (serta panggilan dari `mediatek_drm_v1` bila perlu).
   - Port `tran_sensor_get_dts_info()`, `brightness_work_func()` (`hrtimer` `25 ms`, IPI `cmd = 12`), dan `transceiver_handle_sensor_config()` / `transceiver_restore_config()` (`cmd = 4`, 3x36B NV ALS) ke `sensorhub`.
3. **Tahap 2 — Under-display ALS CWB (`mediatek_drm_v1` + `sensorhub`):**
   - Port wrapper `transsion_cwb_*`, ROI `(836, 46, 58, 58)`, `tran_get_buffer()`, kalkulasi RGB di `user_copy_done_function()`, `/proc/rgb_screeninfo`, dan ioctl `0x4008610b` (`hf_device+0x58`).
   - **Guard kode yang wajib ditambahkan pada `6.18`:**
     - Cek batas atas **`size <= sizeof(cwb_buffer)` (`49.152` B)** sebelum `memcpy()` di `mtk_drm_cwb_copy_buf()`, agar `.bss` `mediatek_drm_v1.ko` tidak meluap jika ROI belum terpotong (`1080x2436`) atau `format = 1` (`ARGB2101010`).
     - Tambahkan *null-check* hasil `mtk_drm_gem_create()` pada `set_cwb_info_buffer()` (alokasi 2 framebuffer layar penuh `~15,8 MB` pada `1080x2436` RGB888) serta perbaiki return `bool mtk_drm_cwb_enable()` yang mengembalikan `-EINVAL` (terbaca `true`) saat `drm_dev` `NULL`.
   - **Risiko wajib diuji di perangkat:** pada tree `6.18`, `dual_comp_map_mt6895()` memetakan `DDP_COMPONENT_WDMA0` -> **`DDP_COMPONENT_WDMA2`** (`mt6895_addon_main_dual` / `mt6895_addon_wdma2_data`). Pada panel dual-pipe `1080x2436`, ROI `(836, 46, 58, 58)` (`836 >= 540`) jatuh seluruhnya di pipe kanan (`WDMA2` memproses `dst_roi_r.x = 296`, sementara `WDMA0` diset `width = 0`). Jalur writeback WDMA ini **belum pernah diuji runtime pada panel dual-pipe DSC RM69220 X6871**; uji fokus pada stabilitas `mtk_crtc->lock`, `cmdq` timeout, konsumsi daya (`mtk_vidle` / `DISP_VIDLE_USER_CRTC = 16`), serta kecocokan perilaku CWB dengan firmware `scp.img` stock.
4. **Tahap 3 — Verifikasi build & ABI (`AGENTS.md` §6–§7):**
   - Jangan mengubah header/tree `common` (`kernel-6.18`); perubahan `struct hf_device` dan konstanta (`SENSOR_TYPE_SENSOR_MAX`) hanya boleh berada di tree modul OOT, dan **seluruh pemakai `hf_manager.h` harus dikompilasi ulang dalam satu set build** untuk mencegah trap KCFI akibat pergeseran layout struct.
   - Setiap perubahan ekspor simbol lintas modul (`g_tran_brightness_level`, `transsion_cwb_*`, `tran_get_g_sensor_val`) harus lulus `tools/verify-kmi-abi.py` (**8/8**), `tools/scan-cfi-tracepoints.py`, dan pengecekan *compiler warning* (`0` warning baru).
