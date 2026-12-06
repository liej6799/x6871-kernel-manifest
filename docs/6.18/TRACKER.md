# Tracker 6.18 — Status Isu, Verifikasi, dan Known Limitation

Diperbarui: 2026-12-06 (UTC)

> Dokumen ini berfokus pada **analisis akar masalah, bukti log, commit fix, dan *known limitation*** pada port 6.18.
> Untuk **status uji perangkat terkini, checklist item yang belum terverifikasi penuh, dan MD5 build terbaru**, lihat [`STATUS.md`](STATUS.md) (sumber tunggal status uji).
>
> Prinsip utama: **image selalu memakai DTB/DTBO stock**. DT di tree tidak
> dipakai untuk membuat image, jadi jangan mengubah DT tree untuk mengejar
> error log. Node yang disabled di stock tetap disabled; jangan menambah node,
> event, atau thermal zone yang tidak ada di stock.
>
> Log mentah disimpan lokal dan tidak disertakan di repo. Bukti di dokumen
> ini dikutip sebagai baris log, bukan nama file lokal.

## 1. Ringkasan

Daftar topik dan keputusan teknis di dokumen ini (status uji perangkat terkini
dirawat terpusat di [`STATUS.md`](STATUS.md)):

| Bagian | Topik | Fokus dokumen |
|---|---|---|
| §3 | Crash / Oops & EMI MPU / RCU stall | Analisis 7 Oops, RCU stall, `EMIMPU` + bukti `0` kemunculan di `6.18.65` (**ditutup**) |
| §4 | ADSP | Keputusan **skip** karena `disabled` di DTB stock (`total 0` core) |
| §5.1–§5.4 | Video VP8/VP9/AV1, VENC/AIE, DPE `v4l2_fh`, CMDQ, Thermal LVTS | Akar masalah, commit fix, dan bukti PASS di `6.18.65` (**ditutup**) |
| §5.5 | `tranhalconfig` | Isu userspace/SELinux (`222` AVC, `audit_lost: 21` di boot `6.18.65`) |
| §5.6–§5.7 | `fpsgo`/`trans_sched` & TEE/Widevine | **Known limitation / skip** (tanpa source wrapper / isu provisioning TEE) |
| §5.8 | Touch (`gt9916_common` + `adaptive-ts`) | Rekonstruksi endpoint HAL `ITrantp`, pengukuran `~352–354 Hz`, dan skenario uji `report_rate_switch=1` |
| §5.9 | Display dual-pipe (`mtk_disp_c3d` & `panel-rm69220`) | Analisis dual-pipe C3D & urutan shutdown/reset panel TWRP, commit fix, dan langkah diagnostik |
| §5.10 | Stabilitas (hang senyap 29 November 2026) | Bukti `ramoops` `gc985884f48da`, 4 commit fix scheduler/`task_turbo`, dan prosedur tangkap log |
| §5.11 | SensorHub Transsion — uji live & follow-up | v3–v8 **PASS di device** untuk CWB RGB/ALS OLED (R/B `[B, G, R]`, `/proc/rgb_screeninfo` `0666` `5:R:G:B`, siklus `bl=0`), **`Elliptic Proximity`**, **CAM_CAL OTP (`3A_GAIN`/`SHADING_TABLE`/`PDAF`)**, dan **OIS OTP (`12035`/`11409`) + `dw9828` (`~250 Hz`) + SCP `700 MHz`**; hardening v10 **PASS live parsial** (`stats`/HWC/state monitor/CWB); sisa uji fisik fokus/OIS, deep suspend, & restore NV pasca SCP recovery ([`STATUS.md`](STATUS.md)) |
| §5.12 | Kamera makro/depth `gc02m3*` | Paritas `0x0101=0x03` & `IMAGE_HV_MIRROR` sesuai biner stock pada `gc02m3macro_mipi_raw` + sibling `gc02m3_mipi_raw` (`0f7a30c` / `6.12` `78ddc2f`); compile & `8/8` ABI PASS, sudah diuji live ([`STATUS.md`](STATUS.md)) |
| §5.13–§5.14 | SuperCharge TFCP/RFC 45 W & PD/PPS 68 W `chg_speed` | Perbaikan protokol TFCP/RFC (`a61bedecd305`..`750173b998c9`, validasi TFCP 45 W ditunda) & analisa batasan ~22 W `chg_speed=MID` pada PD 68 W ([`STATUS.md`](STATUS.md)) |
| §5.15 | Foto post-processing intermiten hitam (`s5khm6sx_mipi_raw` & `mtk-mml`) | Audit biner kamera/post-processing terhadap stock; perbaikan paritas mode/FMC/AWB/`sf_*` pada `s5khm6sx_mipi_raw` (`6ed2725` / `6.12` `422b53f`) dan cache sync CPU sebelum `v4l2_m2m_buf_done()` pada `mtk-mml` (`ea5ef71e55c9` / `6.12` `c6da71519460`); status uji di [`STATUS.md`](STATUS.md) |
| §6 | Error minor (13 item) | Pemisahan 4 item fixed vs 9 item skip paritas stock/userspace |

## 2. Metode dan Cakupan

- Enam log `dmesg` dari beberapa boot, tiga belas log `pstore`, dua log
  `logcat`, dan satu log TWRP.
- Pencarian difokuskan pada: `Oops`, `Internal error`, `WARNING: CPU`,
  `rcu_preempt detected stalls`, `Call trace`, `SMPU`, `MIUMPU`, `v4l2`,
  `cmdq`, `mml`, `thermal`, `adsp`, `TEE`, `Widevine`, `SELinux: avc: denied`,
  dan `init: ... failed`.
- Setiap crash dicocokkan dengan commit di branch `x6871-android17-6.18`
  (device modules) atau branch vendor `x6871-android17-6.18`.
- DTB/DTBO stock diperiksa dari image stock. DTBO stock tidak meng-override
  ADSP; status `disabled` berasal dari DTB `vendor_boot` stock.
- Pipeline image memakai DTB stock: `tools/repack-vendor-boot-latest.sh`
  mewajibkan `dtb` byte-identical dengan packer base. DT di tree hanya
  dipakai untuk build modul, bukan sebagai sumber DTB image.

## 3. Crash/Oops yang Sudah Punya Fix

**Status:** Seluruh crash/Oops pada tabel di bawah resmi **ditutup** (terverifikasi PASS pada uji live `6.18.65`, `0` kemunculan).

Semua temuan di bawah sudah punya commit yang menyasar signature yang sama
dan telah terverifikasi **PASS** pada uji live `6.18.65` (lihat hasil
verifikasi di bawah tabel).

| Gejala | Fix yang cocok |
|---|---|
| Oops `__pi_strcmp` dari `load_ko_addr_list [mrdump]` | `3fd701c` mrdump section attrs; `089b49c` treewide mrdump API |
| Oops CFI di `ufshcd_add_uic_command_trace` | `6d2e8d1` UFS tracepoint prototypes; `3661489` UFS headers |
| Oops `tfa_debug_probe [atf_logger]` | `54d86b4` ATF debug mapping |
| Oops `device_link_add` setelah `mtk_ipesys_me_probe: larb node not found` | `b6da48e` ipesys ME SMI LARB (vendor; `5e9b2d8` di `6.12`) |
| Oops `vidioc_vdec_querycap` | `41f442c` querycap file handle |
| Oops `vidioc_vdec_s_fmt` | `29ba44c` V4L2 ioctl NULL priv |
| Oops `mtk_aie_s_fmt_out_mp` | `96f4120` mtk-aie NULL fh (vendor) |
| `[MIUMPU]srinfo_r 3` + `rcu_preempt detected stalls` | `6ebc4934a74a` replay APU IOMMU setelah RCX power on |

Untuk EMI MPU/RCU stall, `6ebc4934a74a` adalah fix utama:

```text
The uP then runs with PT_BASE=0 and every translation faults
into SRINFO=3 SMPU violations that pin CPU0 in the hardirq handler.
```

Commit `32a2cb4`/`f09133d` hanya membatasi log dan `md_handler`, bukan
memperbaiki akar masalah. Jadi `pstore` yang menunjukkan `srinfo_r 3` dan
RCU stall tidak lagi dihitung sebagai isu terbuka.

**Hasil verifikasi live (`6.18.65-android17-6-g39d19ad1a460-rama982-4k`):**
**PASS** — pengecekan `dmesg` sepanjang pengujian kamera, perekaman video,
decode VP9/H.264, charger replug, dan kontrol touch mencatat **0 kemunculan**
untuk seluruh pola berikut:

```text
Internal error: 0
WARNING: CPU: 0
rcu_preempt detected stalls: 0
[MIUMPU]srinfo_r 3: 0
EMIMPU: 0
```

Selain itu, jalur `mtk-aie-5.3 15310000.aie` menutup stream dengan bersih
(`STREAM STOP` dan `[mtk_aie_hw_disconnect] stream_count:0 map_count0`)
tanpa Oops `mtk_aie_s_fmt_out_mp` (`96f4120`). Tabel crash di atas resmi
**ditutup**.

## 4. ADSP: Stock DTB Disabled, DT Tree Tidak Dipakai

**Status:** **Known limitation / skip** (ADSP `disabled` di DTB stock; audio berjalan via SCP/`fs15xx`).

DTB `vendor_boot` stock menunjukkan:

```text
adspsys@1e000000      status = "disabled";
adsp-core0@1e020000   status = "disabled";
adsp-core1@1e090000   status = "disabled";
```

DT di tree memang masih `okay`, tetapi DT tersebut **tidak dipakai untuk
image**. Jangan revisi `mt6895.dts` untuk kasus ini.

Log historis menunjukkan:

```text
adsp_system_bootup fail ret(-14)
[IPI][COM] ipi_dsp_id_to_adsp_cid(), invalid cid 0, total 0   (77x)
adsp_register_feature, feature 'voip' not in any core_set
snd-audio-dsp: ASoC error (-1): at snd_soc_component_open()  (15x)
```

Log tersebut konsisten dengan DTB yang mengaktifkan ADSP. Kalau sekarang
image selalu memakai DTB stock, log itu tidak relevan untuk build stock dan
tidak perlu dikejar dengan mengubah DT tree.

**Keputusan:** jangan kejar ADSP dan jangan ubah DT tree. Audio stock
berjalan lewat jalur SCP (`snd-scp-ultra`), bukan ADSP.

Kalau `adsp_system_bootup fail` masih muncul pada boot dengan DTB stock:

1. Pastikan `dtb` di `vendor_boot` hasil repack identik dengan stock.
   `tools/repack-vendor-boot-latest.sh` sudah memverifikasi ini secara
   byte-identical.
2. Pastikan tidak ada DTB/DTBO kustom yang mengaktifkan ADSP.
3. Kalau DTB sudah benar, periksa driver: `adsp_system_bootup()` tetap
   dipanggil saat module init meskipun tidak ada core. Perbaikannya di
   driver, bukan di DT tree.

Catatan: card `snd-audio-dsp` juga ada di DT stock. Jadi error ASoC DSP bisa
saja masih muncul jika userspace tetap membuka PCM DSP. Itu bukan alasan
untuk mengaktifkan ADSP.

**Hasil verifikasi live (`6.18.65-android17-6-g39d19ad1a460-rama982-4k`):**
pada pengecekan boot segar (`up 0 min`) sebelum ring buffer tergulir,
terkonfirmasi kasus butir 3 di atas: karena DTB stock memiliki `total 0`
core (`disabled`) namun module init tetap memanggil `adsp_system_bootup()`,
awal boot mencatat sekali `adsp_system_bootup fail ret(-14)` dan 80x
`invalid cid 0/1, total 0` lalu berhenti setelah init:

```text
[    5.776236] adsp_system_bootup fail ret(-14)
[    5.778138] [IPI][COM] ipi_dsp_id_to_adsp_cid(), invalid cid 0, total 0
[    5.778149] [IPI][COM] ipi_dsp_id_to_adsp_cid(), invalid cid 1, total 0
```

Hal ini menegaskan `dtb` stock aktif (`total 0` core) dan tidak menghambat
audio `fs15xx` (`6-0034`/`6-0035`); ADSP tetap berstatus non-bug / skip.

## 5. Temuan Non-Crash dan Rencana Fix

### 5.1 Video VP9 — prioritas utama user-facing

**Status:** **Terverifikasi PASS di `6.18.65`** (VP9, VP8, AV1, dan H.264/VENC 1080p@30fps berfungsi; `0` error).

**Gejala:**

```text
vdec_vcp_decode() - unsupported (-1,-1)
vdec_vcp_decode() VP9 header rejected: changed=0x4 payload=644324 length=2094080 offset=0 flags=0x0
vb2ops_vdec_buf_queue: Error!! Codec driver not support the file!
vidioc_vdec_qbuf: Call on QBUF after unrecoverable error   (15x)
mtk_vdec_g_v_ctrl: Error!! Cannot get param                (7x)
```

**Temuan dan hasil uji perangkat:**

- Uji build DMA-BUF sync VP9 (`7c48ebd`, sync scatterlist + `dma_wmb()`
  sebelum `DEC_START`) tetap gagal di perangkat (Story tetap hitam;
  VP9 masih ditolak `changed=0x4`, `offset=0`, payload berisi data).
  Karena tidak efektif dan modul stock juga tidak melakukannya, `7c48ebd`
  di-revert oleh commit `213a184315ef`.
- Debug runtime dengan `mtk_v4l2_dbg_level=3` memastikan CPU membaca header
  keyframe VP9 Profile 0 yang valid (sync code `49 83 42`) dengan dimensi
  `540×960` dan `720×1280`, bitstream IOVA `0x12fe00000` di dalam aperture
  Video uP VDEC `0x110000000..0x12fffffff`, serta alokasi 3×
  `MEM_TYPE_FOR_SW` dan 3× `MEM_TYPE_FOR_HW_CACHE` berhasil dengan IOVA
  nonzero. VCP mengirim `B001` (`DEC_START_DONE`) dengan status `-1`.
- Audit biner modul stock SP20 (`vcp.ko`, `vcp_status.ko`,
  `mtk_iommu.ko`, `mtk-vcodec-common.ko`, `mtk-vcodec-dec.ko`) dibanding
  build 6.18 menunjukkan paritas pada tabel `vcp_reserve_mblock`,
  `feature_table`, `vcp_io_devs`, `mt6895_multi_dom_mm`, `flags` IOMMU
  MT6895, `vdec_vsi`/IOCTL/VCP probe, dan helper map DMA-BUF (selisih di
  `vcp.ko` hanya ukuran `vcp_ipidev` 136 vs 128 B, PM/logger ops, dan
  wrapper API 6.18).
- Ditemukan bug terpisah pada `mtk_vcodec_drv.h`: reset `VENC_H264 = 1`
  memperkecil `VDEC_VENC_MAX` menjadi `8`, sehingga `mtk_dec_tput_init()`
  selalu gagal memuat 12 entri `max-op-rate-table` dan `throughput-table`
  dari DTB stock. Diperbaiki oleh commit `a719a23cee6d` dengan memulihkan
  `VDEC_VENC_MAX = 20` tanpa mengubah ID `VENC_H264..VENC_H263` (sudah
  termasuk dalam build `6.18-lts` dan lolos uji live di `6.18.65` dengan
  `0` error `tput`/`max-op-rate`).

- Uji live V4L2 M2M pada `/dev/video3` di profil `6.18-lts` mengonfirmasi
  H.264 dan HEVC 720×1280 (`mtk_mm` DMA-BUF) **PASS** (`Init Vdec OK`,
  `B001 status=0`, `DQEVENT changes=0x1`, alokasi UBE `14681088` byte),
  sedangkan VP9 (`82 49 83 42`, 720×1280) gagal identik (`B001 status=-1`,
  `changed=0x4`) pada semua mode buffer (`mtk_mm`, `mtk_mm-uncached`,
  `system`, dan `mmap`), dan VP8 gagal pada `check_codec_id`.
- **Akar masalah terbukti** dari trace live `VCU_IPIMSG_DEC_CHECK_CODEC_ID`
  dan disassembly `vcp_dec_ipi_handler` pada `mtk-vcodec-dec.ko` stock SP20:
  firmware VCP dan modul stock melewati slot `4` di `enum mtk_codec_type`,
  memetakan `VDEC_VP8 = 5`, `VDEC_VP9 = 6` (memiliki varian `svp=1`), ...,
  `VDEC_AV1 = 13`. Karena slot `4` hilang di tree, `VDEC_VP8..VDEC_AV1`
  bergeser `-1` sehingga `check_codec_id()` untuk VP9 menganggap
  `VDEC_VP9 == 5`, menolak `id=6` (VP9 VCP) dan membuka decoder VP8 (`id=5`)
  untuk bitstream VP9 (alokasi 4 buffer kecil tanpa UBE 14 MB), lalu
  firmware langsung menolak header VP9 dengan `changed=0x4`. Bug yang sama
  juga ada di tree `6.12`.

**Fix:**

- Commit `ac2e63fe0411` menetapkan `VDEC_VP8 = 5` di
  `drivers/media/platform/mtk-vcodec/mtk_vcodec_drv.h`, menyelaraskan ID
  decoder `VDEC_VP8..VDEC_AV1` ke `5..13` tanpa mengubah `VENC_H264..VENC_H263`
  (`1..7`) maupun `VDEC_VENC_MAX = 20`.
- Fix lintas-branch untuk `6.12` juga sudah di-commit ke
  `x6871-android16-6.12` (`5f5e6db` untuk `VDEC_VENC_MAX = 20` dan `b59e7dd`
  untuk `VDEC_VP8 = 5`; belum dibuild `6.12` sesuai aturan).

**Verifikasi:**

- Disassembly `vcp_dec_ipi_handler` pada `mtk-vcodec-dec.ko` build `6.18-lts`
  memastikan ID decoder `1..3`, `5..13` (VP8=`5`, VP9=`6`, AV1=`13`) cocok
  dengan stock. Build penuh `6.18.65-android17-6-g39d19ad1a460-rama982-4k`
  lulus **8/8** `verify-kmi-abi.py` (487 modul runtime, `9.843` simbol ABI,
  0 mismatch/unresolved) dengan set 5 image:
  - `boot-lz4.img`: `b62605570ef07c9ffe5a7fe4aaf1040d`
  - `system_dlkm.flatten.erofs.img`: `8857cbd0d7de0bbaf087cbe80e0253ec`
  - `vendor_boot.img`: `ea13b6dfe2de10b20f8a046d40c429f3`
  - `vendor_dlkm.img`: `c7aa223e09de1b1b50545edcb1fc0a08`
  - `odm_dlkm.img`: `773a5910abfac89c2dbd4fcf7bd74613`
- **Hasil verifikasi live di perangkat (`6.18.65`) — VP9 PASS:**
  - `check_codec_id ipi id 6 svp 0 is correct`: **25x** (`0` penolakan).
  - `Init Vdec OK bs VP90`: **25 sesi** (`360x640`, `540x960`, `720x1280`,
    hingga `1080x1920` `M2CS`), DVFS adaptif aktif (`update adaptive op 0 -> 31`),
    dan progres frame (`decoded_cnt:77 -> 138`).
  - `0` error `B001`, `MTK_V4L2_ERR`, `VP9 header rejected`, `tput`, maupun
    `max-op-rate`.
  - Video encoder (`mtk-vcodec-enc`) juga **PASS** pada rekaman `1920x1080`
    30 fps (`vb2ops_venc_start_streaming(): fmt 0x6, P/L 4/11, w/h 1920/1080, buf 1920/1080, fps/bps 30/20000000(0)`
    -> `vidioc_encoder_cmd=1` -> `vb2ops_venc_stop_streaming` -> `fops_vcodec_release`,
    `0` `MTK_V4L2_ERR`).

```text
[  218.137319] check_codec_id ipi id 6 svp 0 is correct
[  218.137595] [MTK_V4L2] level=0 vdec_vcp_init(),1409: [82] VP90(1) Decoder Instance >> 000000005d094521, ap_inst_addr ffffff8074300010
[  218.142513] [MTK_V4L2] level=0 vb2ops_vdec_buf_queue(),3976: [82] Init Vdec OK bs VP90 fm M21S, wxh=384x640 pic wxh=360x640 bitdepth:8 lo:0 sz[0]=0x5a000 sz[1]=0x0 num_planes 1, fb_sz[0] 368640, fb_sz[1] 0, BS
[  219.760312] [MTK_V4L2_DVFS_QOS] mtk_vdec_dvfs_monitor_op_rate(),910: [VDVFS][VDEC][ADAPTIVE][82] update adaptive op 0 -> 31
[  220.162814] [MTK_V4L2_DVFS_QOS] mtk_vdec_check_alive_work(),2257: [VDVFS] ctx:82, active:1, decoded_cnt:77, last_decoded_cnt:0
[  222.182291] [MTK_V4L2_DVFS_QOS] mtk_vdec_check_alive_work(),2257: [VDVFS] ctx:82, active:1, decoded_cnt:138, last_decoded_cnt:77
[  255.658346] [MTK_V4L2] level=0 vb2ops_vdec_buf_queue(),3976: [104] Init Vdec OK bs VP90 fm M2CS, wxh=1088x1920 pic wxh=1080x1920 bitdepth:8 lo:1 sz[0]=0x300140 sz[1]=0x0 num_planes 1, fb_sz[0] 3146048, fb_sz[1] 0, BS
```

- **Hasil verifikasi live di perangkat (`6.18.65`) — VP8 & AV1 PASS:**
  diuji dengan sampel `ffmpeg` (4 detik, `120` packet) lewat pipeline
  MediaCodec hardware nyata (`c2.mtk.vpx.decoder` dan `c2.mtk.av1.decoder`
  -> V4L2 `mtk-vcodec-dec` -> VCP, dengan `ABinderProcess_startThreadPool()`
  aktif):
  - **VP8 720p (`libvpx`, profile 0, `c2.mtk.vpx.decoder`):**
    - Mode `surface`: `120/120` frame terdekode, `120/120` frame piksel non-zero,
      `acquired_images=120`, `eos=1`, `0.909 s` (**`132.0 fps`**).
    - Mode `bytebuffer`: `120/120` frame, `120/120` non-zero, `eos=1`,
      `0.927 s` (**`129.4 fps`**).
  - **AV1 720p & 1080p (`libsvtav1`, Main Profile `yuv420p`, `c2.mtk.av1.decoder`):**
    - 720p `surface`: `120/120` frame, `120/120` non-zero,
      `acquired_images=120`, `eos=1`, `0.526 s` (**`228.0 fps`**).
    - 720p `bytebuffer`: `120/120` frame, `120/120` non-zero, `eos=1`,
      `0.577 s` (**`208.1 fps`**).
    - 1080p `surface`: `120/120` frame, `120/120` non-zero,
      `acquired_images=120`, `eos=1`, `1.086 s` (**`110.5 fps`**).
  - Selama seluruh rangkaian uji VP8 & AV1: `MTK_V4L2_ERR: 0`, `B001: 0`,
    `rejected: 0`, `unsupported: 0`, `Internal error: 0`, `WARNING: CPU: 0`,
    `EMIMPU: 0`, `MIUMPU: 0`, `rcu_preempt: 0`.

```text
[ 1956.213519] check_codec_id ipi id 5 svp 0 is correct
[ 1956.213891] [MTK_V4L2] level=0 vdec_vcp_init(),1409: [165] VP80(1) Decoder Instance >> 000000009991becc, ap_inst_addr ffffff80a79f9010
[ 1956.215739] [MTK_V4L2] level=0 vb2ops_vdec_buf_queue(),3976: [165] Init Vdec OK bs VP80 fm M21S, wxh=1280x736 pic wxh=1280x720 bitdepth:8 lo:0 sz[0]=0x159000 sz[1]=0x0 num_planes 1, fb_sz[0] 1413120, fb_sz[1] 0, BS
[ 1958.601044] check_codec_id ipi id 13 svp 0 is correct
[ 1958.607098] [MTK_V4L2] level=0 vb2ops_vdec_buf_queue(),3976: [169] Init Vdec OK bs AV10 fm M21S, wxh=1280x736 pic wxh=1280x720 bitdepth:8 lo:0 sz[0]=0x159000 sz[1]=0x0 num_planes 1, fb_sz[0] 1413120, fb_sz[1] 0, BS
[ 1960.289641] check_codec_id ipi id 13 svp 0 is correct
[ 1960.301412] [MTK_V4L2] level=0 vb2ops_vdec_buf_queue(),3976: [173] Init Vdec OK bs AV10 fm M2CS, wxh=1920x1088 pic wxh=1920x1080 bitdepth:8 lo:1 sz[0]=0x300140 sz[1]=0x0 num_planes 1, fb_sz[0] 3146048, fb_sz[1] 0, BS
```

### 5.2 DPE `v4l2_fh` — fixed di isp_70

**Status:** **Terverifikasi PASS di `6.18.65`** (`0` `v4l2_open` WARN).

**Gejala:**

```text
WARNING: CPU: ... at drivers/media/v4l2-core/v4l2-dev.c:438 v4l2_open+...
```

**Akar masalah:** `v4l2_open()` di 6.18 mewajibkan driver memakai
`v4l2_fh` (`V4L2_FL_USES_V4L2_FH`). Kalau flag tidak ada, core mencetak
WARN, memanggil `release`, dan mengembalikan `-ENODEV`. `camera_dpe.c`
mendaftarkan video node `dpe-vid`, tetapi `dpe_fop_open()` hanya
memanggil `DPE_open()` lalu `return 0`; tidak ada `v4l2_fh_init()`.

**Kenapa fix sebelumnya tidak jalan:** commit `3cb567a` hanya mengubah
`mtkcam/mtk-dpe/isp_7sp/camera_dpe.c`. Build X6871 memakai
`camera_dpe_isp70` dari `isp_70/camera_dpe.c`, jadi warning tetap muncul.

**Fix:** commit `b83dca0` menerapkan pola yang sama ke `isp_70`:
`struct v4l2_fh` menjadi anggota pertama `DPE_USER_INFO_STRUCT`,
di-init/di-add di `dpe_fop_open()`, dan di-del/exit di
`dpe_fop_release()`. Karena `fh` adalah anggota pertama,
`file->private_data` tetap menunjuk ke `DPE_USER_INFO_STRUCT` yang
dipakai ioctl/poll.

**Siapa yang membuka node:** di semua dmesg, satu-satunya opener adalah
`VcodecProcess` (C2 codec service, pid 1506) saat enumerasi `/dev/video*`
di boot, 2x. Kamera tidak pernah membuka node V4L2; jalur kamera memakai
char device `/dev/DPE`.

**Verifikasi build:** `camera_dpe_isp70.ko` sekarang mengimpor
`v4l2_fh_init`, `v4l2_fh_add`, `v4l2_fh_del`, `v4l2_fh_exit`.
`vendor_dlkm.img` baru md5 `86fd65af151a1e813d132c5915686285` sudah
memuat module ini.

**Hasil verifikasi live (`6.18.65-android17-6-g39d19ad1a460-rama982-4k`):**
**PASS** — `0` kemunculan `v4l2_open` WARN di `dmesg`. Kamera (`mtk-cam` +
`s5khm6sx_mipi_raw`), flashlight (`ocp81375_v4l2`:
`[ocp81375_get_hw_fault] flag1_0x0A=0 flag2_0x0B =0 enableregval=0`), DPE,
dan playback/rekam codec berjalan normal:

```text
[DPE]DPE open g_u4EnableClockCount: 1
[DPE]- X. Ret: 0. UserCount: 1.
[DPE]DPE release g_u4EnableClockCount: 0
S5KHM6SX[s5khm6sx_feedback_awbgain] set_awbgain: r_gain = 0x6fa b_gain = 0x5f2 sensor mode = 5
```

### 5.3 CMDQ/GCE dan MML — `vote mminfra` fixed; sisanya historis

**Status:** **Terverifikasi PASS di `6.18.65`** (`0` `vote mminfra on err`).

**Gejala CMDQ:**

```text
[cmdq][err] no gce-event-names property or no such event:disp_ovlsys_wdma0_eof0
[cmdq][err] no gce-event-names property or no such event:disp_mdp_rdma0_eof0
[cmdq][err] channel request fail:-2 idx:1 @cmdq_mbox_create,511
[cmdq][err] vote mminfra on err:1 @cmdq_mbox_enable,3953
```

**Temuan:** badai sekitar 100 baris (event names + channel index 1)
hanya muncul pada log boot awal. Pada log boot yang lebih baru tinggal 2x
`vote mminfra on err:1`. Event display yang diminta driver tidak ada di
`gce-event-names` stock; jangan menambah event/channel ke DT. Karena
tidak muncul lagi di log terbaru, tidak ada perubahan driver untuk
bagian itu.

**`vote mminfra on err:1`:** `pm_runtime_get_sync()` mengembalikan 1
kalau device sudah aktif. Tiga lokasi memeriksa `ret != 0` dan
menganggap 1 sebagai error. Commit `a71cfd2` (`d336937` di `6.12`)
mengubahnya menjadi `ret < 0` di `cmdq-sec-mailbox.c` dan
`mtk-cmdq-mailbox-ext.c`, konsisten dengan jalur `fast_mtcmos` yang sudah
memakai `ret < 0`.

**Gejala MML:**

```text
mediatek-mml 1f800000.mmlsys-config: error -EBUSY: can't request region for resource
```

**Temuan:** gejala ini tidak muncul pada log boot terbaru. Error `mml-aal` IRQ dan
`read event frame_done fail` hanya muncul pada log boot awal; di log terbaru
MML probe dan service `vendor.mmlpq-default` berjalan. Tidak ada
perubahan driver; jangan hapus node stock.

**Verifikasi build:** `mtk-cmdq-drv-ext.ko` dan `cmdq-sec-drv.ko`
mengandung pemeriksaan sign bit (`ret < 0`). `vendor_boot.img` baru
md5 `bcf3801494067a5d1cca578cdf3174c5` dan `vendor_dlkm.img` md5
`86fd65af151a1e813d132c5915686285` sudah memuatnya.

**Hasil verifikasi live (`6.18.65-android17-6-g39d19ad1a460-rama982-4k`):**
**PASS** — `0` kemunculan `vote mminfra on err` di `dmesg`; display, kamera,
codec, dan MML berjalan normal.

**Artefak intermediate (sebelum build final `6.18.65` di `STATUS.md`):**

| Image | Ukuran | MD5 |
|---|---:|---|
| `vendor_boot.img` | 67.108.864 B | `bcf3801494067a5d1cca578cdf3174c5` |
| `vendor_dlkm.img` | 24.551.424 B | `86fd65af151a1e813d132c5915686285` |
| `odm_dlkm.img` | 4.206.592 B | `da2c64a1572ff27382128beb4bbcba8b` (tidak berubah) |

(Image uji disimpan lokal, tidak disertakan di repo.)

`vendor_dlkm` ini juga memuat fix thermal LVTS `cbabf0ea8c34`, jadi bisa
dipakai untuk verifikasi thermal sekaligus.

### 5.4 Thermal LVTS — semua zone hilang karena tabel sensor beda dari stock

**Status:** **Terverifikasi PASS di `6.18.65`** (`40` thermal zone aktif, `0` `Failed to register lvts tz`).

**Gejala:**

```text
mtk-soc-temp-lvts 10315000.lvts: Error: Failed to register lvts tz 26, ret = -19
Failed to get thermal zone for soc_max
Failed to get thermal zone for Vtskin-max
kernel_thermal_hint: get soc-bot0 thermal zone error   (33x)
kernel_thermal_hint: get soc-smap0 thermal zone error  (33x)
kernel_thermal_hint: get soc-smap1 thermal zone error  (33x)
```

**Hitungan zone stock X6871:**

- DTB `vendor_boot` stock: **38 zone** — 26 zone LVTS (`soc_max` id 0,
  sisanya id 1..25), 3 NTC (`ap_ntc`, `ltepa_ntc`, `nrpa_ntc`), 8 PMIC,
  dan `consys`.
- DTBO stock: menambah `camera0`, `camera1`, `camera2`, `camera4` sehingga
  total runtime stock **42 zone**.
- `soc_max` adalah zone LVTS id 0, bukan zone tambahan.

**Akar masalah:** module stock `soc_temp_lvts.ko` dari `vendor_dlkm` stock
X6871 `16.3.0.155SP20` memakai **25 sensor** LVTS:

| Controller | num_sensor | sensor_map |
|---|---|---|
| MCU CTRL0 | 4 | 0,1,2,3 |
| MCU CTRL1 | 4 | 4,5,6,7 |
| MCU CTRL2 | 4 | 8,9,10,11 |
| AP CTRL0 | 2 | 12,13 |
| AP CTRL1 | 2 | 14,15 |
| AP CTRL2 | 3 | 16,17,18 |
| AP CTRL3 | 3 | 19,20,21 |
| AP CTRL4 | 3 | 22,23,24 |

Module 6.18 hasil port memakai **26 sensor**. Di AP CTRL1 ada placeholder
`MT6895_TS6_1` di antara `TS6_0` dan `TS6_2`:

```text
AP CTRL1: num_sensor=3  sensor_map={14,15,16}  on_off={ON,OFF,ON}
AP CTRL2: num_sensor=3  sensor_map={17,18,19}
AP CTRL3: num_sensor=3  sensor_map={20,21,22}
AP CTRL4: num_sensor=3  sensor_map={23,24,25}
```

Akibatnya semua id setelah 15 bergeser +1, id 16 tidak pernah didaftarkan,
dan driver mencoba id 26. Stock DTB hanya punya zone LVTS id 0..25, jadi
`devm_thermal_of_zone_register()` untuk id 26 mengembalikan `-ENODEV` (-19).
`lvts_probe()` meneruskan error itu, lalu devres melepas zone 0..25 yang
sudah didaftarkan. Semua zone LVTS hilang; device hanya menyisakan zone
non-LVTS, sehingga jumlahnya jauh lebih sedikit dari stock.

Tabel 26 sensor yang sama juga ada di module 6.12 hasil port. Fix
lintas-branch sudah di-commit ke `x6871-android16-6.12` (`64bf7a2`; belum
dibuild `6.12` sesuai aturan). Sumber donor MT6896 memakai tabel yang sama,
jadi donor source bukan acuan untuk perilaku stock X6871. Acuannya adalah
`soc_temp_lvts.ko` stock.

**Rencana fix:**

1. Di `drivers/thermal/mediatek/soc_temp_lvts.c`, hapus `MT6895_TS6_1`
   dari enum supaya `TS7_0` kembali ke id 16, `TS8_0` ke 19, `TS9_0` ke 22,
   dan `MT6895_NUM_TS` menjadi 25.
2. Ubah AP CTRL1 menjadi `num_sensor=2`,
   `sensor_map={MT6895_TS6_0, MT6895_TS6_2}`,
   `sensor_on_off={SEN_ON, SEN_ON}`. Kalibrasi sudah cocok: `TS6_0` dari
   efuse block 10 dan `TS6_2` dari block 11; tidak ada kalibrasi `TS6_1`.
3. Tambahkan pengaman di `lvts_register_thermal_zones()`: kalau
   `devm_thermal_of_zone_register()` mengembalikan `-ENODEV` karena DT tidak
   punya zone untuk sensor itu, lewati sensor tersebut dan jangan gagalkan
   seluruh probe.
4. Jangan menambah zone thermal ke DT. Image memakai DTB/DTBO stock.

**Catatan zone opsional:** `Vtskin-max`, `mtk-master-charger`, `soc-bot0`,
`soc-smap0`, dan `soc-smap1` tidak ada di DTB/DTBO stock X6871, tetapi tetap
dicari oleh `thermal_interface` yang dipakai bersama. Log gagal untuk nama
tersebut wajar. Donor MT6897 punya 49 zone termasuk `vtskin*` dan
`soc-bot1..4`; donor MT6896 hanya 35 zone. Jangan menyalin zone donor ke
X6871.

`camera0` berbeda: zone ini memang ditambahkan DTBO stock dan bergantung
pada registrasi thermal dari driver `imgsensor`. Kalau setelah fix LVTS
`camera0` masih hilang, periksa probe/registrasi thermal `imgsensor`, bukan
DTBO.

**Verifikasi:** `/sys/class/thermal` menampilkan 38 zone base + 4 camera;
`soc_max` ada; tidak ada `Failed to register lvts tz 26`; suhu CPU/GPU/APU
valid dan berubah saat beban naik; tidak ada error `soc_max` berulang dari
`thermal_interface`.

**Hasil verifikasi live (`6.18.65-android17-6-g39d19ad1a460-rama982-4k`):**
**PASS** — `cbabf0ea8c34` (`thermal: mediatek: Align MT6895 LVTS sensor map
with stock DTB`) terkonfirmasi aktif di perangkat (`vendor_dlkm.img` md5
`c7aa223e09de1b1b50545edcb1fc0a08`):

- `Failed to register lvts tz`: **0** kemunculan di `dmesg`.
- **40 thermal zone** aktif di `/sys/class/thermal/` (seluruh 38 zone base
  stock termasuk `soc_max`, `cpu_little1..4`, `cpu_big1..6`, `cpu_bigbig1..2`,
  `gpu1..2`, `apu1..2`, `dram_ch0..3`, `soc_top`, `soc_mm`, `md1..3`, 8 PMIC,
  3 NTC, `consys`, ditambah `mt6375-gauge` dan `battery`).
- `soc_max` merespons beban kamera/rekam video secara dinamis: naik dari
  `59523` (`59.5°C`) menjadi `72562` (`72.6°C`).
- **Catatan perilaku runtime:** `apu2` mengembalikan `No data available` saat
  APU idle, dan 4 zone DTBO `camera0..2`, `camera4` tidak didaftarkan oleh
  `imgsensor` (total zone teramati tetap `40`), sementara kamera tetap
  berfungsi normal.

### 5.5 `tranhalconfig` — userspace/sepolicy

**Status temuan (boot `6.18.65`):** **Terbuka (userspace/SELinux)** (`222` AVC dan `audit_lost: 21`; status terkini dicatat di [`STATUS.md`](STATUS.md)).

**Gejala:**

```text
SELinux: avc: denied { find } for ... tranhalconfig.ITranHalConfigService/default  (567x)
SELinux: avc: denied { find } for ... tranhalconfig.ITranHalNodeService/default    (567x)
TranFwkHalClient: Failed to connect to ITranHalConfigService get No Binder
audit: audit_lost=437
```

**Temuan:** service Transsion tidak ditemukan dan SELinux memblokir `find`
dengan target `default_android_service`. Efeknya retry terus-menerus,
`service_manager_slow`, dan audit log kehilangan event. Ini vendor
service/sepolicy, bukan kernel.

**Rencana fix:**

- Pastikan service `vendor.transsion.hardware.tranhalconfig` ada dan
  di-start.
- Beri label sepolicy yang benar dan izinkan `system_server` melakukan
  `find`.
- Kalau fitur tidak dipakai, nonaktifkan client Transsion agar tidak retry.

**Verifikasi:** lookup service berhasil, `TranFwkHalClient` tidak
`No Binder`, dan `audit_lost` tidak muncul.

**Status di boot `6.18.65`:** **masih terbuka (userspace/SELinux)** — `dmesg`
masih mencatat `222` AVC `tranhalconfig` dan `audit_lost: 21`.

### 5.6 `fpsgo`/`trans_sched`/`msync2` — module stock yang belum ada di 6.18

**Status:** **Known limitation / skip di 6.18** (core `mtk_fpsgo_v8.ko` aktif; tanpa stub palsu).

**Gejala:**

```text
init: Command 'insmod /vendor/lib/modules/fpsgo.ko' ... failed: No such file or directory
init: Command 'insmod /vendor/lib/modules/msync2_dms.ko' ... failed ...
init: Command 'insmod /vendor/lib/modules/msync2_frd.ko' ... failed ...
uas-service: trans sched init falied!   (50x)
uas-service: trans sched don't support!
SystemBinderSchedUxFeature: setTranSchedUxTags fail
```

**Inventaris stock vs build 6.18:**

| Module | Stock | Build 6.18 | Sumber |
|---|---|---|---|
| `mtk_fpsgo_v8.ko` | vendor_dlkm | ada, terpasang | source fpsgo_v8 |
| `fpsgo.ko` | vendor_dlkm | tidak ada | tidak ada |
| `trans_sched.ko` | odm_dlkm | tidak ada | tidak ada |
| `msync2_dms.ko` | tidak ada | tidak ada | tidak ada |
| `msync2_frd.ko` | tidak ada | tidak ada | tidak ada |

**Temuan:**

- `mtk_fpsgo_v8.ko` adalah core FPSGO dan sudah dibangun/dipasang di
  `vendor_dlkm`.
- `fpsgo.ko` stock adalah wrapper kecil (70 KB) yang bergantung pada
  `mtk_fpsgo_v8`; ia mengekspor helper touch latency/legacy FPSGO.
  Source-nya tidak ada di tree port, donor MT6896, maupun tarball MT6897.
- `trans_sched.ko` stock (518 KB) adalah fork scheduler Transsion. Modul ini
  mengisi `g_trans_sched_interface` dan membuat `/dev/trans_sched`.
  Source-nya tidak ada.
- HAL `vendor.transsion.performance.sched.ITransSched/default` membuka
  `/dev/trans_sched`. Karena module tidak ada, HAL gagal dan
  `uas-service` melaporkan `trans sched don't support!`.
- `msync2_dms.ko` dan `msync2_frd.ko` **tidak ada di firmware stock X6871**
  (`all_files` stock tidak memuatnya), walaupun init stock tetap mencoba
  `insmod`. Jadi error kedua module itu bukan regresi 6.18; jangan dikejar
  dengan menambah module palsu.

**Kenapa tidak bisa pakai stock `.ko`:** module stock dibangun untuk 6.12
(vermagic dan modversions 6.12). Tidak bisa dimuat di 6.18. Source 6.12 di
tree juga hasil port, bukan source stock.

**Keputusan pragmatis: skip di 6.18.**

- Stub hanya membuat HAL melihat `/dev/trans_sched` dan mengembalikan
  sukses. Ia tidak menjalankan scheduler Transsion. Itu bisa menipu HAL
  seolah ux tag diterapkan padahal tidak, dan tetap tidak memberi performa.
- `trans_sched` penuh membutuhkan RE fork scheduler 518 KB. Tidak sepadan
  untuk pratinjau.
- `fpsgo.ko` wrapper hanya helper touch latency/legacy. Core
  `mtk_fpsgo_v8.ko` sudah jalan; wrapper dilewati.
- `msync2_dms.ko`/`msync2_frd.ko` tidak ada di stock; dilewati.
- Log `trans sched don't support!` dan `insmod ... No such file` tidak
  menyebabkan crash. Kalau log harus bersih, matikan service/insmod di sisi
  userspace/vendor (HAL `vendor.transsion.performance.sched` dan baris init),
  bukan menambah module palsu di kernel.
- Buka lagi hanya kalau ada source resmi atau regresi performa terukur yang
  bisa dibuktikan.

**Verifikasi:** tidak ada crash dari `trans_sched`/`fpsgo`; core FPSGO
(`mtk_fpsgo_v8.ko`) tetap terpasang; log `don't support` diterima sebagai
known limitation 6.18.

### 5.7 TEE/Widevine — known limitation, sama dengan 6.12 port

**Status:** **Skip / known limitation** (isu provisioning/TA vendor, bukan regresi 6.18).

**Gejala:**

```text
Trustonic TEE: GF_ERROR_OPEN_SECURE_OBJECT_FAILED  (59x)
Trustonic TEE: WARNING: insecure default Trustonic key detected for TA signature.
device_authen_ta: gp_read_raw g_device_key err=-65528
tdrv_drmhdcpcommon drDcihInit(): drApiStartThread failed: 0x6f03
tdrv_widevine      drDcihInit(): drApiStartThread failed: 0x6f03
```

**Status stack TEE di 6.18:**

- `mcDrvModule`, `teeperf`, `trusted_mem`, `gz_*`, `widevine_driver`,
  `sec`, `iommu_secure`, dan `cmdq_sec_drv` termuat.
- `TAFileServer Kinibi-MediaTek-Android-700a-V010` berjalan. Gatekeeper,
  KeyMint, dan TA fingerprint bisa membuka session.
- `TEESimulator` mencatat KeyMint `from=real-hal rc=0`; jalur TEE KeyMint
  nyata berfungsi.
- HAL `vendor.drm-widevine-hal` tetap hidup; `liboemcrypto` memuat dan
  mencetak BRM commit ID. Tidak ada service death atau crash.
- Logcat memuat module `teesim`/`playintegrityfix`; perangkat berjalan di
  lingkungan root. Play Integrity/attestation tidak bisa dijadikan acuan
  paritas stock selama kondisi ini.

**Arti error:**

| Log | Arti |
|---|---|
| `mcp_cmd ... res 33` | `MC_MCP_RET_ERR_SYSTEM_NOT_READY`; TEE OS belum siap saat service awal, berhenti setelah boot |
| `mcp_cmd ... res 8` | `MC_MCP_RET_ERR_INVALID_PARAM`; satu open session ditolak, bukan kegagalan driver |
| `GF_ERROR_OPEN_SECURE_OBJECT_FAILED` (59x) | TA fingerprint mencari `finger_*.so` yang belum ada; wajar sebelum enrollment |
| `insecure default Trustonic key` | TA ditandatangani/diverifikasi dengan default key; kondisi provisioning TEE/device |
| `gp_read_raw g_device_key err=-65528` | `0xFFFF0008` = `TEE_ERROR_ITEM_NOT_FOUND`; device key belum diprovision |
| `drApiStartThread failed: 0x6f03` | Thread DCIH di TA DRM stock gagal dibuat; terjadi di TA, bukan di `widevine_driver` kernel |

**Perbandingan 6.12 ke 6.18:** dmesg 6.12 port (`6.12.117...Rama982`,
log boot 2026-11-21) memuat pola yang sama: `res 33` berulang, satu
`res 8`, dua `drDcihInit ... 0x6f03`, `gp_read_raw ... -65528`, dan
`insecure default`. Jadi pola ini bukan regresi 6.18. Log runtime stock
X6871 tidak tersedia, jadi paritas dengan stock belum bisa dibuktikan
dari log; yang bisa dipastikan adalah 6.12 port berperilaku sama.

**Perbedaan driver:** stock X6871 6.12 memakai `mcDrvModule`
`Kinibi-FFA-A-700a-V010`, build kita `V008`; stock X6867 6.18 memakai
`V013`. Tetapi 6.12 port juga memakai `V008` dengan log identik, dan source
`V010`/`V013` tidak tersedia. `widevine_driver.ko` build kita byte-identik
dengan stock X6867 6.18. Jadi tidak ada perubahan kernel yang bisa
dibenarkan hanya dari log ini. Buka lagi opsi update GUD hanya kalau ada
regresi L1 terukur dan source `V010`/`V013` tersedia.

**Keputusan pragmatis: skip perubahan kernel; catat known limitation.**

- `device_authen`/Play Integrity dan Widevine L1 bergantung pada
  provisioning pabrik (device key, keybox Widevine, status bootloader),
  bukan DT atau driver kernel.
- `drDcihInit` gagal di TA stock; tidak ada source TA/kernel yang bisa
  diperbaiki di tree ini.
- Jangan menambah stub TA/module atau memalsukan device key.
- Kalau L1 wajib, perlu provisioning vendor (SP Meta/DRM key install)
  dan bootloader terkunci; itu di luar scope kernel 6.18.

**Kriteria verifikasi rujukan (bila dibuka kembali):** `DRM Info`
menunjukkan level Widevine dan playback DRM berjalan sesuai level yang
tersedia; `gp_read_raw`, `insecure default`, dan `drDcihInit` tetap
diterima sebagai known limitation selama tidak ada crash.

**Status di boot `6.18.65`:** **Skip** (known limitation non-kernel /
provisioning TEE; cek `DRM Info` dan playback DRM dilewati).

### 5.8 Touch (`gt9916_common` + `adaptive-ts`) — dynamic report rate, `tppolldrv`, dan charger anti-noise

**Status verifikasi awal (`6.18.65`):** **PASS** (`~352–354 Hz` & charger anti-noise aktif; status pengukuran `report_rate_switch=1` dicatat di [`STATUS.md`](STATUS.md)).

**Gejala:** pergerakan sentuh di port terasa kurang mulus dibandingkan stock
pada panel 120/144 Hz meskipun kecepatan SPI (`8 MHz`), resolusi 16x, dan
firmware/config Goodix sudah sama.

**Akar masalah (audit biner stock X6871 `16.3.0.155SP20`):**

- DTBO stock mengaktifkan `touchscreen,dynamic-report-rate-support`,
  `touchscreen,pocket-mode-amt-support`, dan
  `touchscreen,fingerprint-support`.
- HAL userspace stock `vendor.hardware.trantp-service` (`ITrantp`) berinteraksi
  dengan `/proc/report_rate_switch`, `/proc/tp_report_rate_switch`,
  `/proc/border_suppression`, dan char device `/dev/tppolldrv` (`_IOR`/`_IOW`
  magic `'t'`, struct 260 B).
- Port sebelumnya tidak memiliki endpoint kontrol tersebut di `adaptive-ts.ko`,
  belum mengimplementasikan `set_ts_mode()` dan command report rate
  240/360 Hz (`0x9d`/`0xc0`/`0x27`/`0x17`) di `gt9916_common.ko`, belum
  memulihkan state pasca-resume, dan membiarkan `charger_work` tidak terpasang ke
  `power_supply_reg_notifier()`.

**Fix:**

1. `004169f83006` (`adaptive-ts`): parsing properti DT stock, tambah
   `set_ts_mode()` ke `struct tran_controller_ops`, ekspos
   `/proc/tp_report_rate_switch`, `/proc/border_suppression` (serta node DT-gated
   esports/edge-level), daftarkan `/dev/tppolldrv` ioctl, dan jalankan
   `tp_state_recovery()` saat resume display.
2. `92c5a6f9d3f3` (`gt9916_common`): implementasi switch 240/360 Hz (`0x9d`/
   `0xc0`), `goodix_report_rate_switch` (`0x27`), edge restrain (`0x17`), game
   state/lock point (`0x33`), super-idle sampling (`0xc2`), edge level (`0x36`),
   `/proc/report_rate_switch` (0666), serta restore mode 360 Hz di
   `goodix_ts_resume()`.
3. `80f4abf529e2` (`gt9916_common`): pasang `power_supply_reg_notifier()` pada
   supply `"battery"` untuk mengirim command anti-noise charger (`0xaf`) dan
   memulihkannya saat resume ketika terpasang charger.

*(Catatan: fix lintas-branch `adaptive-ts` + `gt9916_common` sudah di-commit
ke `x6871-android16-6.12` pada `2418d20`, `131958d`, dan `0840327`; belum
dibuild `6.12`. `fpsgo.ko` dan `trans_sched.ko` tetap menjadi known limitation
terpisah di 6.18 pada §5.6.)*

**Artefak teruji (`6.18.65-android17-6-g39d19ad1a460-rama982-4k`):**
lihat MD5 set 5 image pada §5.1 (lulus 8/8 `verify-kmi-abi.py`, 487 modul
runtime, `9.843` simbol ABI).

**Hasil verifikasi live (`6.18.65`) — PASS:**

- Seluruh node kontrol aktif dan service `vendor.hardware.trantp-service`
  berjalan: `/dev/tppolldrv`, `/proc/report_rate_switch`,
  `/proc/tp_report_rate_switch`, `/proc/border_suppression`.
- Charger anti-noise + restore pasca-resume **PASS** dengan `0`
  `failed send charger_cmd` maupun `GTP-ERR`:

```text
[  491.662382] [GTP-INF][goodix_ts_resume:2067] resume restore charger mode
[  531.538445] [GTP-INF][mtk_power_misc_psy_event:99] charger mode out
[  535.334302] [GTP-INF][mtk_power_misc_psy_event:93] charger mode in
```

- Pengukuran `getevent -lt` pada `mtk-tpd` (`/dev/input/event5`, resolusi 16x
  `0..17279`):
  - Baseline awal (`0`): `234` `SYN_REPORT` / `225` interval valid,
    `median_dt=2.846ms` (`351.4 Hz`), `mean_dt=3.521ms` (`284.0 Hz`)
  - Setelah `echo 0 > /proc/report_rate_switch`: `223` / `215`,
    `median_dt=2.839ms` (`352.2 Hz`), `mean_dt=3.264ms` (`306.4 Hz`)
  - Setelah `echo 1 > /proc/report_rate_switch`: `215` / `207`,
    `median_dt=2.826ms` (`353.9 Hz`), `mean_dt=3.255ms` (`307.2 Hz`)
  - `0` error perintah Goodix (`failed send 240hz` / `failed send 360hz` /
    `GTP-ERR`: `0`); log resume mencatat
    `[GTP-INF][goodix_report_rate_switch:191] Enter 0 game report rate successful!`.
  - Nilai `/proc/report_rate_switch` dikembalikan ke `0`.
- **Skenario lanjutan (status dicatat di [`STATUS.md`](STATUS.md)):** pengukuran ulang recovery report rate sesudah sleep/wake khususnya pada kondisi `report_rate_switch=1`.
- **Periferal lain terkonfirmasi aktif pada sesi yang sama:** `aw22xxx_led`
  (`3-006a`), `fs15xx` (`6-0034`/`6-0035`), `hl7139a` (`1-0055`/`7-0055`),
  `fuelgauged` (`charge_full=5000000`, `Charging`), `/dev/goodix_fp`,
  `/dev/aw8697_haptic`, dan `/dev/pn553`.

### 5.9 Display C3D dual-pipe (layar setengah hijau/biru intermiten)

**Status verifikasi awal:** Fix C3D (`ac19f94d5e3e`) boot PASS di `6.18.65` dan fix panel (`175efc9f11d7`) lolos build `6.18` serta `8/8` KMI/ABI; status uji terkini ada di [`STATUS.md`](STATUS.md).

Gejala di perangkat: separuh kanan layar dual-pipe (`1080x2436`) sesekali
berwarna hijau/biru, lalu normal kembali setelah layar dimatikan dan
dinyalakan lewat tombol power.

**Akar masalah (`drivers/gpu/drm/mediatek/mediatek_v2/v1/mtk_disp_c3d.c`):**

1. `disp_c3d_check_sram()` hanya mengembalikan `false` saat `sram_int !=
   c3d_force_sram_apb` pada pipe kiri (`!is_right_pipe`) dan memutasi
   `C3D_SRAM_CFG` sebelum validasi selesai, sehingga pipe kanan bisa
   mengisi bank SRAM yang berlawanan sebelum flip bersamaan.
2. `disp_c3d_config()` hanya memegang `data_lock` sementara
   `disp_c3d_set_3dlut()` memegang `clk_lock` saat check/flush/flip, menyisakan
   jendela balapan antara konfigurasi pipe kiri dan pipe kanan saat resume.
3. `disp_c3d_set_3dlut()` mengembalikan `0` ketika CRTC tidak aktif dan
   mengabaikan status gagal `disp_c3d_flush_3dlut_sram()`, sehingga
   `disp_c3d_cfg_set_lut()` menganggap `ret == 0` sebagai sukses dan terlalu
   dini menonaktifkan bypass C3D serta menandai `c3d_sram_hw_init = 1`.

**Commit fix:**

- `ac19f94d5e3e` (`x6871-android17-6.18`): validasi kedua pipe (`disp_c3d_check_sram_all()`)
  serta kecocokan `c3d_force_sram_apb` sebelum mengubah mode ping-pong,
  serialisasi config vs LUT userspace di bawah `clk_lock -> data_lock` dengan
  guard `sram_need_restore` lintas resume dual-pipe, cek status `cmdq_pkt_flush()`
  sebelum flip, serta kembalikan `1` hanya setelah flush + flip nyata berhasil.
- `b0786849b492` (`x6871-android16-6.12`): commit identik diterapkan langsung
  ke branch 6.12 (belum dibuild sesuai scope rilis).

**Artefak & hasil verifikasi (`6.18.65-android17-6-g39d19ad1a460-rama982-4k`):**

- `vendor_boot.img` MD5 `d66511af5d0b1df39a3f670fd5d7f938` (`221` modul, `dtb`
  identik stock `ead6a965b0aaacc2a9c520721693f342`, `8/8` `verify-kmi-abi.py`
  PASS; terverifikasi cocok di partisi aktif `vendor_boot_a`).
- Uji boot & status PQ di perangkat nyata **PASS** (`495` modul termuat,
  `vendor.mediatek.hardware.pq_aidl-service` aktif, layar `1080 x 2436` normal):

```text
[    6.266330] init: SysPropSet: persist.vendor.sys.pq.disp.c3d.bypass to 0
[   11.608995] init: ReapLogP Persist PropSet [persist.vendor.sys.pq.disp.c3d.bypass] = [0] at 11601, Done
[   11.796239] [DISP]CRTC0 hold wakelock mtk_drm_crtc_atomic_resume 15481 cnt(1)
Internal error: 0 / WARNING: CPU: 0 / Oops: 0 / rcu_preempt detected stalls: 0 / blocked for more than: 0
EMIMPU: 0 / MIUMPU: 0 / skip flip: 0 / SRAM config: 0 / force_sram_apb mismatch: 0 / flush failed: 0
```

- **Pemantauan / diagnosa:** pantau pemakaian harian untuk memastikan gejala intermiten setengah hijau/biru tidak berulang (status uji terkini dicatat di [`STATUS.md`](STATUS.md)).

#### Kasus lanjutan: setengah layar langsung saat boot animation pasca reboot dari TWRP

Gejala kembali teramati secara intermiten **langsung saat boot animation**
(hanya sesudah reboot dari TWRP, tidak pernah saat screen off/on normal, dan
kembali normal setelah sekali screen off/on). Pada titik boot animation,
`vendor.mediatek.hardware.pq_aidl-service` belum berjalan (`t≈11.3s`) sehingga
seluruh blok PQ (`C3D0/1`, `GAMMA0/1`, `CCORR`, `COLOR`, `TDSHP`, `AAL`)
masih berstatus bypass/relay; pemeriksaan register & `mtkfb diagnose` pada
kondisi normal di `6.18.65-android17-6-gc985884f48da-rama982-4k` mengonfirmasi
seluruh pipe CRTC0 simetris (`0` warning).

Perbandingan biner `rm69220_fhdp_dsi_vdo_dsc_csot_csot_144hz_x6871.ko` stock
menunjukkan 4 selisih non-stock pada `panel-rm69220-vdo-x6871.c` di jalur
TWRP reboot -> LK -> boot animation (TWRP melakukan reboot saat layar masih
aktif `ctx->prepared == true` sehingga `device_shutdown()` memanggil
`lcm_shutdown()` sebelum `mtk_drm_shutdown()`):

1. `lcm_shutdown()` menarik `reset_gpio = 0` sementara video DSI dan rail
   `VCI`/`DVDD` masih aktif sebelum `mtk_drm_shutdown()` memanggil
   `lcm_unprepare()`; biner stock hanya mengirim `{0x53, 0x20}` -> `17 ms` ->
   `{0x51, 0x00, 0x00}` lalu `lcm_disable()`.
2. `panel_ext_reset()` dan `panel_ext_lcm_power_set(0)` meminta `reset_gpio`
   dengan `GPIOD_OUT_HIGH` sebelum menariknya LOW, menimbulkan glitch HIGH
   sesaat menjelang power-off.
3. `lcm_unprepare()` mengirim perintah donor `0xFE 0x9a`/`0xFE 0x9b` dan jeda
   Sleep-In `msleep(20)` terlalu pendek (stock: `0x28` + `10 ms`, `0x10` +
   `100 ms`).
4. `lcm_probe()` menunda inisialisasi regulator `dvdd` lewat workqueue 3 detik
   (aktif di tengah boot animation) dan tidak menyetel tegangan `vci`; stock
   menginisialisasi dan mengaktifkan `dvdd` (`1254000 uV`) serta `vci`
   (`3000000 uV`) secara sinkron di `lcm_probe()`.

**Commit fix & artefak:**

- `175efc9f11d7` (`x6871-android17-6.18`) / `175263d9b928` (`x6871-android16-6.12`):
  menyamakan `lcm_shutdown()`, `lcm_unprepare()`, reset GPIO level, dan
  inisialisasi sinkron regulator `dvdd`/`vci` di `lcm_probe()` dengan stock
  (`6.12` belum dibuild sesuai scope rilis).
- `vendor_boot.img` (`6.18.65-android17-6-gc985884f48da-rama982-4k`, MD5
  `56f9d11ba8a44c348d96de2b8cabdc43`, `221` modul, `dtb` identik stock
  `ead6a965b0aaacc2a9c520721693f342`): lolos **8/8** `verify-kmi-abi.py`
  (`9.877` simbol ABI, `487` modul) dan `check-private-structs.py` PASS.
- **Tindak lanjut & diagnosa:** reboot TWRP sudah diuji ulang; hasil dan
  status terkini dicatat di [`STATUS.md`](STATUS.md). Pada 6 Desember 2026,
  *half tint* kembali teramati sekali di **sisi kiri** layar langsung saat
  *boot animation* pasca reboot dari TWRP (kembali normal setelah 1× screen
  off/on; `dmesg` boot awal sudah tergeser oleh log `lcm_setbacklight_cmdq`).
  Audit lanjutan terhadap DTBO stock (`fragment@19` & `fragment@45`) dan
  biner stock `mediatek_drm_v1.ko` + `rm69220*.ko` mengungkap bahwa chip
  fisik **Pixelworks Iris5 (`0x6935`)** aktif pada X6871 (`pxlw-iris-enable
  = <1>`, 4 GPIO Iris, I2C `@22`/`@26`), tetapi seluruh hook-nya di
  `mediatek_drm_v1.ko` (`15` titik) dan `panel-rm69220-vdo-x6871.c` (`9` API
  `iris_*`) belum pernah disambungkan (`CONFIG_PXLW_IRIS=y` masih kode mati).
  Hasil RE lengkap dan rencana penerapan bertahap dicatat di
  [`IRIS-RE.md`](IRIS-RE.md). **Tahap 1 (ABYP-only)** telah di-commit sebagai
  3 commit terpisah: `afc58bba` (`6.12` `bbe36b4b`, port hook lifecycle
  `iris_init`/`iris_deinit`/`iris_parse_param`/`iris_prepare` dari donor
  OnePlus MT6895), `0e998e1d` (`6.12` `00cb5779`, adaptasi RE stock X6871:
  gate `pxlw-iris-enable`, GPIO `irisreset`/`irisvdd`/`irisabyp`/`irisready`,
  path `/vendor/firmware/iris5*.fw`, parser FDT `pxlw-<panel>.fw` lazy di
  `iris_prepare()`, dan fix mutex/dev `iris_lut.c`), serta `f17506b9` (`6.12`
  `d5ca2e4b`, memindahkan inisialisasi Iris5 ke sebelum `component_add()` di
  `mtk_dsi_probe()` agar `mtk_drm_bind()` menjalankan `iris_parse_param()`).
  **Tahap 2 (runtime DRM v1 + VDO transport + ioctl + panel RM69220)** telah
  di-commit sebagai 2 commit terpisah: `e64168c3` (`6.12` `b64ff024`, port
  hook runtime OnePlus MT6895: `DISP_SLOT_IRIS_*` bebas kolisi,
  `iris_prepare_for_kickoff`/`iris_kickoff`, `mtk_drm_ioctl_iris_operate_conf`,
  CSC `hdrYUV`/`hdrRGB10`, `iris_mtk_op`, ESD PT, dan `iris_switch`) serta
  `e7ec4acf` (`6.12` `3a7c1cb0`, adaptasi RE stock X6871: ioctl `0x58`
  `0x40106498` cocok `libpwirisIoctlWrapper.so`, jalur VDO→CMD
  `iris_send_cmd_with_vdo2cmd` + `iris_vdo_mode_send_cmd_post` untuk payload
  OCP >64 B, `abyp_ops` mode VIDEO KCFI-safe `bool(int)` dengan urutan stock
  `IRIS_IP_SYS 0x08` / `IRIS_IP_DMA 0xe5`, inisialisasi `abyp_ops` &
  `PARAM_LIGHTUP` di akhir `iris_prepare()`, fix loop `iris_i2c_send_cmds()`,
  dan 9 hook Iris5 di `panel-rm69220-vdo-x6871.c` beserta dependensi Kleaf
  `mediatek_drm_v1`). Uji live Tahap 2 v1 (`2da2d8accc4dde781307f323d7af67c7`)
  memverifikasi chip fisik `0x6935` hidup end-to-end (`iris_read_chip_id(),
  chip version: 0x6935, chip id: 0x1`, VDO→CMD `iris_send_cont_splash()`,
  3× screen off/on, ioctl HAL `0x40106498`, dan round-trip `ABYP→PT→ABYP`
  dengan backlight passthrough) serta mengungkap dua defect di
  `v1/iris_lightup.c` yang berasal dari impor donor `2b880e61ed4f`:
  1. `WARNING: CPU ... at kernel/workqueue.c:4311 __flush_work` dari
     `iris_clean_frc_status()` (`cancel_work_sync(&pcfg->vfr_update_work)`)
     karena `iris_init_vfr_work(pcfg)` digerbang `if (pcfg->valid >=
     PARAM_PARSED)` di `iris_init()` padahal `valid` masih `PARAM_NONE` —
     diperbaiki oleh `4fee4081` (`6.12` `23cb7fa1`).
  2. Timeout CMDQ 1 detik di setiap screen-off (`iris_lightoff(3504), mode:
     ABYP(1)` → `iris_send_lut(), call GAMMA_LUT, index: 0.` → `[cmdq] wait
     for event 313 become 1 value:0`) karena `iris_quality_setting_off()`
     masih mengirim `GAMMA_LUT` lewat CMDQ setelah `lcm_unprepare()`
     menghentikan VDO mode — diperbaiki oleh `ca490228` (`6.12` `ad1f64dc`)
     dengan menurunkan `pcfg->valid` ke `PARAM_EMPTY` selama
     `iris_quality_setting_off()` dan mengembalikan lebih awal di
     `_iris_send_pq_cmds()` bila `pcfg->valid < PARAM_PARSED`.
  3. Glitch sekilas saat *boot animation* pada reboot Tahap 2 v2
     (`t=13.73s`–`13.93s`, `0,45 s` setelah `bootanim` mulai) karena
     `iris_send_cont_splash()` mengikuti jalur panel CMD-mode (keluar ABYP +
     `iris_lightup()` lewat ratusan burst MIPI VDO→CMD pada panel VIDEO
     tanpa GRAM). RE `mediatek_drm_v1.ko` stock mengungkap jalur
     `_iris_i2c_preload_work()` (`IRIS_LOG I iris_send_cont_splash enter i2c
     preload`) yang tetap di ABYP, mengirim seluruh `iris_lightup()` (burst
     LUT & single register) via I2C `_iris_i2c_s_send_ocp_cmds()`, lalu
     memanggil `iris_abyp_power_down()` — diterapkan oleh `5e4eccc2` (`6.12`
     `d304c6d8`).
  Status build dan uji terkini dicatat di [`STATUS.md`](STATUS.md). Bila
  gejala muncul lagi sebelum screen off/on, tangkap `dmesg` + `mtkfb
  diagnose` saat gejala masih aktif.

### 5.10 Stabilitas: hang senyap 29 November 2026

Kernel `6.18.65-android17-6-gc985884f48da-rama982-4k` dengan modul repack
`6.18.65-android17-6-gc985884f48da-4k` (repack proxy execution: `vendor_boot`
`2b0728cc9b7b5ff1f6603fa4cb990dc7`, `vendor_dlkm`
`54283b9f32b0f25a7f5a075f7235f834`, `odm_dlkm`
`5a7163405eecdd5139ee4c4a9ba05e4e`) boot normal dan memuat `505` modul.
Sekitar `39m22s` kemudian (`t=2362.409636`, boot `00:31:48` WIB) sistem berhenti
total: log terakhir masih rutin (WLAN TX debug, thermal, `core_ctl`,
`servicemanager`), lalu tidak ada log lagi. Kick `hang_detect` terakhir:

```text
[ 2361.726326][ T2376] hang_detect HANG_KICK ( 300)
```

Tidak ada `panic`, `Oops`, `WARNING: CPU`, watchdog, RCU stall, `hung_task`,
maupun call trace di jendela `29` detik terakhir snapshot `console-ramoops`.
Pengguna menekan power pada `01:14:23` (`ro.boot.bootreason=reboot_longkey`),
sekitar `193` detik setelah hang — masih di bawah timeout `hang_detect` `300`
detik — sehingga tidak ada panic/KE baru yang bisa dianalisis.

Catatan bukti: snapshot console berisi `210` baris rusak dari `1.801` baris
(`96` byte NUL), sedangkan snapshot boot bersih sebelumnya hanya `1` baris
rusak/`0` NUL; `ramoops` di perangkat ini memakai `ecc=0`. Penyebab korupsi
buffer ini belum dijelaskan dan bisa jadi petunjuk terpisah.

Empat perbaikan telah diterapkan dan di-build pada `6.18` (lulus `8/8`
`verify-kmi-abi.py` dan `scan-cfi-tracepoints.py` pada repack `ce7029e8c275`:
`vendor_boot` `514e4b59e6482123c23bc60f920c926b`, `vendor_dlkm`
`72c95eb2800f535a1be0468b9d139aa6`, `odm_dlkm`
`8451185081b81f123677c4a733971bc0`); port `6.12` sudah di-commit (belum
di-build). Status pemakaian harian dan uji stabilitas terkini dicatat di
[`STATUS.md`](STATUS.md).

Audit statis tumpukan `scheduler` mengidentifikasi akar masalah hang senyap terkuat bersama tiga cacat sinkronisasi tambahan (`COMMIT-AUDIT` batch pasca-hang):

1. **Deadlock AB-BA `sem->wait_lock` + `RWSEM_SPIN_LOCK` ↔ `rq->lock` (`task_turbo` `6fbdc0abdbe2` / `00806f0a`):** `rwsem_start_turbo_inherit()` / `rwsem_stop_turbo_inherit()` dipanggil dengan `sem->wait_lock` (IRQ off) aktif dan menahan `RWSEM_SPIN_LOCK` lalu memanggil `set_user_nice()` (`pi_lock` → `rq->lock`), berinversi dengan `find_proxy_task()` (`rq->lock` → `sem->wait_lock`). Diperbaiki dengan memindahkan `set_scheduler_tuning()`/`unset_scheduler_tuning()` ke workqueue `system_highpri_wq` lewat `irq_work_queue()` lockless dan ring buffer 32 slot serta fast-path `!READ_ONCE(sem->android_vendor_data1)`.
2. **Entitas `sched_delayed` di `probe_android_rvh_rtmutex_prepare_setprio()` (`task_turbo` `57abc18fa3ec` / `19883831`):** flush `p->se.sched_delayed` (`DEQUEUE_SLEEP | DEQUEUE_DELAYED | DEQUEUE_NOCLOCK`) sebelum `DEQUEUE_SAVE`/`ENQUEUE_RESTORE`.
3. **Leak refcount & overwrite `runnable_vip` (`vip.c` `5a4588b24d7d` / `ac07c45b`):** validasi `task_current_donor()`, `task_is_blocked()`, `sched_delayed`, `vip_push_head`, dan `balance_push_callback` di `vip_queue_push_callback()`, serta kosongkan `per_cpu(runnable_vip, src_rq->cpu)` di `vip_push_runnable()`.
4. **Loop tak berujung `migrate_tasks()` saat `__migrate_task()` dibatalkan (`core_pause.c` `ce7029e8c275` / `4d4b3c5c`):** detach ke `percpu_kthreads` ketika `__migrate_task()` mengembalikan `dead_rq`.

**Prosedur tangkap bukti bila hang berulang:** tunggu `hang_detect` minimal
`300` detik sebelum reset agar snapshot panic/KE sempat ditulis ke `ramoops`,
tangkap `dmesg` + `/proc/<pid>/stack` bila `adb` masih hidup, serta uji
isolasi `echo 0 > /sys/kernel/sched_proxy_exec/enable`. Catat hasil dan durasi
uji ke [`STATUS.md`](STATUS.md).

### 5.11 SensorHub Transsion — hasil uji live dan gap porting

**Status:** **v3–v8 PASS di device untuk CWB RGB/ALS OLED, `Elliptic
Proximity`, CAM_CAL OTP (`3A_GAIN`/`SHADING_TABLE`/`PDAF`), OIS (`dw9828` +
SCP `700 MHz`), dan siklus CWB `bl=0`; sisa uji fisik fokus/OIS pengguna.**
Build hardening v10 (diagnostik NV/CWB/HWC + guard CWB) sudah compile/ABI
PASS dan **PASS live parsial**: stats, HWC ioctl, state monitor, dan CWB
sehat; restore NV setelah SCP recovery belum dipicu. Status uji terpusat dan
MD5 build terbaru dirawat di [`STATUS.md`](STATUS.md).

Rencana penerapan per tahap beserta daftar file dan commit yang diubah sudah
selesai dan diarsipkan di
[`SENSORHUB-PLAN.md`](../archive/6.18/SENSORHUB-PLAN.md); bagian di bawah
mempertahankan analisis akar masalah dan bukti uji live.

#### Fix yang sudah diterapkan (v1–v3)

- **CWB WDMA IRQ wake** (`d530936c62aa` 6.18 / `ebe4269eaa30` 6.12):
  `mtk_wdma_irq_handler()` sekarang men-set `cwb_task_active` dan
  membangunkan `cwb_wq` saat IRQ frame-complete berasal dari komponen
  CWB yang cocok, sehingga `mtk_drm_cwb_monitor_thread()` dapat memanggil
  `mtk_drm_cwb_give_buf()` dan `copy_done`.
- **Action `8` telemetry filter** (`c7166229547b` 6.18 /
  `517f483ab9cc` 6.12): action `8` dikenali sebagai
  `sensor_translate_arr_log()` pada stock; fungsi tersebut hanya
  mengirim `printk`/`tranlog_local`. Port ini tidak mengimplementasikan
  telemetry Transsion, jadi action `8` dibuang sebelum validasi event
  biasa dan tidak lagi dicatat sebagai event invalid.
- **CWB callback buffer guard** (`b1cd5d98a255` 6.18 /
  `08def58c8ac0` 6.12): uji perangkat follow-up v1 memicu UBSAN
  `array index out of bounds` di `mtk_drm_cwb_monitor_thread` karena
  `buf_idx = 3` dan `next_idx = 1 - buf_idx = 0xfffffffe`. Jalur addon
  CWB juga memajukan `buf_idx` pada ring 10 slot, sementara callback
  `give_buf` memakai flip dua buffer. Addon sekarang tidak memajukan
  `buf_idx` saat `funcs->get_buffer` aktif; `give_buf` juga membatasi
  indeks target ke pasangan callback.
- **Non-secure CWB LARB/CMDQ guard** (`536205472255` 6.18 /
  `435809b332c3` 6.12): pada uji v2, `mtk_wdma_start()` memanggil
  `aid_sel_manual()` tanpa syarat walaupun buffer CWB tidak secure,
  sehingga memulai secure CMDQ client dan memicu hung-task berulang di
  `cmdq_sec_pkt_wait_complete()`. Status `addon_is_secure` kini diisi
  eksplisit dari `cwb_info->is_sec` dan `aid_sel_manual()` hanya dipanggil
  untuk buffer secure.
- **Demote log CWB per-frame** (`02eb46721357` 6.18 /
  `460bb43ebd9c` 6.12): menurunkan log per-frame `[capture] config addr`
  di `mtk_wdma_addon_config()` dan `[capture] copy buf` di
  `mtk_drm_cwb_copy_buf()` dari `DDPMSG` ke `DDPDBG` agar tidak
  membanjiri ring buffer `dmesg`.
- Build modul + repack v3 (`02eb46721357`) lulus **8/8**
  `verify-kmi-abi.py --kver 6.18` (`9.877` simbol ABI, `487` modul).

#### Bukti uji live v3 (`02eb46721357`) — PASS

Uji live dilakukan pada `6.18.65-android17-6-g15b092a2c7fb-rama982-4k`
dengan `vendor_boot_a` `72042d23b9b2f82b193ea639131abc4e` dan
`vendor_dlkm_a` `c7f198d51306bb85eb883f1ded21479c` (`505` modul termuat,
uptime teramati `5 min`):

- Probe platform driver berhasil:

```text
tran_sensor probed: brightness=1 cwb=1 roi=(836,46,58,58) nv=1/3
```

- `/proc/hf_manager` mendaftarkan seluruh `25` sensor termasuk `8` sensor
  custom (`71` `lsm6dsv_temp`, `73` `ois`, `80` `elliptic_fusion`, `87`
  `msc`, `91` `atu`, `93` `head_posture`, `99` `pickup`, `104` `vehicle`);
  `dumpsys sensorservice` menampilkan `25` hardware sensor + `Elliptic
  Proximity`.
- **CWB RGB live PASS:** `/proc/rgb_screeninfo` melaporkan nilai RGB
  non-nol yang berubah dinamis mengikuti tampilan layar dan backlight
  (`68:82:109:5` → `68:81:109:5` pada `backlight=727`, `64:78:106:5` pada
  `backlight=216`, `0:0:0:5` saat kamera terbuka dengan bagian atas layar
  hitam, dan kembali `68:82:109:5` di home screen). IRQ WDMA pipe kanan
  (`14418000.disp_wdma0`) dan pipe kiri (`14018000.disp_wdma0`) berjalan
  serempak (`+62..73 Hz`), `[mtk_drm_cwb]` di state `S`, `underrun_cnt=0`.
- **Stabilitas & kebersihan log PASS:** `0` kemunculan `UBSAN`, `Oops`,
  `Internal error`, `blocked for more than`, `hung_task`,
  `cmdq_sec_pkt_wait_complete`, `EMIMPU`, `MIUMPU`, `rcu_preempt`,
  `invalid cwb buffer`, `invalid sensor event`, maupun `read wrong sensor`.
  Log `[capture]` hanya muncul `17` baris saat inisialisasi awal
  (`t=18.46–18.48s`) tanpa flood per-frame.
- **Aliran sensor & OIS HAL:** `stk35f62_als` melaporkan `16–34 lux` tiap
  `200 ms`, `lsm6dsvq_acc`, `step_count`, dan `vehicle` aktif. Saat kamera
  dibuka/ditutup, `MtkCam/SensorProviderService` terhubung ke
  `/dev/hf_manager` dan memanggil `HfManager: activateSensor sensor:73
  enable:1` / `enable:0` tanpa error.
- **SCP sleep & jalur ScreenInfo:** `scp core0 sleep count` terus naik
  normal (`9860 → 14089 → 14138`, `+49` sleep per 2 detik). Logcat
  mencatat `HfManager: ScreenInfo feature not supported, skip ScreenInfo
  sensor control for sensor 5`, menegaskan jalur CWB kernel memang jalur
  aktif pada X6871.

#### Akar masalah yang diselesaikan (v1–v3)

1. **CWB tidak menghasilkan data (v0 → fixed di v1):** pada source port
   awal, `cwb_task_active` tidak pernah diset `1` dan `cwb_wq` tidak
   dibangunkan di `mtk_wdma_irq_handler()`, sehingga `copy_done` tidak
   pernah berjalan dan `/proc/rgb_screeninfo` selalu `0:0:0:5`.
2. **Panic UBSAN `buf_idx` (v1 → fixed di v2):** addon CWB memajukan
   `buf_idx` pada ring 10 slot sementara mode callback `give_buf` memakai
   flip dua buffer (`1 - buf_idx`), sehingga `buf_idx >= 2` memicu
   underflow indeks array.
3. **Hung-task `cmdq_sec_pkt_wait_complete()` & flood `[capture]` (v2 →
   fixed di v3):** `mtk_wdma_start()` memanggil `aid_sel_manual()` untuk
   buffer CWB non-secure sehingga memulai secure CMDQ client yang tidak
   pernah selesai; log `DDPMSG` per-frame di `mtk_wdma_addon_config()` dan
   `mtk_drm_cwb_copy_buf()` juga memenuhi ring buffer `dmesg`.
4. **Action `8` dari SCP (v0 → fixed di v1):** event `transceiver invalid
   sensor event 1 8` (12x+) adalah jalur telemetry stock
   `sensor_translate_arr_log()` (`printk`/`tranlog_local`) dan kini
   dibuang sebelum validasi event biasa (`0` kemunculan di v3).

#### Observasi minor & temuan terpisah pada sesi v3

- **Non-blocking (SensorHub/CWB):**
  - `4x [DISP][E][capture] cwb enable, but has not comp` hanya muncul
    sesaat (`t=18.465–18.486s`) saat alokasi 10 buffer GEM sebelum
    `cwb_info->comp` dipasang (`t=18.489s`); setelah itu `0` kemunculan.
  - `[hf_manager][android.hardwar][1434:1576] Buffer filter 5 ...` (~1x/s)
    berasal dari `filter_event_by_timestamp()` yang menyaring timestamp
    duplikat ALS dari SCP; `0` `Buffer full`/`Buffer reset`.
- **Terpisah di luar SensorHub (2 `WARNING: CPU` saat uji kamera v3):**
  - `mtk_ccd_remoteproc`: `WARNING: CPU: 4 PID: 2379 at fs/file.c:37
    __file_ref_put_badval+0x70/0x90` (`imbalanced put on file reference
    count`) pada `mtk_cam_ctx_stream_off` →
    `mtk_cam_img_working_buf_pool_release` → `mtk_ccd_put_buffer` →
    `mtk_ccd_buf_put` → `dma_heap_buffer_free` → `fput` pasca
    `mtk_ctx_watchdog_stop: complete timeout`.
  - `scheduler` (`core_pause`): `WARNING: CPU: 2 PID: 35 at
    kernel/sched/sched.h:1727 deactivate_task.cold+0x6c/0xac` dan
    `dequeue_task_rt+0x3d8/0x48c` pada `migration/2` (`Stopper:
    drain_rq_cpu_stop [scheduler] <- try_drain_rqs [scheduler]`).

#### Hasil uji lanjutan v3 & dua fix baru di build v4 (1 Desember 2026)

1. **Verifikasi IPI `cmd = 12` (brightness), `cmd = 13` (RGB), kompensasi
   OLED ALS, dan Doze/AOD pada v3 — PASS:**
   - Kprobe `tran_sensor_send_ctrl(type=5, cmd=12, len=8)` memverifikasi
     pemetaan brightness `5119 → v0=510`, `216 → v0=13`, dan ramp halus
     pada interval `25 ms` (seluruh IPI `ret=0` dari SCP);
     `tran_sensor_send_ctrl(type=5, cmd=13, len=16)` mengirim RGB
     `(71,86,118)`/`(74,89,120)` (`ret=0`).
   - Sweep backlight `200 → 2048 → 4096 → 5119` mempertahankan pembacaan
     `stk35f62_als` stabil di `32–35 lux` (kompensasi `STKLIB::calcOLEDNoise`
     aktif).
   - 2x siklus Doze/AOD (`Awake ↔ Dozing`, `panel_doze_enable/disable`)
     berjalan bersih (`underrun_cnt=0`). Siklus screen-off penuh (`Asleep`,
     `bl=0`) belum terpicu karena `mStayOn=true` saat USB tersambung.
2. **Akar masalah & fix `Elliptic Proximity` (`AP 80`) — `135c3df81301`
   (6.12 `c67b29f3d5f8`):**
   - **Gejala:** aktivasi `Elliptic Proximity` via `sensors.elliptic.so`
     mengirim `ultrasound-proximity=1` ke Audio HAL, tetapi gagal:
     `W AudioALSADriverUtility: mixerCtrlGetValueByName() fail, mtk_scp_ultra_engine_state id 0`
     dan `D UltrasoundOutOfCallManager: HandleUsecaseRequest(), scp not support`.
   - **Akar masalah:** kprobe membuktikan `mtk_scp_ultra_engine_state_get()`
     mengembalikan `0`, tetapi mengisi `value[0] = scp_ultra->usnd_state = -1`
     (`SCP_ULTRA_STATE_IDLE`). `tinyalsa` `mixer_ctl_get_value()` menganggap
     nilai `< 0` sebagai error baca. Disassembly biner stock
     `snd-soc-mtk-scp-ultra.ko` memastikan `mtk_scp_ultra_pcm_new()` dan
     rollback kegagalan `SCP_ULTRA_STATE_ON` menginisialisasi `usnd_state = 3`
     (`SCP_ULTRA_STATE_OFF`), serta menolak input `< SCP_ULTRA_STATE_ON`.
   - **Fix:** `mtk-scp-ultra-platform-driver.c` kini menginisialisasi dan
     me-rollback `usnd_state` ke `SCP_ULTRA_STATE_OFF` (`3`) serta menolak
     `val < SCP_ULTRA_STATE_ON`.
3. **Akar masalah & fix OIS (`AP 73` / `dw9828`) — `1ec1b647e9c3`
   (6.12 `d9f5928e66fe`):**
   - **Gejala:** pengguna melaporkan OIS tidak bekerja; saat kamera dibuka,
     `camerahalserver` (`SensorProvider`, `eSensorType[8] → HF type 73`)
     mengirim `transceiver_config(73, len=44)` (`d2=103/101/102`, `ret=0`)
     dan `transceiver_enable(73, en=1, delay=1000000 ns)` (`ret=0`),
     `dw9828` hanya melapor `250 Hz` (burst 5 event tiap `20 ms`), dan
     `/proc/scp_dvfs/scp_dvfs_ctrl` tetap tertahan di `cur=350MHz`
     (`feature=1, freq=290, enable=1`), tidak pernah naik ke `700 MHz`.
   - **Akar masalah:** `sensor_freq.c` dan `custom_cmd.c` hanya mencocokkan
     slot standar MediaTek `SENSOR_TYPE_OIS..OIS3` (`58..61`), sedangkan
     stock X6871 `sensorhub.ko` menempatkan OIS di `73`, `95`, `96`, `105`
     (`HIGH`, `700 MHz`) dan secondary gyro di `84` (`MEDIUM`, `290 MHz`).
   - **Fix:** daftarkan `SENSOR_TYPE_TRAN_OIS` (`73`), `95`, `96`, `105`
     (`HIGH`) dan `84` (`MEDIUM`) di `hf_sensor_type.h`, `sensor_freq.c`,
     serta routing SAP `custom_cmd.c`.

#### Hasil uji live v4 & tiga fix baru di build v5 (1 Desember 2026)

Uji live v4 pada `vendor_dlkm_a` `00e5dfa782e1d90ad9818ae344a1fe14` (`505`
modul termuat, `0` UBSAN/`hung_task`/`WARNING: CPU`) memverifikasi kedua
fix v4 sekaligus mengungkap dua celah fungsional tersisa:

1. **Verifikasi v4 — `scp-ultra` & OIS SCP `700 MHz` PASS:**
   - `snd-soc-mtk-scp-ultra` (`135c3df81301`): error `scp not support`
     hilang; Audio HAL membuka `ADDA` + `DL7` (`48 kHz`) + `VUL3` (`48 kHz`)
     + earpiece/mic; `mtk_scp_ultra_engine_state_set()` menjalankan transisi
     lengkap `ON (0) → START (1) → STOP (2) → OFF (3)` dengan
     `ret=1, ack_return=2` dari SCP; `elliptic_fusion` (`type:80`) masuk
     Active List.
   - OIS SCP `700 MHz` (`1ec1b647e9c3`): `sensor_control_scp(id=1, val=700)`
     terpanggil saat kamera dibuka; `/proc/scp_dvfs/scp_dvfs_ctrl` naik ke
     `cur=700MHz, expect=700MHz, kernel=700MHz` (`feature=1, freq=700,
     enable=1`) dan turun kembali ke `cur=350MHz` (`freq=290`) saat kamera
     ditutup; `dw9828` mengalirkan `830` event (`~250 Hz`, 5 event / 20 ms)
     dengan respons PID hall teredam (`169.2 → -35.4 → -112.2 → +44.2 →
     -19.0 → -1.0`).
2. **Akar masalah & fix OIS masih terasa tidak aktif secara fisik — vendor
   `8e261b8` (6.12 `7d7e0bd`):**
   - **Gejala & bukti kprobe:** pengguna melaporkan kamera masih terasa
     seperti tanpa OIS meskipun SCP naik ke `700 MHz`. Kprobe pada
     `eeprom_ioctl()` saat kamera dibuka membuktikan `camerahalserver`
     memanggil `ioctl(/dev/camera_eeprom0, 0xc0306911)`
     (`_IOWR('i', 17, 0x30)`) dan menerima `ret=-1` (`No such command`).
     Akibatnya `SensorProvider` mengirim `idata3=0, idata4=0`
     (`gyro_gain_x=0, gyro_gain_y=0`) ke `dw9828`, sehingga gain kompensasi
     gyro OIS bernilai nol.
   - **Akar masalah (disassembly `camera_eeprom_v4l2.ko` stock):** biner
     stock (`get_cal_OIS_data`, `do_OISread_OTPdata_hm6sx`,
     `cal_layout_sois_table`) mengimplementasikan ioctl `0xc0306911` dengan
     struct `0x30` byte (`sensor_id` di `+0x20`, `size` di `+0x28`,
     `data[4]` di `+0x2c`) untuk membaca 4 byte OTP gyro gain OIS dari
     EEPROM S5KHM6SX (`camera_eeprom0`, I2C `0x50`) pada offset `0x3716`.
   - **Fix (`alps-vendor_mediatek_kernel_modules` `8e261b8` / 6.12
     `7d7e0bd`):** tambahkan `X6871_CAM_CAL_OIS_READ` (`0xc0306911`) dan
     `x6871_cam_cal_read_ois()` pada `mtkcam/cam_cal/src_v4l2/` (dengan
     verifikasi header S5KHM6SX sebelum membaca 4 byte di offset `0x3716`).
3. **Akar masalah & fix `Elliptic Proximity` menghasilkan 0 event near/far —
   `305b402141a2` + `ff447152c5ca` (6.12 `f104f2f6acd8` + `22964fe55ed8`,
   manifest `cfa8dec`):**
   - **Gejala:** meskipun `scp-ultra` sudah membuka jalur `DL7`/`VUL3`, uji
     di DevCheck dan panggilan 9 detik menghasilkan `0` event near/far.
   - **Akar masalah:** `sensors.elliptic.so` (`/vendor/etc/elliptic_sensor.xml`)
     membaca event proximity dari char device `/dev/elliptic0`, sementara
     Audio HAL menyetel kontrol mixer ALSA `Ultrasound Mode`, `Ultrasound
     Custom Setting *`, `Ultrasound RampDown`, `Ultrasound Suspend`, dan
     `Ultrasound Log Level`. Pada `vendor_dlkm` stock X6871, semuanya
     disediakan modul GPL `elliptic-ultrasound.ko` (`depends=scp,
     mtk_tinysys_ipi`, dihubungkan melalui `elliptic_add_platform_controls()`
     di akhir `mt6895_add_misc_control()` pada `snd-soc-mt6895-afe.ko`),
     didukung ID IPI `56`/`57` dan `SCP_ELLIPTIC_DEBUG_MEM = 22`
     (`NUMS_MEM_ID = 23`) pada `scp.ko`.
   - **Fix:**
     - `305b402141a2` / 6.12 `f104f2f6acd8`: tambah `IPI_OUT_ELLIPTIC_ULTRA_0
       = 56`, `IPI_IN_ELLIPTIC_ULTRA_0 = 57` (`10` word), dan
       `SCP_ELLIPTIC_DEBUG_MEM = 22` (`NUMS_MEM_ID = 23`) di `scp.ko`.
     - `ff447152c5ca` / 6.12 `22964fe55ed8`: porting `elliptic-ultrasound.ko`
       dari donor resmi Infinix MT6897 (`sound/soc/transsion/elliptic/`),
       perbaikan API `class_create("chardev")` dan unbalanced `spin_unlock()`
       di `elliptic_data_io_cleanup()`, hook `elliptic_add_platform_controls()`
       di `mt6895-misc-control.c`, dan aktifkan `CONFIG_SND_SOC_ELLIPTIC_ULTRASOUND`
       di `X6871.config`.
     - Manifest `cfa8dec`: tambahkan `elliptic-ultrasound.ko` ke daftar modul
       dan `modules.load` `vendor_dlkm` sebelum `snd-soc-mt6895-afe.ko`.

#### Hasil uji live v5 & fix header EEPROM di build v6 (1 Desember 2026)

Uji live v5 pada `vendor_dlkm_a` `405d27f8b5d357f81cb990cf67cb6ad6` (`506`
modul termuat):

1. **`Elliptic Proximity` (`AP 80`) — PASS di device:**
   - `elliptic_ultrasound.ko` termuat (refcount `3`), `/dev/elliptic0` dan
     `/dev/elliptic1` terbentuk (`crw-r--r-- system system
     u:object_r:sensors_device:s0`), `[ELUS] Opened device elliptic0`, dan
     `0` error `Unsupport mixer ctl`.
   - `sensors.elliptic@2.0` menerima dan memposting event nyata ke
     `dumpsys sensorservice` (`5.00003` FAR ↔ `0.000000` NEAR) dan lolos
     uji manual pengguna.
2. **Akar masalah & fix fokus (AF/PDAF) + OIS pada v5 — vendor `2bdddd8`
   (6.12 `962b812`):**
   - **Gejala & bukti kprobe:** pengguna melaporkan fokus dan OIS masih
     aneh; `aw8601af` menyapu kasar `134 → 204 → ... → 834` dan
     `transceiver_config(type=73)` tetap menerima `d3=0, d4=0`. Kprobe pada
     `x6871_cam_cal_read_ois+0x130` membuktikan
     `Common_read_region(off=0x1, len=4)` mengembalikan `ret=4` dengan nilai
     **`hdr=0x00000000`** (bukan `0x010b00ff`), sehingga `x6871_read_header()`
     langsung keluar `CAM_CAL_ERR_NO_DEVICE` sebelum membaca `0x3716`
     maupun blok kalibrasi lain.
   - **Verifikasi EEPROM asli & biner stock:** dump 8 KB pertama
     `/dev/camera_eeprom0` membuktikan offset `0x0001..0x0004` berisi
     `00000000`, sementara seluruh blok OTP dan checksum-nya valid (`AWB`
     `0x0c81` checksum `0xb3 == 0xb3`, `AF` `0x0c91` `5000`/`100`/`334`/`744`,
     `LSC` `0x0ca0` marker `0xff01` checksum `0xa5 == 0xa5`, `PDAF` `0x13ee`
     flag `0x01` `"PD01"` checksum `0x0d == 0x0d`). Disassembly
     `layout_check()` pada `camera_eeprom_v4l2.ko` stock mengonfirmasi biner
     stock tidak pernah membandingkan 4 byte header terhadap konstanta
     template `0x010b00ff` (baik untuk `s5khm6sx_mtk_eeprom` maupun
     `gc32e1_mtk_eeprom`).
   - **Fix (`alps-vendor_mediatek_kernel_modules` `2bdddd8` / 6.12
     `962b812`, `Fixes: 1d259ab7de17`):** `x6871_read_header()` kini hanya
     memverifikasi alamat I2C dan keterbacaan 4 byte header pada offset
     `0x0001`, selaras dengan `layout_check()` stock.

#### Hasil uji live v6 & fix `X6871_CAM_CAL_QUERY` di build v7 (1 Desember 2026)

Uji live v6 pada `vendor_dlkm_a` `786a4acda126bafdcd3693bc9389d323` (`506`
modul termuat, `0` UBSAN/`hung_task`/`Oops`):

1. **OIS OTP (`0xc0306911`) & SCP `700 MHz` — PASS di device:**
   - Kprobe membuktikan `x6871_cam_cal_read_ois(cmd=20, sid=6870)` membaca
     `0x0001` (4 B) lalu `0x3716` (4 B), dan `transceiver_config(type=73,
     len=44)` kini mengirim `d2=103, d3=12035, d4=11409` (`gyro_gain_x`,
     `gyro_gain_y`) ke `dw9828` (sebelumnya `0, 0`), dengan SCP aktif di
     `cur=700MHz, expect=700MHz, kernel=700MHz`.
2. **Akar masalah & fix `ERR_NO_PDAF` (`X6871_CAM_CAL_QUERY`) — vendor
   `5233535` (6.12 `b57dfb8`):**
   - **Gejala & bukti kprobe:** logcat masih mencatat `CamCalCamCal: Return
     ERROR ERR_NO_PDAF` dan `X6871_CAM_CAL_READ` (`0xec30690f`) tidak pernah
     dipanggil. Kprobe pada `eeprom_ioctl` & `x6871_cam_cal_matches`
     membuktikan `camerahalserver` memanggil `X6871_CAM_CAL_QUERY`
     (`0xac306914`) empat kali **sebelum** `CAM_CALIOC_S_SENSOR_INFO`
     (`sid=0x0`), sehingga `!x6871_cam_cal_matches(pdata, 0)` mengembalikan
     `-EPERM` dan HAL melewati jalur baca GKI `0xec30690f`.
   - **Paritas stock & fix:** disassembly `eeprom_ioctl` dan
     `get_if_use_legacy` pada `camera_eeprom_v4l2.ko` stock menunjukkan
     `0xac306914` memanggil `get_if_use_legacy(pdata)` langsung (kembali `0`
     ketika mode legacy tidak aktif). Commit `5233535` (6.12 `b57dfb8`,
     `Fixes: 1d259ab7de17`) menggabungkan `case X6871_CAM_CAL_QUERY:` ke
     jalur `case CAM_CALIOC_G_GKI_QUERY:`.

#### Verifikasi live build v7 (1 Desember 2026)

Uji live v7 pada `vendor_dlkm_a` `0fe650472def6b0c523e07854453c8b1` (`506`
modul termuat, `/dev/elliptic0` aktif, `0` UBSAN/`hung_task`/`Oops`/
`rcu_preempt`/`MIUMPU`):

1. **CAM_CAL OTP (`0xac306914` + `0xec30690f`) — PASS di device & paritas stock terkonfirmasi:**
   - Kprobe pada `x6871_cam_cal_read()` dan titik kembalinya (`+0x3ac`) untuk
     `sid=6870` (`S5KHM6SX`) mengonfirmasi HAL memanggil `X6871_CAM_CAL_READ`
     dan menerima **`ret=0x0`** (`CAM_CAL_ERR_NO_ERR`) untuk `cmd=3`
     (`3A_GAIN`: AWB + AF), `cmd=2` (`SHADING_TABLE`: LSC 1868 B), dan
     `cmd=4` (`PDAF`: 1500 B); `0` kemunculan `ERR_NO_PDAF` di logcat dan
     `aw8601af` melakukan inisialisasi posisi ke `334` (`S2aAf[0]` dari OTP
     AF).
   - `cmd=0` (`MODULE_VERSION`) mengembalikan `0x1` (`CAM_CAL_ERR_NO_VERSION`);
     pemeriksaan tabel `.data` `s5khm6sx_mtk_eeprom` (`cal_layout_tbl[0..8]`)
     pada `camera_eeprom_v4l2.ko` stock memverifikasi hanya slot `2` (`LSC`),
     `3` (`3A_GAIN`), dan `4` (`PDAF`) yang memiliki `Include=1` (bersama
     tabel OIS `0x3716`), sehingga seluruh kode kembali `cmd=0..8` kini
     cocok 1-ke-1 dengan biner stock.
2. **OIS OTP (`0xc0306911`) & stream `dw9828` (`type=73`) — PASS di device:**
   - Kprobe membuktikan `x6871_cam_cal_read_ois(cmd=20, sid=6870)` ->
     `SensorProviderService` mengirim `value=12035` / `11409` ->
     `transceiver_config(type=73, d2=103, d3=12035, d4=11409)` ->
     `transceiver_enable(type=73, en=1)`, dengan `/proc/scp_dvfs/scp_dvfs_ctrl`
     bertahan di `cur=700MHz, expect=700MHz, kernel=700MHz`.
   - Trace `hf_manager_report_event` (`tp == 73`) selama preview kamera
     (`282.665s .. 292.345s`, `9,68` detik) merekam **`2.421` event**
     (`~250 Hz`, interval `4 ms` per batch `20 ms`) dengan penurunan error
     hall PID loop tertutup (`w1: 179000000 → 1200000 → 800000`,
     `w2: -272200000 → -800000 → -1200000`).

#### Follow-up paritas CWB R/B & `/proc/rgb_screeninfo` di build v8 (1 Desember 2026)

Audit ulang biner stock `mediatek_drm_v1.ko` (`user_copy_done_function`,
`transsion_get_cwb_rgb_info`) dan `sensorhub.ko` (`tran_sensor_cwb_init`,
`cwb_status_read`) mengungkap dua ketidakcocokan pada jalur CWB aktif:

1. **Swap kanal Red/Blue pada `tran_cwb_copy_done()` — `b6cc7bc0b92c`
   (6.12 `81b4ef9c9e0e`, `Fixes: 5b664dfca549`):**
   - `set_cwb_info_buffer()` memakai format `DRM_FORMAT_RGB888`, yang oleh
     `wdma_fmt_convert()` (`mtk_disp_wdma.c`) dipetakan ke
     `MEM_MODE_INPUT_FORMAT_RGB888` tanpa `MEM_MODE_INPUT_SWAP`. Pada WDMA
     DISP MediaTek, urutan byte `DRM_FORMAT_RGB888` di memori adalah
     *little-endian* `[B, G, R]` (`pix[0]=B, pix[1]=G, pix[2]=R`), sesuai
     akumulasi biner stock.
   - `tran_cwb_copy_done()` di `mtk_debug.c` (`mediatek_drm_v1.ko`, di
     `vendor_boot`) kini mengakumulasi `pix[i * 3]` ke `sum_b` dan
     `pix[i * 3 + 2]` ke `sum_r`.
2. **Mode dan urutan field `/proc/rgb_screeninfo` — `bc0a9b5e493d`
   (6.12 `f62f200a4f93`, `Fixes: 92ab4760bab7`):**
   - Biner stock memanggil `proc_create("rgb_screeninfo", 0x1b6 /* 0666 */,
     ...)` dan memformat 4 baris `sprintf` memakai `"%d:%d:%d:%d\n..."`
     dengan urutan **`stype:r:g:b`** (contoh `5:R:G:B` untuk slot `0` saat
     `ml_als_support` aktif).
   - `tran_sensor.c` (`sensorhub.ko`, di `vendor_dlkm`) kini membuat entri
     `0666` dan mengeluarkan `seq_printf(m, "%u:%u:%u:%u\n", stype, rgb.r,
     rgb.g, rgb.b)`.

Build v8 lulus `8/8` `verify-kmi-abi.py` dan `3/3` `check-private-structs.py`
dengan `0` warning compiler baru pada file terdampak, dan **PASS uji live
di perangkat** (`vendor_boot_a` `ac34755c981d8fa00bbef99e0dd19ee6`,
`vendor_dlkm_a` `c0544c18606b40952b2be869bc56c81f`, `odm_dlkm_a`
`06ff802d6247f783706b1ef7847cca12`, `sensorhub.ko`
`e439dec42e9cc3727f8f2f07242a2dae`):

- Boot penuh (`506` modul, `sys.boot_completed=1`, `25` hardware sensor di
  `dumpsys sensorservice`, `[6.125247] tran_sensor probed: brightness=1
  cwb=1 roi=(836,46,58,58) nv=1/3`, `[11.506215] [ELUS] Opened device
  elliptic0`, `stk35f62_als` aktif `13.00 lux`).
- Kebersihan log: `0` kemunculan `WARNING: CPU`, `UBSAN`, `Internal error`,
  `Oops`, `blocked for more than`, `hung_task`, `EMIMPU`, `MIUMPU`,
  `rcu_preempt`, `invalid sensor event`, `invalid cwb buffer`,
  `read wrong sensor`, maupun AVC `proc_rgb_screeninfo`.
- **Paritas `/proc/rgb_screeninfo` & uji kanal murni R/G/B CWB PASS:** node
  tampil `-rw-rw-rw- 1 root root u:object_r:proc_rgb_screeninfo:s0` (baca
  non-root OK), bertransisi `5:14:10:8` → `5:108:80:66` → `5:109:81:68`
  (cocok dengan ROI `(836,46,58,58)` framebuffer `104.4:80.6:69.4`). Pada
  uji warna murni fullscreen (`bl=4095`), `/proc/rgb_screeninfo` melaporkan
  **Merah** `255:0:0` → **`5:232:38:4`**, **Hijau** `0:255:0` →
  **`5:71:239:33`**, dan **Biru** `0:0:255` → **`5:65:45:245`**.
- **Uji otomatis Camera (`com.transsion.camera`) Foto + Video PASS:**
  `configCalibrationSensor sensorType(8) SENSOR_TYPE_OIS_DATA(8)` mengirim
  `value=12035` / `11409`; `af_mgr` mengunci fokus pada 20 frame (`afMode = 4,
  afState = 2, vcmNextPosition = 494, isFocusFinish = 1, isFocused = 1,
  focusDistance = 4.287317`); `/proc/scp_dvfs/scp_dvfs_ctrl` naik dari
  `175MHz` ke **`700MHz`** (`feature=1`) saat preview Foto & Video lalu turun
  ke `175MHz` setelah `force-stop`. Bidikan Foto (`237.399` B JPEG valid)
  dan rekaman Video 4 detik (`16` MB MP4) berhasil tanpa
  `__file_ref_put_badval` maupun `drain_rq_cpu_stop` (`0` kemunculan). Saat
  transisi Foto → Video teramati `1x` `WARNING: CPU: 6` di
  `mtk_cam_vb2_buf_prepare+0x1c0/0x1d4 [mtk_cam_isp]` (`videobuf2-core.h:1231`
  `WARN_ON_ONCE(size > vb->planes[plane_no].length)` akibat `isp7_1`
  `mtk_cam-video.c` tidak mengembalikan `-EINVAL` ketika `plane size is too
  small:15122432<24000000`, namun `vb2` melakukan *clamp* aman dan perekaman
  tetap berjalan).
- **Siklus layar mati `bl=0` & bangun CWB PASS:** via `KEYCODE_SLEEP` layar
  memasuki `Display State=OFF` (`mScreenState=OFF`, `brightness=0`,
  `panel_ext_lcm_power_set status=0`), `/proc/rgb_screeninfo` menjadi
  `5:0:0:0`; saat bangun melalui `Dozing` (`brightness=719`, `5:1:1:1`) ke
  `Awake` (`Display State=ON`, `5:13:10:8`), `[mtk_drm_cwb]` tetap di state
  `S` dengan `0` `WARNING: CPU`/underrun/hang baru.

#### Source hardening v10: observability NV/CWB/HWC & guard CWB (1 Desember 2026)

Tiga commit source diterapkan di 6.18 dan di-cherry-pick ke 6.12
(`013d5383b19d`, `a7b92ae5ae92`, `342ec9d1c97e`) untuk menutup gap
verifikasi dan paritas stock yang masih tersisa:

1. **`14239d347358` — instrumentasi recovery/CWB + fallback probe:**
   - `transceiver_restore_sensor()` mencatat keberhasilan replay NV dan
     memanggil counter `tran_sensor_note_nv_restore()`; log yang dicari
     setelah SCP recovery adalah
     `transceiver restored N NV block(s) type=...`.
   - `tran_sensor.c` mengekspos `/proc/tran_sensor_stats` (0600) dengan
     counter NV store/restore, ALS enable/disable, brightness TX, CWB RGB
     TX, CWB enable, HWC CWB, serta `last_nv_type/len/ret`.
   - Jika `transsion_cwb_registor()` menolak ROI DT, jalur CWB di-disable
     dan workqueue CWB dibersihkan; brightness/ALS tetap berjalan.
2. **`0866ffd4ec29` — serialisasi + power guard CWB:**
   - `transsion_cwb_enable()` sekarang diserialisasi dengan mutex dan
     memegang `DISP_VIDLE_USER_CRTC` selama ROI → enable → set user buffer,
     seperti wrapper stock.
   - `tran_cwb_active_lcm` diinisialisasi `-1` dan dikosongkan saat enable
     gagal/disable agar callback in-flight tidak memakai slot lama.
3. **`0ef1be65910c` — validasi ioctl HWC + statistik state monitor:**
   - ioctl `0x4008610b` menolak `rgb_packet.length` nonzero selain 3,
     sambil mempertahankan fallback stock length-0 → 3.
   - `/proc/hf_manager_stats` (0600) mengekspos counter HWC CWB dan state
     monitor init/poll/stop/destroy/report. Ini membuat `HfStateLooper`
     dan jalur HWC bisa diuji tanpa log per-call.

Build v10 (`0ef1be65910c` + vendor `0f7a30c`) lulus `8/8`
`verify-kmi-abi.py` (`9.877` simbol ABI, `488` modul runtime), `3/3`
`check-private-structs.py`, `0` warning/error baru pada file yang diubah,
dan `kernel_dirty_files=0`. Artefak: `vendor_boot`
`aaaec5e73459a4cef91f59b1435a81af`, `vendor_dlkm`
`9af8c5da91e3bbaed9fd09681f00d50d`, `odm_dlkm`
`06ff802d6247f783706b1ef7847cca12`.

Uji live 2 Des 2026 pada perangkat yang menjalankan v10:

- `/proc/tran_sensor_stats`: `probed=1 brightness=1 cwb=1 ml_als=1 nv=1/3`,
  ALS aktif, `brightness_tx ok=49 fail=0`, `cwb_rgb_tx ok=3628 fail=0`,
  `cwb_enable ok=1 fail=0 active=1`, `hwc_cwb ok=6 fail=0`,
  `nv_store=3`, `nv_restore ok=0`.
- `/proc/hf_manager_stats`: HWC CWB `calls=9 ok=6 fail=3` (3 fail adalah uji
  length invalid yang memang ditolak `-EINVAL`), state monitor
  `init=6/6 poll=6/6/0 stop=6/6 destroy=6/6 report=1 last=1`.
- Uji ioctl userspace: HWC valid `ret=0`; HWC `length=2` `-EINVAL`; state
  monitor init/poll/stop/destroy `ret=0` dan hasil poll
  `type=5 state=1`.
- `/proc/rgb_screeninfo` live `5:117:91:78`; `dmesg` tanpa
  `cmdq_sec_pkt_wait_complete`, `hung_task`, `UBSAN`, `Oops`,
  `invalid cwb`, maupun `WARNING: CPU`.
- **Belum diuji:** restore NV `cmd=4` pasca SCP recovery (`nv_restore=0`)
  dan fallback CWB saat registrasi ROI gagal.

#### Belum terverifikasi penuh & uji berikutnya

1. **Uji genggam tangan pengguna pada Camera:** verifikasi subjektif kecepatan
   fokus PDAF/AF dan efek redaman fisik OIS saat digerakkan dengan tangan.
2. **Deep suspend penuh (`Asleep`) tanpa kabel USB** pada CWB.
3. **Sisa uji live build v10:** paksa SCP recovery lalu pastikan muncul
   `transceiver restored 3 NV block(s) type=5` dan counter
   `nv_restore` naik; uji fallback CWB saat ROI registrasi gagal; ulangi
   CWB RGB, layar mati/AOD, dan pastikan tidak ada regresi
   `hung_task`/flood log. Status ringkas dan MD5 terbaru dirawat di
   [`STATUS.md`](STATUS.md).

### 5.12 Kamera makro/depth `gc02m3*`: gambar terbalik 180 derajat

#### Gejala & bukti perangkat

Saat membuka mode kamera makro di perangkat (`6.18.65` v8), hasil bidikan
dan pratinjau tampil terbalik 180 derajat (atas pindah ke bawah). Log
kernel saat kamera makro aktif menunjuk ke sensor belakang `[sensor3]`, dan
`dumpsys media.camera` mencatat ketidaksesuaian orientasi pasang pada
kedua sensor GC02M3 belakang (berbeda dari `s5khm6sx` dan `gc32e1` yang
selaras):

```text
imgsensor 2-0010: [sensor3][gc02m3macro_mipi_raw][dump_perframe_info]
[03] -> orientation(wanted/setup)=(270/90 ) BACK  hasFlashUnit:1 SENSOR_DRVNAME_GC02M3MACRO_MIPI_RAW
[02] -> orientation(wanted/setup)=(270/90 ) BACK  hasFlashUnit:1 SENSOR_DRVNAME_GC02M3_MIPI_RAW
[01] -> orientation(wanted/setup)=(270/270) FRONT hasFlashUnit:0 SENSOR_DRVNAME_GC32E1_MIPI_RAW
[00] -> orientation(wanted/setup)=( 90/90 ) BACK  hasFlashUnit:1 SENSOR_DRVNAME_S5KHM6SX_MIPI_RAW
```

#### Akar masalah & perbandingan stock `imgsensor.ko`

- Pemeriksaan biner `imgsensor.ko` stock (`X6871-16.3.0.155SP20`):
  - `gc02m3macro_init_setting` dan `gc02m3_init_setting` sama-sama menulis
    register `0x0101 = 0x03` (`IMAGE_HV_MIRROR`), sedangkan tabel init
    port (`gc02m3macro_Sensor_setting.h` dan `gc02m3_Sensor_setting.h`,
    baris `373` dari donor `mt6897`) menulis `0x0101, 0x00`
    (`IMAGE_NORMAL`).
  - Konteks `init_ctx` stock kedua sensor memiliki byte `mirror` (`+0x26c`)
    `= 0x03` (`IMAGE_HV_MIRROR`), sedangkan `static_ctx.mirror` di source
    tree memakai `IMAGE_NORMAL`. Karena subdriver port memanggil
    `common_control()` (`set_mirror_flip(ctx, ctx->s_ctx.mirror)`),
    register `0x0101` juga ditimpa kembali menjadi `0x00` setiap stream
    berjalan.
  - `get_info()` stock `gc02m3macro` (`0x3b4fc`) tetap memakai
    `SensorOutputDataFormat = 3` (`SENSOR_OUTPUT_FORMAT_RAW_R`) ketika
    `0x0101 = 0x03`, sama dengan `static_ctx.sensor_output_dataformat`
    di tree.
  - Dua sensor lain sudah selaras dengan biner stock: `s5khm6sx_mipi_raw`
    memakai `IMAGE_HV_MIRROR` (`0x03` di stock) dan `gc32e1_mipi_raw`
    memakai `IMAGE_NORMAL` (`0x00` di stock).
- **Sibling terkonfirmasi:** `gc02m3_mipi_raw` (depth belakang) disalin
  langsung dari `gc02m3macro_mipi_raw` pada commit `346936e55df7` sehingga
  membawa bug identik (`0x0101=0x00`, `.mirror = IMAGE_NORMAL`).

#### Fix & status

- Vendor repo **`x6871-android17-6.18`** (`0f7a30cc7da5`) &
  **`x6871-android16-6.12`** (`78ddc2f1e6fe`, `Fixes: 346936e55df7`):
  mengubah `0x0101` dari `0x00` ke `0x03` dan `.mirror = IMAGE_HV_MIRROR`
  pada `gc02m3macro_mipi_raw` dan `gc02m3_mipi_raw`.
- **Uji live:** fix sudah diuji di perangkat dan orientasi makro/depth
  normal; status uji terkini dirawat di [`STATUS.md`](STATUS.md).

### 5.13 SuperCharge TFCP/RFC 45W gagal terdeteksi & pengisian lambat

**Gejala:** saat mengisi daya memakai charger ori Infinix 45W (TFCP/RFC),
perangkat tidak mendeteksi SuperCharge dan pengisian berlangsung sangat lambat;
ketika dikembalikan ke kernel stock, SuperCharge langsung terdeteksi normal.

**Akar masalah (audit biner `.ko` & DTBO stock X6871 `16.3.0.155SP20`):**

Empat lapisan pada rantai pengisian cepat TFCP/RFC tidak selaras dengan modul
stock X6871 sehingga negosiasi adaptor, pembacaan arus/tegangan, algoritma
PE50 RFC, dan pelaporan tipe charger gagal berurutan:

| Lapisan / Modul | Selisih vs biner stock X6871 | Dampak |
|---|---|---|
| `tc_hl7139a.ko` | Properti DTBO stock `eft_enable` pada `hl7139_master@55/master` tidak diparsing; `hl7139a_i2c_trans()` tidak menyetel `REG_1A = 0xB0`/`0xF0` (LT timer) di sekitar `REG_19 = 0xFE`/`0xFA` dan tidak menjalankan `hl7139a_eft_recover_func()` saat disable | Jalur *pass-through* I2C ke adaptor TFCP melalui charge pump HL7139A gagal |
| `tc_tfcp_ta.ko` | Tidak memanggil `charger_dev_i2c_trans("primary_dvchg", 1/0)`, CRC8 memakai seed `0xff` (stock `0x00`), buffer transaksi mentok `4` byte (memotong `mfinfo` 8 byte di `0xa2`), serta lebar/satuan register `0xa4`/`0xa8`/`0xa9`/`0xb1`/`0xb3` keliru | Seluruh baca/tulis protokol TFCP gagal saat autentikasi adaptor |
| `pca_tfcp_ta.ko` | Memakai `TRAN_PROP_USB_CTRL_TA_OFF` alih-alih `TRAN_PROP_USB_CTRL_RFC` (pergeseran enum `tran_common_prop` +1 antara donor 6.1 dan stock 6.12), tidak menjalankan alur handshake RFC + cek `"ABCDIP33"` + notifikasi `TRAN_PROP_IS_RFC_TA`, mengisi `vcap_*` bukan `vta_*`, memasang `pca_tfcp_get_measure_cap` pada `.get_cap` bukan `.get_output`, serta posisi bit status keliru | Autentikasi TFCP selalu gagal dan `tc_pep50` tidak bisa membaca output adaptor |
| `tc_pep50.ko` + `tc_charger_framework.ko` | Hanya memiliki antarmuka `PE50_PPS` (memetakan `"tfcp_adapter"` ke `PE50_NONE`), belum memiliki `tc_pe5_rfc_intf.c`, deteksi kabel e-mark, maupun `rfc_ita_stable_cnt` (`data->ita_stable_cnt` tertinggal `0`), serta `tc_get_alg_running_type()` tidak memetakan `PE50_RFC` ke `TRAN_USB_TYPE_RFC` | Algoritma PE50 RFC tidak pernah berjalan dan UI Android tidak menerima status `TRAN_USB_TYPE_RFC` (SuperCharge) |

#### Fix & status

- Device modules **`x6871-android17-6.18`** (backport **`x6871-android16-6.12`**
  belum dibangun):
  - `a61bedecd305` / `4454becdd918`: `power: supply: tc_hl7139a: add EFT recovery and LT timer gating`
  - `62fb5ba3b29e` / `d76c4ce8a332`: `power: supply: tc_tfcp_ta: align I2C protocol and registers with stock`
  - `0271ec6e5697` / `488e555cc598`: `power: supply: pca_tfcp_ta: restore RFC handshake and output ops`
  - `750173b998c9` / `e9eadd402e74`: `power: supply: tc_pep50: add PE50 RFC interface and USB type reporting`
- **Status build & uji:** dikemas pada `boot-single-6.18-lts-rama982.img` dan
  lulus `8/8` `verify-kmi-abi.py` serta `3/3` `check-private-structs.py`;
  status uji perangkat nyata dengan charger ori 45W dirawat di
  [`STATUS.md`](STATUS.md).

### 5.14 Pengisian PD/PPS adaptor 68 W terbatas ~22 W (`chg_speed` MID)

**Gejala:** adaptor Infinix PD 68 W (PDO `20 V/3,35 A` + PPS APDO, juga
mendukung TFCP) hanya mengisi ~22 W; kernel stock mengisi >30 W menurut
pengukuran watt meter eksternal.

**Akar masalah:** PE50 memilih tabel thermal multi-level berdasarkan
`chg_speed`. Default `chg_speed` adalah MID (`tc_multi_chg_para_init`),
sehingga pada `tpcb 45 °C` dipakai `tpcb_level_def_1[14]` dan
`tpcb_curlmt_1[14] = 2600`; hasilnya
`ita = ita_lmt(4600) - 2600 = 2000 mA` (~22 W). Tabel HIGH memakai
`tpcb_level_def_0[13]` dan `tpcb_curlmt_0[13] = 1000`, sehingga
`ita = 3600 mA` (~34–40 W pada 9,4–11 V).

**Verifikasi (5 Desember 2026):** menulis `1:1` ke
`/sys/devices/platform/charger/chgspeed_ctl` menaikkan daya ke ~30 W.
Jalur stock: `init.charger.rc` memetakan `persist.sys.mutilelvel.charge=1`
ke `1:1`, dan `vendor.hardware.trancharge-service` membaca
`Pump_Express;adapter_capacity` lalu menulis `chgspeed_ctl`. Default kernel
stock juga MID (pola `1,1,2,2` pada `tc_charger_probe`), jadi HIGH memang
di-set saat runtime, bukan default.

**Status:** workaround `1:1` terkonfirmasi; perbaikan permanen di jalur
stock (properti/service) belum dipasang dan belum ada perubahan kode
charging. Jalur TFCP tetap ditunda.

### 5.15 Foto post-processing intermiten hitam (`s5khm6sx_mipi_raw` & `mtk-mml`)

**Gejala:** laporan pengguna (6 Desember 2026) bahwa hasil foto setelah
*post-processing* kadang berubah hitam sepenuhnya (*intermittent*), tetapi
pada percobaan berikutnya kembali normal. Log ADB saat kejadian belum sempat
tertangkap.

**Audit terhadap biner stock SP20:** pemeriksaan biner seluruh rantai kamera
dan *post-processing* (`imgsensor.ko`, `mtk-cam-isp`, `mtk_imgsys_v4l2.ko`,
`mtk_imgsys_isp71.ko`, `mtk_imgsys_cmdq_isp71.ko`, `mtk_hcp_isp71.ko`,
`mtk_jpeg.ko`, `jpeg-driver.ko`, `mtk_aie_71.ko`, `camera_dpe_isp70.ko`,
`mtk-mml.ko`, `mali_kbase_mt6895_a16w.ko`, `apusys.ko`, `mtk_iommu.ko`,
`system_heap.ko`) memastikan tidak ada modul stock yang hilang dan seluruh
handler V4L2 6.18 bebas dereferensi `priv == NULL`. Audit disassembler
menemukan dua deviasi nyata terhadap stock:

1. **`s5khm6sx_mipi_raw` (`imgsensor.ko`, kamera utama 108 MP):**
   - `CUSTOM5` (mode 9) dan `CUSTOM6` (mode 10) tertukar, `CUSTOM7` (mode 11)
     ekstra diekspos (`sensor_mode_num = 12`, stock `11`), dan pasangan
     *seamless switch* dipetakan pada `PREVIEW <-> CUSTOM5` alih-alih
     `NORMAL_CAPTURE (mode 1) <-> CUSTOM6 (mode 10)` dengan 3x In-Sensor
     Zoom (`crop 4000,3000`, `4000x3000`) + PDAF VC (`0x0538 x 0x03E8`) di
     `CUSTOM6` serta pemisahan gain `16x` pada `CUSTOM3`/`CUSTOM6` (bitmask
     stock `0x480`) dan `64x` pada `CUSTOM5`. Selain itu, `control()` mode
     `NORMAL_CAPTURE` tidak menulis `addr_data_pair_fmc_cap_hm6` (8 u16)
     setelah `addr_data_pair_cap_hm6` seperti stock.
   - `m_r_gain` dan `m_b_gain` diinisialisasi `0` (stock `0x200` / `1x`),
     sehingga bila `SET_STREAMING_RESUME` berjalan sebelum `SET_AWB_GAIN`,
     `s5khm6sx_streaming_control_on()` menulis `0x0000` ke register AWB
     `0x0D82`/`0x0D86`.
   - `s5khm6sx_sensor_init()` sudah memilih tabel `sf_*` saat register revisi
     silikon `0x0016 != 1`, tetapi `mode_struct[]` dan FMC tetap menunjuk ke
     tabel non-`sf` saat pergantian mode dan *seamless switch*.
2. **`mtk-mml.ko` (`drivers/gpu/drm/mediatek/mml/mtk-mml-m2m-adaptor.c`):**
   - Pada `m2m_task_signal_irq()`, driver langsung membangunkan userspace
     melalui `mml_m2m_process_done()` (`v4l2_m2m_buf_done()`), sementara
     `mml_buf_invalid()` baru dijalankan secara asinkron di
     `core_hardware_done()` (`kt_work_hwdone`). Pada stock `mtk-mml.ko`,
     `m2m_task_signal_irq()` memanggil sinkronisasi cache DMA-to-CPU
     (`__dma_sync_sg_for_cpu(..., DMA_BIDIRECTIONAL)`) untuk buffer tujuan
     non-secure sebelum `mml_m2m_process_done()`.

**Fix:**

- Vendor modules **`x6871-android17-6.18`** / **`x6871-android16-6.12`**:
  - `6ed2725` / `422b53f`: `mtkcam: imgsensor: s5khm6sx: align modes, FMC, AWB, and sf tables with stock`
- Device modules **`x6871-android17-6.18`** / **`x6871-android16-6.12`**:
  - `ea5ef71e55c9` / `c6da71519460`: `media: mtk-mml: sync non-secure M2M dest buffer for CPU before done` (menyelaraskan sync cache sebelum `mml_m2m_process_done()` dan mereset `dest[0].invalid = false` agar `core_hardware_done()` tidak meng-invalidate ulang setelah buffer dikembalikan ke userspace).

**Status:** dikemas pada single-boot `boot-single-6.18-lts-rama982.img`;
status verifikasi build dan uji perangkat dirawat di [`STATUS.md`](STATUS.md).
Jika gejala foto hitam kembali muncul pada pemakaian harian, tangkap `dmesg`
dan `logcat` segera setelah kejadian untuk menelusuri tahap pipeline yang
terdampak.

## 6. Error Minor/Rendah

Hasil analisa seluruh 13 item error minor dari log boot `6.18`, source tree,
DTB/DTBO stock, dan biner `.ko` stock SP20:

| Gejala | Status & Tindakan | Catatan Akar Masalah |
|---|---|---|
| `INFO: task hf_manager:788 blocked for more than 307 seconds.` / `INFO: task mml_work1:8470 blocked for more than 307 seconds.` | **Terverifikasi PASS di device (`7d92fc24ce41`, `611ad1f`)** | Bug semantik API 6.18 (`kthread_run_worker()`): seluruh worker `[mml_work0]`, `[mtk_drm_bind]`, `[hf_manager]`, `[kbase_pm_poweroff_wait]` aktif di state `S` (`kthread_worker_fn`), `0` worker di `D`, `blocked for more than: 0` |
| `proc_dir_entry '/proc/mtk_typec' already registered` | **Terverifikasi PASS di device (`112de113630b`, `587a0a7`)** | `already registered: 0`; `/proc/mtk_typec/mux_switch/{mux,switch}` & `/proc/mtk_typec/smt_u2_cc_mode = 0` terbentuk (`tran_usb_extcon_procfs_init ret:0`) |
| `get pmic_node fail` (23x) | **Skip (paritas stock)** | `tc_pmic` mencari phandle `"pmic"`; DTBO stock `fragment@37` tidak menyertakannya dan `tc_pmic.ko` stock identik |
| `pe50_is_ta_rdy: all support sepc auth fail` (16x) | **Skip (perilaku normal)** | `PE50_INFO` normal di `tc_pe5.c` saat adaptor non-PPS / USB PC |
| `mtk_emimpu_set_apc: fail, out-of-range domain`, `[SCP] chre memory reserve fail` | **Skip (paritas stock)** | String sama ada di `emi-mpu.ko` stock; memori reserved CHRE memang `size = 0` di konfigurasi stock X6871 |
| `wait_for_md_on_complete timeout`, `mddp is not supported` | **Skip (non-fatal)** | Jalur MDDP WLAN (`mddp.c`) tidak aktif; Wi-Fi dan data seluler berjalan normal via AP |
| `GPU/FREQ ... fail to set STACK limiter: 12` | **Skip (transient)** | Limiter `12` (`LIMIT_POWERHAL` di `gpufreq_v2.c`) dipanggil sebelum GPUEB/DVFS siap saat boot |
| `mtu3 ... failed to start g1: -22` | **Skip (transient)** | `-EINVAL` pada `drivers/usb/gadget/udc/core.c` karena urutan configfs saat `init`; retry otomatis berhasil |
| `fgauged: open .../cus_save_data fail`, `nv_fail(1)` | **Skip (userspace)** | Daemon `fuelgauged` saat file kalibrasi kustom belum tersedia; pengisian baterai normal |
| `healthd: battery...Path not found` | **Skip (userspace / kosmetik)** | Health HAL mencari properti opsional yang tidak ada di DT stock |
| `WARNING: CPU ... rcu_note_context_switch`, `Workqueue: ... susfs_guard_lkm` | **Skip (modul pihak ketiga)** | Berasal dari modul root KernelSU/SUSFS, bukan source port kernel |
| `spmi-mtk ... error -EINVAL: request_irq(4294967290)` + `request event_N irq fail` | **Fixed (`efe9fd0a24e5` / `64711ac3`)** | `platform_get_irq_byname("pmif_irq")` gagal karena DTB stock tidak punya `pmif_irq`, tetapi handler tetap diminta dengan IRQ `-6`. Loop registrasi handler kini di-guard `irq >= 0`; register `irq-event-en` tetap diprogram. |
| `sysfs: cannot create duplicate filename '/class/MT_pmic_adc_cali'` | **Fixed (`c57b6faadd68` / `f2b01e7c`)** | `mt6375-gauge` sudah memiliki class/char device tersebut; `tc_gauge` kini berhenti bila power supply `mt6375-gauge` ada. Bergantung urutan probe: bila urutan berubah, WARN dapat muncul dari sisi `mt6375-gauge`. |

Build gabungan fix minor (`6.18.65-android17-6-g39d19ad1a460-rama982-4k`, 487
modul runtime, `9.843` simbol ABI) lolos **8/8** `verify-kmi-abi.py`
(`vendor_boot.img` md5 `5395e3faaf9ed636177e2a0b45e941a7`, `vendor_dlkm.img`
`540b0a7cda2cf90ed2197ee061f1be78`, `odm_dlkm.img`
`c1f97ae3fe5cf030f2b9e3e416055e58`) dan **PASS** pada uji boot langsung di
perangkat (`495` modul termuat, `already registered: 0`, `blocked for more than: 0`):

```text
[    6.744200] tran-extcon-usb extcon_usb: success creating proc file: smt_u2_cc_mode
[    6.744203] tran-extcon-usb extcon_usb: tran_usb_extcon_procfs_init ret:0
```

Dua fix lanjutan pada tabel di atas (`spmi-mtk-pmif` dan `tc_gauge`) sudah ikut
terkemas pada repack `ce7029e8c275` (`vendor_boot`
`514e4b59e6482123c23bc60f920c926b`); status verifikasi `dmesg` boot awal
pasca-fix dicatat di [`STATUS.md`](STATUS.md).

## 7. Batasan dan Catatan

- Status uji perangkat terkini (item yang sudah PASS, belum terdokumentasi
  penuh, atau di-skip) beserta MD5 build rujukan dirawat terpusat di
  [`STATUS.md`](STATUS.md).
- Dokumen ini tidak mengubah kode. Perubahan tetap harus melalui commit baru
  sesuai aturan commit di `AGENTS.md` (prefix `6.18:` di manifest; format
  kernel dengan akhiran `for 6.18` di repo kernel/vendor bila khusus 6.18).
- DT di tree tidak dipakai untuk image. `tools/repack-vendor-boot-latest.sh`
  mempertahankan `dtb` stock secara byte-identical. Jangan mengubah
  `mt6895.dts` untuk mengejar error log.
- Jangan mengubah node yang disabled di DTB/DTBO stock. Kalau sebuah fitur
  tidak ada di stock, jangan diaktifkan hanya untuk menghilangkan log.
- Analisis thermal memakai `soc_temp_lvts.ko` stock X6871
  `16.3.0.155SP20` dari dump GitLab. Source 6.12 di tree adalah hasil port,
  bukan source stock, jadi tabel sensornya tidak boleh dijadikan acuan
  perilaku stock.
- Code warning checkpatch, DOS line endings, dan MAINTAINERS di luar scope
  dokumen ini.
- `audit_lost=437` pada log awal (dan `222` AVC / `audit_lost: 21` di boot
  `6.18.65`) berarti sebagian denial SELinux mungkin tidak terlihat;
  setelah `tranhalconfig` dibereskan, audit perlu dicek ulang.
