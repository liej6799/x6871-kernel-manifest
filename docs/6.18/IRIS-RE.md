# Analisis Reverse Engineering Pixelworks Iris5 (`X5 Turbo`, `0x6935`)

Diperbarui: 2026-12-06 (UTC)

> **Status dokumen & batasan verifikasi:** dokumen ini adalah hasil **analisis statis (*reverse engineering*) DTBO stock (`fragment@19`, `fragment@45`), biner `.ko` unstripped (`mediatek_drm_v1.ko`, `rm69220_fhdp_dsi_vdo_dsc_csot_csot_144hz_x6871.ko`), firmware (`/vendor/firmware/pxlw-*.fw`, `iris5*.fw`), dan library userspace (`libpwirisIoctlWrapper.so`) dari dump firmware stock `X6871-16.3.0.155SP20(OP008PF001AZ)`** terhadap tree `alps-kernel_device_modules` baseline `ea5ef71e` (`x6871-android17-6.18`).
>
> Status uji perangkat terkini dan MD5 build dirawat terpusat di [`STATUS.md`](STATUS.md); catatan gejala *half tint* dual-pipe pasca reboot TWRP ada di [`TRACKER.md` §5.9](TRACKER.md#59-display-c3d-dual-pipe-layar-setengah-hijaubiru-intermiten). Untuk pemetaan node DTBO `pixelworks@22`/`@26`, lihat [`DEVICES.md`](../hardware/DEVICES.md#perangkat-penting) dan [`DEVICES-OVERLAY.md`](../hardware/DEVICES-OVERLAY.md#display--touch--led).

---

## 1. Ringkasan Eksekutif & Kelayakan Porting X6871

Infinix GT 20 Pro (**X6871**) memiliki chip co-prosesor display fisik **Pixelworks Iris5 (`X5 Turbo`, `pxlw,chip-ver = 0x6935`)** yang terpasang seri pada jalur MIPI DSI antara SoC MT6895 dan panel AMOLED *video-mode* CSOT RM69220 (`1080x2436`, 144 Hz).

Pada tree `kernel_device_modules-6.18` saat ini (`ea5ef71e`):
- `CONFIG_PXLW_IRIS=y` **sudah aktif** di `kernel/configs/X6871.config` dan **34 file `iris_*.c/.h`** (`18` sumber `.c`, `440` fungsi, **`417` di antaranya sama dengan `487` fungsi pada stock `mediatek_drm_v1.ko`** — ~86% kode inti) sudah ikut dikompilasi ke `mediatek_drm_v1.ko`. File-file ini di-vendor pada commit awal `2b880e61` dari donor [`OnePlusOSS/android_kernel_5.10_oneplus_mt6895`](https://github.com/OnePlusOSS/android_kernel_5.10_oneplus_mt6895/tree/oneplus/mt6895_v_15.0.0_ace) (branch `oneplus/mt6895_v_15.0.0_ace`, panel CMD-mode; donor OPPO MT6896 dan Infinix MT6897 tidak memiliki driver/hook Iris).
- Namun, **seluruh titik panggilannya kosong (kode mati)**: tidak ada satu pun panggilan `iris_*` pada `mtk_dsi.c`, `mtk_drm_drv.c`, `mtk_drm_crtc.c`, `mtk_disp_ovl.c`, maupun `panel-rm69220-vdo-x6871.c`.
- Akibatnya, driver I2C `pixelworks@22`/`@26` tidak pernah terdaftar/di-probe, fitur userspace Pixelworks (MEMC / Game Frame Interpolation / Super Resolution / Iris PQ / SDR2HDR) mati total karena DRM ioctl `0x40106498` (`0x58`) tidak ada, dan chip fisik Iris hanya berjalan pasif di state *Analog Bypass* (ABYP) bawaan bootloader LK tanpa pernah di-disable/reset-off oleh Linux saat screen-off atau reboot dari TWRP.

| Aspek | Temuan RE Stock `X6871-16.3.0.155SP20` | Gap di Tree `6.18` (`ea5ef71e`) | Kelayakan & Risiko |
|---|---|---|---|
| **DTBO & GPIO (`fragment@19`)** | `pxlw-iris-enable = <0x01>` pada `dsi0`; 4 GPIO pada `panel1@0`: `irisreset`, `irisabyp`, `irisready`, `irisvdd`. | `iris_gpio.c` donor masih mencari `"qcom,iris-vdd-gpio"` & `"pw-reset"`. | **Mudah / risiko rendah** (cukup selaraskan nama GPIO & urutan delay). |
| **I2C bus (`fragment@45`)** | `pixelworks@26` (`pixelworks,iris`) & `pixelworks@22` (`pixelworks,iris-i2c`), `status = "ok"`, `100 kHz`. | `iris_i2c.c` (`pixelworks,iris-i2c`) & `iris_i3c.c` (`pixelworks,iris`) sudah sama-sama `i2c_driver`, tapi `iris_init()` belum dipanggil. | **Mudah / risiko rendah** (probe pasif saat `mtk_dsi_probe()`). |
| **Config lightup (`pxlw-*.fw`)** | DTB v17 `25.625` B (`pxlw-rm69220_fhdp_dsi_vdo_dsc_csot_csot_144hz_x6871.fw`) dimuat *lazy* via `request_firmware()` di `iris_prepare()` (setelah `/vendor` mount). | `iris_lightup.c` donor hardcode panel `oplus21641_*` & mencari node di DTB kernel (absen di DTB/DTBO stock X6871). | **Layak / risiko rendah** (parser FDT v17 ~60–100 baris C, aman untuk first-stage & TWRP). |
| **Path firmware LUT/MCU** | `"iris5.fw"`, `"iris5_ccf1.fw"`, `"iris5_ccf2.fw"` di `/vendor/firmware/`. | `iris_def.h` memakai `"../../odm/firmware/iris5_ccf1.fw"`. | **Mudah / risiko rendah** (hapus prefix `../../odm/firmware/`). |
| **DRM ioctl ABI** | `libpwirisIoctlWrapper.so` mengirim `0x40106498` (`DRM_IOW(DRM_COMMAND_BASE + 0x58, 16 B)`). | `iris_uapi.h` memakai `0x52` & belum terdaftar di `mtk_drm_ioctls[]` (slot `0x58` kosong di `mediatek_drm.h`). | **Mudah / risiko rendah** (layout `struct msm_iris_operate_value` sudah identik `16` B). |
| **Jalur DSI Video-Mode** | RM69220 adalah **Video-Mode** (`MIPI_DSI_MODE_VIDEO`): stock memakai `iris_dsi_cmdq_gce`, `iris_send_cmd_with_vdo2cmd`, `iris_vdo_mode_send_cmd`/`_panel_cmd`, dan `abyp_ops` video-mode. | Donor (`oplus21641`) adalah panel **CMD-mode**: `iris_lp.c` hanya mengisi `abyp_ops` untuk `DSI_OP_CMD_MODE` dan belum ada jalur `vdo2cmd`/CMDQ GCE. | **Menengah–tinggi / risiko layar blank (*soft*)**: wajib uji bertahap (ABYP dulu, baru PT/VDO). |
| **Hook DRM/DSI/CRTC & Panel** | `15` titik hook di `mediatek_drm_v1.ko` + `9` API `iris_*` di `rm69220*.ko`. | `0` hook aktif di `mtk_dsi.c`, `mtk_drm_drv.c`, `mtk_drm_crtc.c`, `mtk_disp_ovl.c`, dan `panel-rm69220-vdo-x6871.c`. | **Layak secara bertahap** (Tahap 1 ABYP → Tahap 2 PT/VDO/MEMC). |

---

## 2. Inventaris Artefak Stock X6871 (`SP20`)

| Artefak Stock | Ukuran | MD5 | Peran |
|---|---:|---|---|
| `vendor_boot/.../mediatek_drm_v1.ko` | `8.233.856` B | `3ff19d17499f939e222fe4ebfcd9a107` | Driver DRM + 487 fungsi Iris5 (`iris_pure_i2c_bus_init`, FDT fw parser, jalur VDO/GCE, ioctl `0x58`) |
| `vendor_boot/.../rm69220_fhdp_dsi_vdo_dsc_csot_csot_144hz_x6871.ko` | `279.672` B | `b6e140201f7966ffa5bff532ddd46031` | Driver panel RM69220 dengan 9 panggilan API `iris_*` |
| `vendor/firmware/pxlw-rm69220_fhdp_dsi_vdo_dsc_csot_csot_144hz_x6871.fw` | `25.625` B | `fa6666fb3b6f511781619a7b56d31a1e` | DTB v17 (`pxlw,iris-lightup-config`, `VER:20240718.`, `chip-ver = 0x6935`) |
| `vendor/firmware/iris5.fw` | `168.248` B | `c4ac5567c51cf21a6c35530941663f07` | Firmware MCU Iris5 |
| `vendor/firmware/iris5_ccf1.fw` | `424.515` B | `2289dc298a762b6852ba2197de6322f9` | Tabel LUT/kalibrasi CCF1 |
| `vendor/firmware/iris5_ccf2.fw` | `2.997` B | `c9bcf3322f482b56c15105e521c0be7d` | Tabel LUT/kalibrasi CCF2 |
| `vendor/etc/irissoft_rm69220_fhdp_dsi_vdo_dsc_csot_csot_144hz_x6871.dat` | `131.168` B | `5ccb2ebad17828540b31c5752e401ff3` | Data kalibrasi Soft-Iris userspace (`iris_configs.xml`) |
| `vendor/lib64/libpwirisIoctlWrapper.so` | `51.376` B | `d0d4943b97f8b1432a8f8419089b2b2f` | Wrapper ioctl DRM userspace (`0x40106498`) |
| `vendor/lib64/hw/vendor.pixelworks.hardware.display-impl-i5.so` | `119.128` B | `7ace8def457aa9df46de0671540c5d28` | Implementasi HAL display Pixelworks Iris5 (`ro.odm.transsion.pixelworks.support=1`) |

---

## 3. Peta Hardware DTBO Stock (`fragment@19` & `fragment@45`)

### 3.1 `fragment@19` (`dsi0` & `panel1@0`)

```dts
__overlay__ {
    status = "okay";
    pxlw-iris-enable = <0x01>;

    panel1@0 {
        compatible = "rm69220,fhdp,dsi,vdo,dsc,csot,csot,144hz,x6871";
        vddi-gpios = <&pio 0x65 0x00>;
        reset-gpios = <&pio 0x29 0x00>;
        irisreset-gpios = <&pio 0x75 0x00>;
        irisabyp-gpios  = <&pio 0x17 0x00>;
        irisready-gpios = <&pio 0x18 0x00>;
        irisvdd-gpios   = <&pio 0x76 0x00>;
    };
};
```

Urutan GPIO dari disassembly `mediatek_drm_v1.ko` stock:
- **`_iris_set_vdd(val)`:** `devm_gpiod_get(dev, "irisvdd", GPIOD_OUT_HIGH)` → `gpiod_set_value(val)` → `usleep_range` → `devm_gpiod_put()`.
- **`_iris_reset_chip()`:** `devm_gpiod_get(dev, "irisreset", GPIOD_OUT_HIGH)` → `gpiod_set_value(0)` → `usleep_range(1000, 1001)` → `gpiod_set_value(1)` → `usleep_range(2000, 2001)` → `devm_gpiod_put()`.
- **`_iris_reset_chip_off()`:** `devm_gpiod_get(dev, "irisreset", GPIOD_OUT_HIGH)` → `gpiod_set_value(0)` → `devm_gpiod_put()`.
- **`_iris_init_one_wired()`:** mengambil `"irisabyp"` (`GPIOD_OUT_HIGH`) dan `"irisready"` (`GPIOD_IN`), lalu melepas handle (`devm_gpiod_put()`).

### 3.2 `fragment@45` (Bus I2C `100 kHz`)

```dts
__overlay__ {
    clock-frequency = <0x186a0>;
    pixelworks@26 { status = "ok"; compatible = "pixelworks,iris";     reg = <0x26>; };
    pixelworks@22 { status = "ok"; compatible = "pixelworks,iris-i2c"; reg = <0x22>; };
};
```

Di tree `6.18`, kedua driver I2C sudah cocok string `compatible`-nya:
- `iris_i2c.c`: `IRIS_COMPATIBLE_NAME = "pixelworks,iris-i2c"` (`@22`)
- `iris_i3c.c`: `IRIS_COMPATIBLE_NAME = "pixelworks,iris"` (`@26`, tetap `struct i2c_driver`)

---

## 4. Skema Firmware DTB `pxlw-rm69220_..._x6871.fw` & Siklus Boot

Berbeda dari donor OnePlus MT6895 (`OnePlusOSS/android_kernel_5.10_oneplus_mt6895` branch `oneplus/mt6895_v_15.0.0_ace`, `iris_lightup.c:1848`) yang menanamkan node `pxlw,iris-lightup-config` di dalam DTB kernel, stock X6871 menaruh seluruh konfigurasi lightup di `/vendor/firmware/pxlw-rm69220_fhdp_dsi_vdo_dsc_csot_csot_144hz_x6871.fw` (DTB v17, `25.625` B, `21` properti):

- Metadata & mode: `pxlw,iris-cfg-version = "VER:20240718."`, `pxlw,panel-type = "PANEL_OLED"`, `pxlw,low-power = [00 00 01]`, `pxlw,chip-ver = <0x6935>`, `pxlw,iris-tx-mode = [00]` (video-mode), `pxlw,panel-te = <0x78>`, `pxlw,ap-te = <0x78>`, `pxlw,panel-dimming-brightness = <0xfff>`.
- Packetization: `pxlw,pkt-payload-size = <0xc8>`, `pxlw,last-for-per-pkt = <0x02>`, `pxlw,pt-last-for-per-pkt = <0x02>`, `pxlw,min-color-temp = <0x9c4>`, `pxlw,max-color-temp = <0x2710>`, `pxlw,timing-cmd-map = [00]`.
- Urutan register & command list: `pxlw,iris-lightup-sequence-pre0`, `pre1`, `cont-splash`, `pxlw,iris-lightup-sequence`, `pxlw,iris-timing-switch-sequence`, `pxlw,iris-pq-default-val`, dan `pxlw,iris-cmd-list`.

**Kenapa aman untuk *first-stage init* & TWRP (Single `boot.img`):**

```mermaid
flowchart LR
    A["mtk_dsi_probe()"] --> B["iris_init() (I2C + debugfs, tanpa FW)"]
    B --> C["mtk_drm_bind() -> iris_parse_param()"]
    C --> D["Lazy FW mode (TWRP berhenti di sini, tetap ABYP)"]
    D --> E["/vendor mount -> HWC ioctl GET_DISPLAY_CAPS"]
    E --> F["iris_prepare() (1x): request_firmware pxlw-*.fw & iris5*.fw"]
    F --> G["Siap ioctl 0x40106498 (0x58) + PT/MEMC"]
```

1. `mtk_dsi_probe()` hanya memanggil `iris_init()` (mendaftarkan I2C `@22`/`@26` dan debugfs) tanpa membaca firmware.
2. `mtk_drm_bind()` memanggil `iris_parse_param()`: karena node `pxlw,iris-lightup-config` tidak ada di DTB kernel, driver beralih ke `dts_ops` mode firmware (*lazy*).
3. Di TWRP/recovery (tanpa `hwcomposer`), `iris_prepare()` tidak pernah terpanggil sehingga layar tetap berjalan normal di ABYP.
4. Di Android (setelah `/vendor` ter-mount dan bypass `firmware_load` 6.18-lts aktif), panggilan pertama `mtk_drm_get_display_caps_ioctl()` memicu `iris_prepare()` → `iris_parse_dts_ctx()` → `request_firmware("pxlw-rm69220_fhdp_dsi_vdo_dsc_csot_csot_144hz_x6871.fw")` + `iris_parse_lut_cmds()` (`iris5*.fw`).

---

## 5. Kontrak Userspace & Daftar Hook Stock

### 5.1 DRM ioctl (`libpwirisIoctlWrapper.so`)

Disassembly `irisConfigureIoctl`, `irisConfigureExIoctl`, dan `irisConfigureGetIoctl` pada `libpwirisIoctlWrapper.so` memakai satu kode ioctl yang sama:
- **`0x40106498`** = `_IOW('d', 0x98, 16)` = `DRM_IOW(DRM_COMMAND_BASE + 0x58, struct msm_iris_operate_value)`
- `struct msm_iris_operate_value` (`16` B pada aarch64): `{ u32 type; u32 count; void __user *values; }` — sudah identik dengan `iris_uapi.h:38-42`.
- Slot `0x58` pada `include/uapi/drm/mediatek_drm.h` saat ini bebas (di antara `DRM_MTK_SET_PQ_CAPS = 0x55` dan `DRM_MTK_GET_PANELS_INFO = 0x5a`).
- Fungsi query bawaan userspace: `irisGetFeatureIoctl` (`type = 33` / `IRIS_CHIP_VERSION`) dan `irisGetPanelInfoIoctl` (`type = 220`).

### 5.2 Titik Hook pada `mediatek_drm_v1.ko` Stock (`15` Lokasi)

| Pemanggil (`mediatek_drm_v1.ko`) | Target `iris_*` Stock |
|---|---|
| `mtk_dsi_probe` / `mtk_dsi_remove` | `iris_init`, `iris_set_mtk_dsi_op` / `iris_deinit` |
| `mtk_drm_bind` | `iris_parse_param` |
| `mtk_drm_get_display_caps_ioctl` | `iris_prepare` |
| `mtk_drm_ioctls[0x58]` | `mtk_drm_ioctl_iris_operate_conf` → `iris_operate_conf` |
| `mtk_drm_crtc_atomic_begin` / `_flush` | `iris_prepare_for_kickoff` / `iris_kickoff` |
| `mtk_dsi_change_vfp` / `mtk_dsi_timing_change` | `iris_switch` |
| `mtk_dsi_io_cmd` / `mtk_dsi_send_switch_cmd` | `iris_send_ddic_cmd` / `iris_vdo_mode_send_panel_cmd` |
| `mtk_dsi_esd_read` / `mtk_dsi_esd_cmp` | `iris_esd_read` / `iris_esd_cmp`, `iris_esd_exit_cmp` |
| `mipi_dsi_dcs_grp_write_gce` / `_mtk_dsi_host_transfer` | `iris_get_cmd_type` / `iris_print_cmd_desc` |
| `mtk_ovl_layer_config` | `iris_get_hdr_enable` |

### 5.3 Titik Hook pada `rm69220*.ko` Stock (`9` Simbol)

| Pemanggil (`rm69220*.ko`) | Target `iris_*` Stock |
|---|---|
| `lcm_probe` | `iris_loop_back_validate` |
| `lcm_prepare` | `iris_reset` (sebelum reset panel), `iris_enable(NULL)` & `iris_set_valid` (sesudah reset panel) |
| `lcm_unprepare` | `iris_disable(NULL)` & `iris_set_valid(2)` |
| `panel_ext_lcm_power_set(0)` | `iris_reset_off` (tepat sebelum `regulator_disable(vci/dvdd)`) |
| `lcm_dcs_write` | `iris_is_pt_mode`, `iris_panel_cmd_passthrough` |
| `lcm_setbacklight_cmdq`, `panel_hbm_set_cmdq`, `push_table_cb` | `iris_conver_one_panel_cmd` |

---

## 6. Keamanan Hardware & Strategi Penerapan Bertahap

- **Keamanan hardware:** tidak ada pengaturan tegangan berbahaya maupun penulisan flash permanen ke chip Iris (hanya 4 GPIO on/off, I2C, DSI, dan firmware volatile di RAM). Risiko bersifat *soft* (layar blank hitam apabila urutan ABYP/PT atau jalur VDO2CMD keliru), dan selalu dapat dipulihkan lewat `fastboot flash boot_a <backup>`.
- **Tahap 1 (Fondasi aman, mode ABYP-only):** perbaiki nama GPIO (`iris_gpio.c`), path firmware (`iris_def.h`), parser DTB v17 `pxlw-*.fw` (`iris_lightup.c`), serta wire `iris_init`/`iris_parse_param`/`iris_prepare` & manajemen `iris_reset_off`/`iris_reset` sambil mempertahankan chip tetap di `ANALOG_BYPASS_MODE`. Verifikasi via ADB bahwa I2C `@22`/`@26` ter-probe, firmware ter-parse tanpa error, TWRP & reboot TWRP normal (cek juga dampak pada gejala *half tint* *boot animation*).
- **Tahap 2 (Jalur VDO-mode + ioctl `0x58` + PT/MEMC penuh):** setelah Tahap 1 PASS di perangkat, tambahkan implementasi `struct iris_mtk_dsi_op` VDO-mode (`iris_dsi_cmdq_gce`, `iris_send_cmd_with_vdo2cmd`, `iris_vdo_mode_send_*`, `abyp_ops` video-mode), daftarkan DRM ioctl `0x58`, dan pasang seluruh hook CRTC/DSI/panel.
- **Tahap 3 (Validasi fitur & backport `6.12`):** uji live `IrisHWC` / `vendor.pixelworks.hardware.feature-service` / transisi 60–120–144 Hz / Game MEMC / screen off-on, lalu sinkronkan commit ke `x6871-android16-6.12`.
