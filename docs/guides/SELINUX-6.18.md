# Patch SELinux `firmware_load` untuk Kernel 6.18

Diperbarui: 2026-11-30

Ada dua jalur yang bisa dipakai:

- **Profil `6.18-lts` build lokal (repo ini):** `setup.sh` sudah memasang patch
  kompatibilitas kernel. Untuk system Android 16 yang belum diubah, patch ini
  membuat firmware dibaca seperti perilaku kernel 6.12 saat policy belum
  mendefinisikan `firmware_load`. Tidak perlu mengubah `system.img` atau
  `vendor.img`.
- **Kernel 6.18 lain, atau jika policy ingin diperbaiki di userspace:** pasang
  patch policy di bawah. Ini adalah perbaikan yang paling tepat karena tetap
  mempertahankan pemeriksaan SELinux.

Patch kernel tersebut hanya diterapkan oleh `setup.sh` pada pin profil
`6.18-lts`; profil 6.18 lain tidak menerimanya. Patch melewati pemeriksaan
SELinux `firmware_load` untuk pembacaan firmware kernel, termasuk fallback
loader. Ini meniru perilaku kernel 6.12 dan tetap berlaku walaupun policy
mendefinisikan permission tersebut tetapi menolaknya. Status uji boot patch
kernel dicatat di [STATUS.md](../6.18/STATUS.md).

Panduan policy ini hanya membahas perubahan policy. Repo ini tidak menyediakan
tooling untuk membangun, mem-pack, atau menandatangani ulang `system.img` dan
`vendor.img`; langkah tersebut harus memakai tooling ROM yang sesuai. Jangan
menaruh file CIL ini di partisi `boot` atau `vendor_boot`.

String `permissive kernel;` pada base recovery OrangeFox hanya berlaku untuk
TWRP. Itu bukan pengganti patch policy untuk Android.

## Kenapa perlu patch

Kernel 6.18 memeriksa izin `READING_FIRMWARE` saat membaca firmware. Kernel 6.12 tidak melakukan ini. Policy Android 16 pada X6871 belum punya izin `firmware_load`, sehingga firmware yang dibaca dari domain `kernel` ditolak.

Gejala tanpa patch:

```text
loading /vendor/firmware/conninfra.cfg failed with error -13
avc: denied { firmware_load } ... scontext=u:r:kernel:s0 tcontext=u:object_r:connsys_vendor_file:s0
loading /vendor/firmware/mali_csffw.bin failed with error -13
loading /vendor/firmware/haptic_ram.bin failed with error -13
[MTK-WIFI] WIFI_write_on[E]: WMT turn on WIFI fail!
```

Akibatnya:

- **GPU (Mali):** firmware gagal dimuat, SurfaceFlinger crash berulang, zygote restart terus, lalu `hang_detect` me-reboot perangkat.
- **WiFi dan Bluetooth:** `conninfra.cfg` tidak terbaca, sehingga `conninfra` tidak bisa menyala.

## Patch kernel untuk profil `6.18-lts`

File patch ada di
[`patches/common-6.18-selinux-firmware-load-compat.patch`](../../patches/common-6.18-selinux-firmware-load-compat.patch).
`setup.sh` menerapkannya dengan `git am` hanya saat `kernel/common` berada di
pin `6.18-lts`:

```bash
cd "$HOME/x6871-6.18/ws"
KVER=6.18 "$HOME/x6871-kernel-manifest/setup.sh"
git -C common log --oneline -2
```

Yang dilakukan patch:

| File | Perubahan |
|---|---|
| `security/selinux/hooks.c` | Pemeriksaan `firmware_load` dilewati untuk pembacaan firmware kernel dan fallback loader, seperti perilaku 6.12. |
| `security/selinux/ss/services.c` | Helper untuk membedakan permission yang tidak dikenal dari permission yang ada tetapi ditolak policy. |
| `security/selinux/include/security.h` | Deklarasi helper tersebut. |

Artinya firmware yang dibaca kernel tidak lagi dihalangi oleh permission
`firmware_load`, baik policy belum mendefinisikannya maupun mendefinisikannya
tetapi tidak memberi allow. Patch ini hanya mengubah image kernel
(`boot-lz4.img`); tidak ada perubahan pada partisi sistem atau vendor.

**Catatan keamanan:** pada system Android 16 lama, firmware yang dibaca kernel
tidak lagi diisolasi oleh permission `firmware_load`. Ini adalah kompromi
kompatibilitas untuk kernel 6.18 di atas policy lama. Jika Anda membangun
ulang system/vendor image, gunakan patch policy di bawah dan jangan andalkan
patch kernel ini.

## Isi patch policy

File patch policy ada di [`patches/selinux-x6871-6.18.patch`](../../patches/selinux-x6871-6.18.patch):

| File | Perubahan |
|---|---|
| `plat_sepolicy.cil` | Menambah `firmware_load` ke kelas `system`. |
| `vendor_sepolicy.cil` | Mengizinkan domain `kernel` membaca `same_process_hal_file`, `vendor_file`, dan `connsys_vendor_file` dengan izin `firmware_load`. |
| `vendor_file_contexts` | Memberi label `/odm/firmware/haptic_ram.bin` sebagai `same_process_hal_file`, sama seperti `mali_csffw.bin`. |

Jika Anda sudah memasang versi lama patch (hanya mengizinkan `same_process_hal_file` dan `vendor_file`), tambahkan izin `connsys_vendor_file` dengan patch inkremental:

```bash
cd "/path/ke/selinux-x6871"
patch -p1 < "$HOME/x6871-kernel-manifest/patches/selinux-x6871-6.18-connsys.patch"
```

## Cara memasang

Ambil file dari image stock hasil ekstrak:

- `plat_sepolicy.cil` dari `system.img`: `system/system/etc/selinux/`
- `vendor_sepolicy.cil` dan `vendor_file_contexts` dari `vendor.img`: `vendor/etc/selinux/`

```bash
SYSTEM_EXTRACT="/path/ke/extract-system"
VENDOR_EXTRACT="/path/ke/extract-vendor"
mkdir -p selinux-x6871 && cd selinux-x6871
cp "$SYSTEM_EXTRACT/system/system/etc/selinux/plat_sepolicy.cil" .
cp "$VENDOR_EXTRACT/vendor/etc/selinux/vendor_sepolicy.cil" .
cp "$VENDOR_EXTRACT/vendor/etc/selinux/vendor_file_contexts" .
patch -p1 < "$HOME/x6871-kernel-manifest/patches/selinux-x6871-6.18.patch"
```

Verifikasi hasil patch sebelum memakai file:

```bash
grep -c 'firmware_load' plat_sepolicy.cil vendor_sepolicy.cil
grep -n 'haptic_ram.bin' vendor_file_contexts
```

Harapannya `plat_sepolicy.cil` berisi 1 kecocokan, `vendor_sepolicy.cil` 3 kecocokan, dan `vendor_file_contexts` memuat label `haptic_ram.bin`.

Kembalikan ketiga file ke lokasinya, lalu bangun ulang `system.img` dan
`vendor.img`. Pastikan build menghasilkan `precompiled_sepolicy` baru di
partisi terkait; jika file precompiled lama masih dipakai, perubahan CIL tidak
akan aktif. Jangan memakai `enforce=0` global sebagai pengganti patch policy.

### File mana yang di-patch

| Kondisi | File yang di-patch |
|---|---|
| System stock X6871 (Android 16) | `plat_sepolicy.cil`, `vendor_sepolicy.cil`, dan `vendor_file_contexts` |
| System Android 17 (sudah punya `firmware_load`) | Hanya bagian vendor. **Jangan** pakai patch `plat_sepolicy.cil`. |
| Partisi ODM (bukan `odm_dlkm`) | Jika ada `odm/etc/selinux/precompiled_sepolicy`, perubahan CIL saja tidak cukup sampai precompiled policy dibangun ulang. `odm_dlkm` adalah partisi modul kernel, bukan tempat policy SELinux. |

Untuk Android 17 yang policy platform-nya sudah punya `firmware_load`, terapkan
hanya bagian vendor dari direktori kerja yang sama:

```bash
git apply --include='*vendor_*' \
  "$HOME/x6871-kernel-manifest/patches/selinux-x6871-6.18.patch"
```

Pada system stock Android 16, jika `plat_sepolicy.cil` tidak di-patch, `secilc` gagal saat boot:

```text
Failed to resolve permission firmware_load
Failed to resolve allow statement at vendor_sepolicy.cil
```

Pesan ini sudah diuji dengan `secilc` 3.5.

## Cara cek setelah boot

```bash
dmesg | grep -E 'mali_csffw|haptic_ram|conninfra\.cfg|avc.*firmware_load|WMT turn on|BT turn on'
```

Hasil yang benar:

- Tidak ada lagi `failed with error -13` untuk ketiga firmware.
- SurfaceFlinger dan zygote tidak crash berulang.
- `conninfra` menyala, dan WiFi serta Bluetooth bisa dinyalakan.

## Status uji

| Tanggal | Build | Hasil |
|---|---|---|
| 2026-12-01 | `6.18.65-android17-6-g15b092a2c7fb-rama982-4k` dengan bypass penuh `firmware_load` | **Boot normal di device** tanpa patch policy `system`/`vendor` (laporan pengguna) |
| 2026-11-30 | `6.18-lts` pin `c22205f6c5bc` + versi awal `common-6.18-selinux-firmware-load-compat.patch` | Build PASS, tetapi gagal boot karena `mali_csffw.bin`/`haptic_ram.bin` masih `-13` saat policy mendefinisikan permission tetapi menolaknya |
| 2026-11-23 | Boot 6.18 dengan `vendor_boot-6.18-test12-twrpfix.img` | Boot lulus setelah patch SELinux (plat dan vendor) |
| 2026-11-23 | Vendor dengan `vendor_sepolicy.cil` (md5 `5b0827a140e928900a4b91006fba301d`) | WiFi dan Bluetooth lulus (dikonfirmasi pengguna) |
| 2026-11-25 | `6.18.65-android17-6-g39d19ad1a460-rama982-4k` | Tidak ada kegagalan `firmware_load`. Masalah AVC `tranhalconfig` adalah isu terpisah, lihat [tracker §5.5](../6.18/TRACKER.md#55-tranhalconfig--userspacesepolicy). |

Status tabel ini khusus firmware/SELinux. Status kernel dan komposisi image terbaru ada di [STATUS.md](../6.18/STATUS.md).

Touch dan vibrator di TWRP tidak memakai patch ini. Keduanya diperbaiki lewat policy TWRP di `vendor_boot`. Lihat [catatan bringup](../archive/6.18/BRINGUP-LOG.md#twrp-touch--vibrator-test12).
