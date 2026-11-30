# Perangkat Khusus X6871 dari Overlay Stock (DTBO)

Halaman ini merangkum komponen hardware yang **ditambahkan Infinix khusus untuk
X6871** di atas platform dasar MediaTek MT6895 (berasal dari `dtbo.img` stock
`fragment@0`–`fragment@73`, terpisah dari *base DTB* `vendor_boot` yang memuat
916 node platform).

Praktis seluruh komponen khas Infinix GT 20 Pro berada di sini: panel layar &
layar sentuh, chip display **Pixelworks Iris**, kamera beserta sensor/EEPROM/
flash, sidik jari, NFC, amplifier speaker, LED indikator belakang, motor getar
(haptic), dan seluruh stack pengisian daya cepat Transsion. Untuk daftar lengkap
seluruh platform termasuk SoC dasar MT6895, lihat [DEVICES.md](DEVICES.md).

## Ringkasan untuk Pengguna

Dari **62** komponen aktif di overlay (`57` unik hanya di overlay, `5` ikut
muncul di *base* berupa 4 regulator tetap dan `lk_charger`), **tidak ada
driver yang tidak cocok (`0 MISMATCH`)**: `50` ditangani modul kernel (`.ko`),
`6` terpasang *built-in*, `2` berupa node data/platform, dan `4` tanpa driver
terpisah.

- **Semua komponen fisik utama tercover:** lampu flash kamera (`frag@53`:
  `ocp81375_v4l2`, `sgm37864_v4l2`) sudah diperbaiki pada commit `7cdb969799b3`
  agar cocok dengan `dtbo.img` stock; chip display **Pixelworks Iris**
  (`frag@45/pixelworks@22` dan `@26`) terkompilasi langsung di dalam modul
  `mediatek_drm_v1.ko`.
- **Semua komponen fungsional di overlay sudah tercover:** dari 4 node tanpa
  driver terpisah (`tc_adapter_control`, `tc_trancare`, `tc_pe5`,
  `md1_sim1_hot_plug_eint-eint`), tidak ada yang menghilangkan fungsi hardware
  maupun *battery health*. Hasil RE biner `tc_trancare.ko` stock memastikan
  `tc,trancare` hanya jembatan telemetri ke `transsion_tranlog.ko` (**skip**),
  sementara *battery health* dan `bat_cycle` tetap disediakan langsung oleh
  `tc_charger_framework`. Penjelasan lengkap ada di
  [DEVICES §Temuan](DEVICES.md#temuan).

## Tabel Perangkat Overlay

*(Sebaran teknis: `module=50, builtin=6, dt=2, tidak ada=4`; arti kolom `Asal`
sama dengan tabel di [DEVICES.md](DEVICES.md#ringkasan).)*

### USB / Type-C / Charging

| Node | compatible | Driver | Asal | juga di base |
|---|---|---|---|---|
| `frag@1/sliptswitch_gpio_audioswitch` | `transsion,sliptswitch-gpio-audioswitch` | `splitswitch-gpio` | source | **tidak** |
| `frag@22` | `transsion,extcon-usb` | `tran_extcon_usb` | source | **tidak** |
| `frag@27/hl7139_master@55` | `richtek,hl7139a` | `tc_hl7139a` | source | **tidak** |
| `frag@28/hl7139_slave_change@55` | `richtek,hl7139a` | `tc_hl7139a` | source | **tidak** |
| `frag@29/usb_control` | `transsion, usb_control` | `tran_usb_ctrl` | source | **tidak** |
| `frag@32/pca_tfcp_ta` | `tc,pca_tfcp_ta` | `pca_tfcp_ta` | source | **tidak** |
| `frag@32/tc_pd_adapter` | `tc,pd_adapter` | `tc_pd_adapter` | source | **tidak** |
| `frag@33/tfcp_ta@1b` | `tc,tfcp_ta` | `tc_tfcp_ta` | source | **tidak** |
| `frag@37/ambient_detect` | `tc,ambient_detect` | `tc_ambient_temp_det` | source | **tidak** |
| `frag@37/pid_chg` | `tc,pid_chg_algo` | `tc_pid_chg_algo` | source | **tidak** |
| `frag@37/tc_30` | `transsion,tc30_charger` | `tc_tc30_algo` | source | **tidak** |
| `frag@37/tc_adapter_control` | `transsion, adapter_control` | — | tidak ada | **tidak** |
| `frag@37/tc_auto_test` | `tc,auto_test` | `tc_auto_test` | source | **tidak** |
| `frag@37/tc_chgtype` | `tc_chgtype` | `tc_chg_type_det` | source | **tidak** |
| `frag@37/tc_gauge` | `tc_gauge` | `tc_gauge` | source | **tidak** |
| `frag@37/tc_hvdcp20` | `transsion,hvdcp20_charger` | `tc_hvdcp20_algo` | source | **tidak** |
| `frag@37/tc_lcd` | `tc,lcd` | `tc_lcd_notify` | source | **tidak** |
| `frag@37/tc_misc` | `tc,misc_intf` | `tc_misc_intf` | source | **tidak** |
| `frag@37/tc_pd` | `transsion,pd_charger` | `tc_pd_algo` | source | **tidak** |
| `frag@37/tc_pe2` | `transsion,pe20_charger` | `tc_pe20_algo` | source | **tidak** |
| `frag@37/tc_pmic` | `tc_pmic` | `tc_pmic` | source | **tidak** |
| `frag@37/tc_tcpc` | `tc_tcpc` | `tc_tcpc` | source | **tidak** |
| `frag@37/tc_trancare` | `tc,trancare` | — | tidak ada | **tidak** |
| `frag@37/temp_forecast` | `tc,temp_forecast` | `tc_temp_forecast` | source | **tidak** |
| `frag@37/tran_otg` | `tran,otg_fun` | `tc_otg_ctrl` | source | **tidak** |
| `frag@38` | `tc,charger` | `tc_charger_framework` | source | **tidak** |
| `frag@43` | `mediatek,lk_charger` | — | node platform | ya |
| `frag@5/tran_ldo@28` | `tran,tran_ldo` | `tran_ldo` | source | **tidak** |
| `frag@63/tran_ldo@28` | `tran,tran_ldo` | `tran_ldo` | source | **tidak** |

### Display / Touch / LED

| Node | compatible | Driver | Asal | juga di base |
|---|---|---|---|---|
| `frag@1/led@6` | `mediatek,lcd-backlight` | — | node platform | **tidak** |
| `frag@19/panel1@0` | `rm69220,fhdp,dsi,vdo,dsc,csot,csot,144hz,x6871` | `panel_rm69220_vdo_x6871` | source | **tidak** |
| `frag@2` | `mediatek,disp-leds` | `leds_mtk_disp` | source | **tidak** |
| `frag@24/tran_led_core` | `tran,led_core` | `tran_led_core` | source | **tidak** |
| `frag@25/aw22xxx_led@6a` | `awinic,aw22xxx_led` | `leds-aw22xxx` | source | **tidak** |
| `frag@45/pixelworks@22` | `pixelworks,iris-i2c` | `drivers/gpu/drm/mediatek/mediatek_v2/v1/iris_i2c.c` | built-in | **tidak** |
| `frag@45/pixelworks@26` | `pixelworks,iris` | `drivers/gpu/drm/mediatek/mediatek_v2/v1/iris_i3c.c` | built-in | **tidak** |
| `frag@47/touch@0` | `goodix,gt9916` | `gt9916_common` | source | **tidak** |

### Kamera / Flash

| Node | compatible | Driver | Asal | juga di base |
|---|---|---|---|---|
| `frag@51/seninf_csi_port_0` | `mediatek,seninf` | `mtk_cam_isp` | source | **tidak** |
| `frag@51/seninf_csi_port_1` | `mediatek,seninf` | `mtk_cam_isp` | source | **tidak** |
| `frag@51/seninf_csi_port_2` | `mediatek,seninf` | `mtk_cam_isp` | source | **tidak** |
| `frag@51/seninf_csi_port_3` | `mediatek,seninf` | `mtk_cam_isp` | source | **tidak** |
| `frag@58/camera_af_main@0C` | `mediatek,aw8601af` | `aw8601af` | source | **tidak** |
| `frag@58/camera_eeprom0@50` | `mediatek,camera_eeprom` | `camera_eeprom_v4l2` | source | **tidak** |
| `frag@58/sensor0@10` | `mediatek,imgsensor` | `imgsensor` | source | **tidak** |
| `frag@59/camera_eeprom1@51` | `mediatek,camera_eeprom` | `camera_eeprom_v4l2` | source | **tidak** |
| `frag@59/sensor1@4A` | `mediatek,imgsensor` | `imgsensor` | source | **tidak** |
| `frag@60/sensor2@10` | `mediatek,imgsensor` | `imgsensor` | source | **tidak** |
| `frag@61/sensor3@10` | `mediatek,imgsensor` | `imgsensor` | source | **tidak** |

### Audio

| Node | compatible | Driver | Asal | juga di base |
|---|---|---|---|---|
| `frag@1/tran_audio_controller` | `tran-audio-controller` | `tran_audio_control` | source | **tidak** |
| `frag@5/fs15xx_pa@34` | `foursemi,fs15xx` | `snd_soc_fs1599` | source | **tidak** |
| `frag@5/fs15xx_pa@35` | `foursemi,fs15xx` | `snd_soc_fs1599` | source | **tidak** |

### Connectivity (WiFi/BT/GPS/NFC/FM)

| Node | compatible | Driver | Asal | juga di base |
|---|---|---|---|---|
| `frag@9/nfc_nxp@28` | `nxp,pn544` | `nfc_i2c` | source | **tidak** |

### Fingerprint / Secure / TrustZone

| Node | compatible | Driver | Asal | juga di base |
|---|---|---|---|---|
| `frag@13/fingerprint@0` | `tran_fp_legacy` | `tran_fp` | source | **tidak** |

### PMIC / Regulator / Thermal

| Node | compatible | Driver | Asal | juga di base |
|---|---|---|---|---|
| `frag@6/LDOEN6` | `regulator-fixed` | `kernel-6.12/drivers/regulator/fixed.c` | built-in | ya |
| `frag@64/gpioldo_iovdd` | `regulator-fixed` | `kernel-6.12/drivers/regulator/fixed.c` | built-in | ya |
| `frag@64/ldoid7en` | `regulator-fixed` | `kernel-6.12/drivers/regulator/fixed.c` | built-in | ya |
| `frag@64/vs2pmu` | `regulator-fixed` | `kernel-6.12/drivers/regulator/fixed.c` | built-in | ya |

### Modem / Jaringan seluler

| Node | compatible | Driver | Asal | juga di base |
|---|---|---|---|---|
| `frag@73` | `mediatek,md1_sim1_hot_plug_eint-eint` | — | tidak ada | **tidak** |

### Lain-lain

| Node | compatible | Driver | Asal | juga di base |
|---|---|---|---|---|
| `frag@31` | `tc_pe5` | — | tidak ada | **tidak** |
| `frag@50/haptic_hv@5A` | `awinic,haptic_hv` | `tran_richtap_haptic_hv` | source | **tidak** |
| `frag@53/ocp81375_v4l2@63` | `mediatek,ocp81375_v4l2` | `ocp81375_v4l2` | source | **tidak** |
| `frag@53/sgm37864_v4l2@64` | `mediatek,sgm37864_v4l2` | `sgm37864_v4l2` | source | **tidak** |

## Cara regenerasi

Untuk pengembang: gunakan `DT_DIR`, `WORK`, dan indeks modul dari
[DEVICES](DEVICES.md#cara-regenerasi):

```sh
M=x6871-kernel-manifest/tools
./"$M"/dts-devices.py "$DT_DIR"/overlay.dts > "$WORK"/dev-overlay.tsv
./"$M"/dts-devices.py "$DT_DIR"/base.dts > "$WORK"/dev-base.tsv
BASE_TSV="$WORK"/dev-base.tsv ./"$M"/dt-device-table.py \
    "$WORK"/dev-overlay.tsv "$WORK"/compat-map.tsv \
    "$WORK"/compat-src.txt "$WORK"/src-module.tsv "$WORK"/compat-dtsi.txt
```
