# Aturan Kerja X6871

Dokumen ini hanya berisi aturan umum untuk agen AI. Detail teknis, temuan,
perintah build/repack, dan status terbaru ada di `docs/`; jangan menduplikasi
detail tersebut di sini.

## Prinsip keputusan

- Utamakan keputusan pragmatis: perubahan harus memberi fungsi nyata atau
  menghilangkan akar masalah.
- Jangan membuat stub, module palsu, atau ioctl palsu hanya untuk
  menyembunyikan log. Kalau stub tidak benar-benar bekerja, skip.
- Kalau cara yang ada tidak menghasilkan apa-apa, cari cara lain yang benar
  atau catat sebagai known limitation.
- Buka kembali item yang di-skip hanya kalau ada source resmi atau regresi
  terukur.
- **Disiplin investigasi & fix:** baca dokumen atau konteks terkait secara
  utuh sebelum bertindak (jangan hanya mengandalkan cuplikan hasil
  pencarian), catat commit ID baseline lintas repo, dan verifikasi bahwa
  temuan non-trivial benar-benar nyata serta aktif di jalur X6871 sebelum
  membuat patch (*stop* jika *false positive*).
- Tulis dan verifikasi fix di sesi yang sama saat bug ditemukan bila
  memungkinkan; jika pendekatan gagal, **drop** fix tersebut dan coba cara
  lain, bukan menumpuk workaround.
- Prioritaskan temuan berbasis fakta terverifikasi dan batas dampak nyata
  (bukan spekulasi teoritis atau jalur privileged-only/dead code).

## 1. Scope dan rilis

- Fokus kerja dan build ada di **6.18** (`x6871-android17-6.18`), sementara
  baseline stabil tetap **6.12** (`x6871-android16-6.12`). Jika sebuah fix
  berlaku untuk kedua kernel, commit langsung ke kedua branch
  (`x6871-android17-6.18` dan `x6871-android16-6.12`), tetapi tidak perlu build
  **6.12** kecuali diminta.
- Status pemakaian: **6.18-lts** dipakai sebagai perangkat harian oleh
  maintainer dengan jalur utama **Single `boot.img`**
  (`tools/build-single-boot.sh`, `boot-single-6.18-lts-rama982.img`) dan
  belum punya image rilis publik; pipeline **5-image** (`vendor_boot` +
  DLKM) dipertahankan sebagai *legacy/fallback* (untuk `6.12`, GKI resmi,
  dan bringup awal kernel major berikutnya seperti `android18-7.3`).
  **6.12** pernah teruji di perangkat sebelum commit disamakan dengan 6.18
  dan belum dibangun atau diuji ulang sejak itu (status uji terkini dirawat
  terpusat di `docs/6.18/STATUS.md`).
- Jangan mencampur image antar versi kernel maupun antar generasi/set build
  KMI (**6.12 KMI 6**, **6.18 `r13` KMI 5**, dan **6.18-lts KMI 6 build GKI
  lokal**).
- README bersifat user-facing. Info 6.18 ditulis sederhana.

## 2. Sumber kebenaran

- Perilaku stock X6871 mengikuti **DTB/DTBO stock** dan **module `.ko` stock**
  dari dump firmware.
- Source 6.12 di tree adalah hasil port, bukan source stock.
- Source donor hanya referensi porting, bukan acuan perilaku stock.
- Jangan mengarang isi stock dari source tree.

## 3. Donor dan sumber eksternal

| Sumber | Link | Kegunaan |
|---|---|---|
| OPPO MT6896 modules | <https://github.com/oppo-source/android_kernel_modules_oppo_mt6896/tree/oppo/mt6896_b_16.0_reno12> | Donor driver/media 6.12 |
| OnePlus MT6895 (5.10) kernel | <https://github.com/OnePlusOSS/android_kernel_5.10_oneplus_mt6895/tree/oneplus/mt6895_v_15.0.0_ace> | Donor driver Pixelworks Iris5 (`iris_*.c/.h`, commit `2b880e61`) & referensi hook DRM v1 |
| Infinix MT6897 tarball | <https://d1wd32b69guoqm.cloudfront.net/opensource/android15_kernel_modules_and_devicetree_mt6897.tar.gz> | Donor Transsion 6.1 |
| Infinix Open Source Center | <https://opensource.dev.infinixmobility.com/> | Halaman resmi source Infinix |
| Stock X6871 GitLab | <https://gitlab.com/rama-firmware-dumps/infinix/Infinix-X6871> | DTB, DTBO, image, dan `.ko` stock |
| Stock X6871 branch | `X6871-16.3.0.155SP20(OP008PF001AZ)` | Versi referensi stock |
| OPPO PMX110 (MTK 6.18) | <https://gitlab.com/rama-firmware-dumps/oppo/PMX110> | Referensi biner `.ko` 6.18 (lihat `docs/archive/6.18/PMX110-REFERENCE.md`) |
| Base vendor_boot 6.18 (OrangeFox 16.0) | <https://github.com/transsion-custom-recovery-6-12/twrp-device_infinix_Infinix-X6871/releases/download/fox-16.0-k6.18-20261128/OrangeFox-X6871-k6.18-xos16.3.0.155.img> | Base `vendor_boot` 6.18 (DTB/bootconfig stock + OrangeFox `fox_16.0`, `permissive kernel;`) |

Langkah unduh referensi ada di [`docs/guides/BUILD.md`](docs/guides/BUILD.md#unduhan-referensi).
Jangan commit file donor, tarball, atau dump firmware ke repo.

## 4. Commit, checkpatch, dan push

- Satu commit untuk satu topik. Jangan menggabungkan beberapa bugfix.
- Pisahkan perubahan logis yang berbeda (mis. memindahkan kode vs
  memodifikasinya) agar setiap commit tetap dapat di-build (*bisectable*),
  dan hindari commit *reformatting* murni pada kode vendor legacy.
- Sertakan header `SPDX-License-Identifier` yang kompatibel `GPL-2.0-only`
  pada file baru (baris 1 untuk `.c`/`.h` dengan `/* */` pada header `.h`,
  baris 2 setelah shebang pada skrip); `MODULE_LICENSE()` bukan pengganti
  SPDX.
- **Jangan amend commit fix**, kecuali diminta pengguna. Kalau ada perbaikan,
  buat commit baru.
- Di **manifest**, fix/analisa juga harus menjadi **commit baru**, bukan amend
  (kecuali diminta pengguna).
- **Format commit repo manifest (`x6871-kernel-manifest`):**
  - Wajib berbahasa **Indonesia** (subjek dan body sekitar 72 kolom) serta
    menyertakan `Signed-off-by: Rama Bondan Prakoso <ramanarubp@gmail.com>`.
  - Gunakan prefix `6.18:` **hanya** untuk topik khusus 6.18 (dan subjek
    hanya boleh memiliki satu `6.18`). Untuk topik umum atau lintas 6.12 &
    6.18 (mis. `AGENTS.md`, `.agents/`, `tools/`, `BUILD.md`, `DEVICES.md`),
    pakai prefix topik (`docs:`, `tools:`, `manifest:`, `agents:`) tanpa `6.18:`.
- **Format commit repo kernel/vendor (`alps-kernel_device_modules`,
  `alps-vendor_mediatek_kernel_modules`):**
  - Wajib berbahasa **Inggris** (subjek dan body sekitar 72 kolom), memakai
    format commit kernel, dan `Signed-off-by: Rama Bondan Prakoso <ramanarubp@gmail.com>`.
  - **Jangan** menambahkan prefix `6.18:`. Untuk commit yang khusus 6.18,
    akhiri subjek dengan `for 6.18`.
  - Jika fix berlaku untuk kedua kernel (6.18 dan 6.12), terapkan dan commit
    langsung ke kedua branch (`x6871-android17-6.18` dan
    `x6871-android16-6.12`) tanpa akhiran `for 6.18`; tidak perlu build 6.12
    kecuali diminta.
  - **Jangan** menambahkan catatan status uji/build (seperti *compile-tested
    only*, *not tested*, *pending device test*, atau *6.12 not built*) pada
    pesan commit kedua repo modul kernel; status uji dan build cukup dicatat
    di repo manifest (`docs/6.18/STATUS.md`) serta laporan akhir.
- **Checkpatch:**
  - Sebelum push, jalankan `checkpatch` untuk setiap commit, difokuskan pada
    **commit message**, bukan code warning.
  - Warning `MAINTAINERS`, `FILE_PATH_CHANGES`, code warning checkpatch, DOS
    line endings, dan false positive ejaan kata Indonesia (mis. `modul`) di-skip.
- **Push:**
  - Langsung `git push` setelah commit dan checkpatch bersih untuk tugas
    perubahan yang diminta, kecuali perubahan masih eksperimental/belum
    diverifikasi atau pengguna meminta untuk menahan push.

## 5. Dokumentasi dan bukti

- Jangan menulis nama file log lokal (`pstoreX`, `dmesgX`, `logcatX`,
  `twrpX`) atau path lokal mesin di repo (aturan ketat pada seluruh dokumen
  aktif; arsip historis lama di `docs/archive/` bersifat *read-only* setelah
  ditutup).
- Jangan menyertakan URL unduhan sementara (seperti `gofile.io`) di repo;
  cukup catat nama artefak, MD5/commit, dan kutipan baris log.
- Bukti log harus dikutip sebagai baris log.
- Log mentah dan image uji disimpan lokal, tidak disertakan di repo.
- **Struktur wajib `docs/`:**
  - Hanya `docs/README.md` yang boleh berada di root `docs/`; **jangan**
    menaruh file dokumen baru langsung di root `docs/`.
  - `docs/guides/` — panduan operasional hidup (build, repack, flash,
    SELinux).
  - `docs/hardware/` — pemetaan hardware dan DT/DTBO stock lintas versi.
  - `docs/<versi>/` — status (`STATUS.md`), tracker temuan/prioritas
    (`TRACKER.md`), dan referensi teknis aktif per versi kernel (mis.
    `docs/6.18/`, `docs/7.3/`).
  - `docs/archive/<versi>/` — arsip historis *read-only setelah ditutup*
    (rencana awal, riwayat rilis lama, log bringup yang sudah ditutup; tidak
    diaudit/diubah rutin dan hanya ditambah saat mengarsipkan fase baru yang
    sudah selesai).
- **Disiplin penambahan & pembaruan dokumen:**
  - Satu topik = satu file; jangan membuat file catatan ad-hoc campur aduk.
  - Temuan baru, prioritas fix, dan known limitation 6.18 dicatat di
    `docs/6.18/TRACKER.md`; kronologi bringup yang sudah selesai dipindahkan
    ke `docs/archive/6.18/BRINGUP-LOG.md`.
  - **Sumber tunggal status uji (`docs/6.18/STATUS.md`):** seluruh status uji
    perangkat terkini, daftar item belum terverifikasi penuh, dan MD5 build
    terbaru hanya dicatat di `docs/6.18/STATUS.md` (ditambah `README.md`
    hanya bila status rilis atau peringatan pengguna tingkat atas berubah);
    dokumen lain (`TRACKER.md`, `COMMIT-AUDIT.md`, `BUILD.md`,
    `FLASH-AND-TEST.md`) merujuk ke `STATUS.md` tanpa menduplikasi status uji.
  - Analisa, hasil build, dan status uji dicatat sebagai commit baru, bukan
    amend.
  - Setiap menambah, memindahkan, atau menghapus dokumen di `docs/`, wajib
    memperbarui `docs/README.md` (serta `README.md` dan `AGENTS.md` bila
    relevan) dan memastikan tidak ada broken link relatif.
  - **Keterbacaan ganda (manusia & agen):** dokumen aktif harus mudah
    dipindai pembaca manusia, bukan sekadar dump catatan/handoff untuk LLM.
    Taruh ringkasan/status terkini atau langkah operasional di atas, pecah
    data padat (MD5, daftar status, matriks) menjadi tabel ringkas, dan
    hindari *blockquote*/paragraf raksasa maupun jargon internal tanpa
    konteks, sambil tetap mempertahankan bukti teknis (commit hash, MD5,
    dan kutipan baris log).

## 6. Build, GKI, DTB/DTBO, dan image

- **Jangan pakai `/tmp`** — gunakan `~/tmp` / `$TMPDIR`.
- **Build hanya target X6871:** seluruh build, repack, dan validasi memakai
  allowlist `kernel_device_modules-<KVER>/kernel/kleaf/x6871_modules.bzl`.
  Baseline MTK generik (`mtk-base-latest`, `OVERLAYS=""`, atau `PLATFORM`
  SoC lain) tidak lagi dibangun, diuji, atau didukung; hasilnya bukan bagian
  rilis dan tidak dipakai menilai regresi X6871.
- **Tree GKI (`kernel-6.12` / `common`) tidak boleh diedit** untuk adaptasi
  modul atau KMI (pengecualian sementara hanya satu patch SHA-gated pada
  tree `common/` utama profil `6.18-lts` lewat `setup.sh`:
  `patches/common-6.18-selinux-firmware-load-compat.patch`; dua patch
  single-boot `patches/common-6.18-single-boot-initramfs-last.patch` dan
  `patches/common-6.18-single-boot-modload.patch` hanya diterapkan di
  worktree terisolasi oleh `tools/build-single-boot.sh`).
- **Urutan commit vs repack final:** setelah compile-test lulus dan fix
  siap dipaketkan, commit perubahan di repo modul terlebih dulu sebelum
  menjalankan repack final (`tools/build-single-boot.sh`) agar `.buildinfo`
  mencatat commit hash final (`kernel_dirty_files=0`) yang cocok dengan
  `docs/6.18/STATUS.md`.
- **Wajib lulus 8/8 `tools/verify-kmi-abi.py`** sebelum uji/rilis
  (`--single-boot-dir` untuk jalur utama single `boot.img`, atau
  `--vb-dir`/`--vd-dir`/`--od-dir` untuk 5-image legacy); jangan
  memasukkan modul GKI terproteksi (`CONFIG_MODULE_SIG_PROTECT`) ke
  `vendor_boot`, `vendor_dlkm`, atau `odm_dlkm` (pada single-boot, modul
  GKI terproteksi wajib tetap membawa trailer tanda tangan PKCS#7 Kleaf).
- **Kompatibilitas modul OOT di GKI ditentukan oleh generasi KMI dan
  kecocokan simbol/CRC (`modversions`), bukan exact `vermagic`:** modul OOT
  (`vendor_boot`, `vendor_dlkm`, `odm_dlkm`) dengan `vermagic` berbeda
  tetap dapat dimuat dan boot selama generasi KMI dan simbol/CRC-nya cocok.
  Yang wajib satu set build adalah `boot` + `system_dlkm` pada build GKI
  lokal (ephemeral signing key), sedangkan cek `vermagic` di
  `verify-kmi-abi.py` secara default memvalidasi generasi KMI, page-size, dan
  flag `vermagic` (gunakan `--strict-vermagic` untuk memaksa kecocokan
  string `vermagic` persis satu set build).
- **Hard rule DTB/DTBO:** semua `dtb` dan `dtbo.img` yang dipakai di vendor
  berasal dari stock. Jangan berasumsi ada DTBO kustom dan jangan mengubah
  `dtbo.img` stock.
- DT di tree tidak pernah dipakai untuk membuat image; tree hanya untuk build
  modul.
- Repack `vendor_boot` harus mempertahankan `dtb` dan `bootconfig`
  byte-identical dengan stock/base packer, serta mempertahankan
  `vendor_ramdisk01` dari base recovery (OrangeFox/TWRP).
- Node yang disabled di stock tetap disabled.
- Jangan menambah node, thermal zone, GCE event, atau channel CMDQ yang tidak
  ada di stock.
- Fix driver/HAL, bukan DT.

## 7. Porting ke versi kernel baru

Aturan pencegahan *blocker* lintas versi major Android/Linux:

- **Jangan menyalin header dari `common`/GKI ke repo OOT** selama header
  tersebut masih ada di tree `common`. Ekspos lewat daftar header tidak aman
  Kleaf (`kernel/kleaf/ack_headers.bzl`) dan tambahkan include path
  (`-I$(srctree)/...`) hanya pada target yang membutuhkan.
- **Jaga `ack_headers.bzl` tetap minimal:** hanya daftarkan header privat
  `common` yang benar-benar di-`#include` modul OOT aktif; jangan memasukkan
  header subsistem/GPU yang tidak dipakai.
- **Nonaktifkan fitur hardware yang tidak ada di X6871** daripada menambal
  atau menyalin struct/header internalnya (verifikasi terhadap DT/modul
  stock dan referensi biner kernel target; contoh: menonaktifkan
  `CONFIG_DEVICE_MODULES_ARM_SMMU_V3` daripada menyalin header page-table).
- **Jangan mendefinisikan ulang struct privat internal kernel** dari file
  `.c` `common`. Bila salinan struct privat memang sudah ada di driver aktif
  (mis. `struct vb2_dc_buf`), wajib diverifikasi paritas layout-nya pada
  setiap kenaikan versi kernel.
- **Jangan menambah *compat shim* mati (*dead code*)** pada cabang
  `#ifdef`/`#else` yang tidak aktif (mis. macro `FB_EVENT_BLANK` saat
  `CONFIG_FB` mati); pastikan dulu jalur kode tersebut benar-benar
  dikompilasi dan dipakai X6871 sebelum mem-patch.
- **Wajib jalankan audit statis saat naik versi kernel major** sebelum uji
  boot: `tools/check-private-structs.py`, `tools/scan-cfi-tracepoints.py`,
  audit perubahan semantik API yang tidak tertangkap compiler (diff
  `static inline`/macro di `common`), dan `tools/verify-kmi-abi.py` (8/8).
- **Jaga isolasi modul hook/opsional dan ABI userspace:** modul opsional
  yang bergantung berat pada vendor hook internal (scheduler/binder/MM)
  harus tetap dapat di-drop bersih bila hook-nya dihapus di GKI baru;
  driver yang terikat ABI userspace vendor stock (seperti GPU Mali) harus
  mempertahankan ioctl ABI-nya dan menonaktifkan fitur MM opsional yang
  bentrok bila diperlukan.
- **Standar kualitas kode C OOT:** perubahan tidak boleh menambah
  *compiler warning* baru (perbaiki akar penyebab, jangan dibungkam dengan
  hack), tidak boleh menambah `BUG()`/`BUG_ON()` baru (gunakan
  `WARN_ON_ONCE()` dengan recovery, atau `pr_warn_once()` untuk jalur yang
  dapat dipicu userspace, serta `BUILD_BUG_ON()` untuk asersi compile-time),
  dan mengutamakan `IS_ENABLED()`/`__maybe_unused` daripada `#ifdef` acak.
- **Audit jalur error & konkurensi:** periksa jalur cleanup `goto` agar
  bebas *one-err bug* (pisahkan label deskriptif), bedakan locking vs
  refcounting pada objek lintas thread, dan beri komentar singkat untuk
  *memory barrier*, aturan lock, atau kode non-intuitif.

## 8. Branch dan backup

- Repo modul resmi: `alps-kernel_device_modules` dan
  `alps-vendor_mediatek_kernel_modules`.
- Default branch repo kernel/vendor: `x6871-android17-6.18`; baseline stabil:
  `x6871-android16-6.12`.
- History lama dipertahankan di branch `backup/*`.
- Repo publik harus bersih dari rujukan log lokal dan path lokal mesin, dan
  dokumentasi 6.18 harus akurat.

## 9. Testing dan artefak

- Uji atau langkah verifikasi yang **belum** dilakukan (mis.
  *compile-tested only*, belum uji boot di perangkat, atau 6.12 belum
  di-build) wajib dinyatakan secara eksplisit pada laporan akhir dan
  dokumen terkait.
- Jangan commit log, image, atau artefak uji ke repo.
- Perintah build, repack, flash, dan verifikasi ada di `docs/`:
  - `docs/README.md` — peta/indeks dokumentasi
  - `docs/6.18/STATUS.md` — sumber tunggal status uji terkini, MD5 build rujukan, checklist item terbuka, dan perintah kerja 6.18
  - `docs/6.18/TRACKER.md` — analisis akar masalah, bukti log, commit fix, dan *known limitation* 6.18
  - `docs/6.18/COMMIT-AUDIT.md` — audit statis commit modul OOT (`P0`–`P3`; P3 ditutup)
  - `docs/6.18/API-AUDIT.md` — audit perubahan semantik API 6.13–6.18 & scan KCFI
  - `docs/6.18/SENSORHUB-RE.md` — hasil analisis RE `sensorhub` Transsion (`mediatek,tran_sensor`) & kelayakan porting X6871
  - `docs/6.18/IRIS-RE.md` — hasil analisis RE Pixelworks Iris5 (`X5 Turbo`, `0x6935`) & rencana porting bertahap X6871
  - `docs/6.18/SINGLE-BOOT-PLAN.md` — arsitektur & panduan profil utama single `boot.img` (`initramfs_last`, loader 2-fase in-kernel)
  - `docs/7.3/PORTING-ANALYSIS.md` — analisa statis awal migrasi `6.18-lts` → `common-android18-7.3` (pra-KMI-freeze, untuk persiapan 2027)
  - `docs/archive/6.18/SENSORHUB-PLAN.md` — arsip rencana & catatan penerapan SensorHub Transsion (fase selesai; status uji di `docs/6.18/STATUS.md`)
  - `docs/guides/BUILD.md` — build, repack, konfigurasi, troubleshooting
  - `docs/guides/FLASH-AND-TEST.md` — flash, rollback, dan checklist uji
  - `docs/guides/SELINUX-6.18.md` — patch SELinux `firmware_load` untuk boot 6.18
  - `docs/hardware/DEVICES.md` & `docs/hardware/DEVICES-OVERLAY.md` — pemetaan hardware dan overlay modul X6871
- Skill agen tersedia di `.agents/skills/` (diadaptasi dari `sashal/linux.git` branch `agents`, `GPL-2.0-only`):
  - `find-siblings` — melacak bug serupa pada driver/modul OOT lain
  - `find-fixes` — menentukan dan memverifikasi tag `Fixes:` pada history OOT
  - `commit-message` — menyusun/meninjau pesan commit sesuai aturan repo ini

## 10. Checklist agen

- [ ] Build difokuskan ke 6.18-lts; jika fix berlaku untuk kedua kernel, sudah di-commit ke branch 6.18 dan 6.12 tanpa perlu build 6.12. Status 6.12 yang belum diuji ulang dinyatakan di laporan.
- [ ] Perubahan hanya pada topik yang diminta.
- [ ] GKI (`common`/`kernel-6.12`) tidak diedit (kecuali patch SHA-gated `6.18-lts` via `setup.sh`).
- [ ] DTB/DTBO stock tidak diubah dan tidak menambah node/zone/event di luar stock.
- [ ] Jika melakukan build/repack, `tools/verify-kmi-abi.py` lulus 8/8.
- [ ] Porting/perubahan modul tidak menyalin header `common`, tidak menambah salinan struct privat atau *compat shim* mati, dan lulus `tools/check-private-structs.py` (serta `tools/scan-cfi-tracepoints.py` saat naik versi kernel major).
- [ ] Perubahan C OOT tidak menambah compiler warning baru maupun `BUG()`/`BUG_ON()` baru, dan file baru memiliki header SPDX.
- [ ] Commit baru, bukan amend (kecuali diminta pengguna), untuk fix/analisa.
- [ ] Bahasa, prefix/akhiran commit, dan `Signed-off-by` sesuai aturan.
- [ ] Checkpatch commit message bersih (0 error).
- [ ] Dokumentasi memakai kutipan log, tanpa nama file log lokal, path lokal mesin, maupun URL temporer.
- [ ] Dokumentasi aktif mudah dipindai pembaca manusia (status terkini/langkah utama jelas di atas, tanpa jargon internal tanpa konteks).
- [ ] Struktur `docs/` rapi sesuai aturan dan `docs/README.md` terbarui bila file berubah.
- [ ] Testing atau verifikasi yang belum dilakukan dinyatakan secara eksplisit di laporan akhir dan dokumen.
