# Patch SELinux `firmware_load` untuk Kernel 6.18

Diperbarui: 2026-11-26

**Untuk boot ke sistem Android dengan kernel 6.18, patch SELinux ini wajib dipasang.** Patch ini tidak mengubah kernel. Tanpa patch, WiFi, Bluetooth, dan GPU tidak berfungsi, dan sistem bisa reboot berulang.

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

## Isi patch

File patch ada di [`patches/selinux-x6871-6.18.patch`](../../patches/selinux-x6871-6.18.patch):

| File | Perubahan |
|---|---|
| `plat_sepolicy.cil` | Menambah `firmware_load` ke kelas `system`. |
| `vendor_sepolicy.cil` | Mengizinkan domain `kernel` membaca `same_process_hal_file`, `vendor_file`, dan `connsys_vendor_file` dengan izin `firmware_load`. |
| `vendor_file_contexts` | Memberi label `/odm/firmware/haptic_ram.bin` sebagai `same_process_hal_file`, sama seperti `mali_csffw.bin`. |

Jika Anda sudah memasang versi lama patch (hanya mengizinkan `same_process_hal_file` dan `vendor_file`), tambahkan izin `connsys_vendor_file` dengan patch inkremental:

```bash
cd <dir-berisi-vendor_sepolicy.cil-hasil-patch>
patch -p1 < "$HOME/x6871-kernel-manifest/patches/selinux-x6871-6.18-connsys.patch"
```

## Cara memasang

Ambil file dari image stock hasil ekstrak:

- `plat_sepolicy.cil` dari `system.img`: `system/system/etc/selinux/`
- `vendor_sepolicy.cil` dan `vendor_file_contexts` dari `vendor.img`: `vendor/etc/selinux/`

```bash
mkdir -p selinux-x6871 && cd selinux-x6871
cp <extract-system>/system/system/etc/selinux/plat_sepolicy.cil .
cp <extract-vendor>/vendor/etc/selinux/vendor_sepolicy.cil .
cp <extract-vendor>/vendor/etc/selinux/vendor_file_contexts .
patch -p1 < "$HOME/x6871-kernel-manifest/patches/selinux-x6871-6.18.patch"
```

Kembalikan ketiga file ke lokasinya, lalu bangun ulang `system.img` dan `vendor.img`.

### File mana yang di-patch

| Kondisi | File yang di-patch |
|---|---|
| System stock X6871 (Android 16) | `plat_sepolicy.cil`, `vendor_sepolicy.cil`, dan `vendor_file_contexts` |
| System Android 17 (sudah punya `firmware_load`) | Hanya bagian vendor. **Jangan** pakai patch `plat_sepolicy.cil`. |
| ODM (`odm_dlkm`) | Jika ada `odm/etc/selinux/precompiled_sepolicy`, CIL diabaikan. Hapus atau ganti nama file tersebut hanya jika memang ingin policy dikompilasi dari CIL. |

Jika `plat_sepolicy.cil` tidak di-patch, `secilc` gagal saat boot:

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
| Tanggal tidak tercatat | Boot 6.18 dengan `vendor_boot-6.18-test12-twrpfix.img` | Boot lulus setelah patch SELinux (plat dan vendor) |
| 2026-11-23 | Vendor dengan `vendor_sepolicy.cil` (md5 `5b0827a140e928900a4b91006fba301d`) | WiFi dan Bluetooth lulus (dikonfirmasi pengguna) |
| 2026-11-25 | `6.18.65-android17-6-g39d19ad1a460-rama982-4k` | Tidak ada kegagalan `firmware_load`. Masalah AVC `tranhalconfig` adalah isu terpisah, lihat [tracker §5.5](../6.18/TRACKER.md#55-tranhalconfig--userspacesepolicy). |

Touch dan vibrator di TWRP tidak memakai patch ini. Keduanya diperbaiki lewat policy TWRP di `vendor_boot`. Lihat [catatan bringup](../archive/6.18/BRINGUP-LOG.md#twrp-touch--vibrator-test12).
