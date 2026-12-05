# Hardware

## Compute board

Reticulum and lxmd are light: a busy transport node uses a few hundred MB of RAM and almost no CPU. What actually matters for a product is supply, storage reliability and a decent enclosure.

| Board | Why | Watch out for |
| --- | --- | --- |
| **ODROID-M1S** (RK3566) | one of Quark's targets, onboard eMMC (no SD card to wear out), small, cheap, has an official case | community-maintained board in Armbian (`.csc`) |
| **ODROID-C4** (S905X3) | mature Armbian support, well-known, cheap | SD or eMMC module, so add an eMMC for units you sell |
| **ODROID-N2/N2+** | fastest of the lot | overkill for this, and bigger |
| **Raspberry Pi 4** | easiest to source, everyone knows it | SD card wear; prefer a CM4 with eMMC for resale |

Recommended default: **ODROID-M1S with onboard eMMC**. Build with `./image/build.sh odroidm1s`, then flash to eMMC over USB (the M1S exposes its eMMC as USB mass storage in UMS mode).

Other boards Armbian supports that would also work and that you could resell: Radxa E20C/E25 (router-style, dual NIC), NanoPi R3S/R5C. Any `BOARD=` Armbian supports builds unchanged.

## LoRa radio

Reticulum talks to LoRa through RNode firmware on a cheap ESP32 or nRF52 board over USB serial. The udev rule ships symlinks for the common USB bridges:

| USB ID | Typical boards |
| --- | --- |
| `10c4:ea60` (CP210x) | Heltec LoRa32 V2, older LilyGO |
| `1a86:55d4` (CH9102) | LilyGO T-Beam, T3S3 |
| `1a86:7523` (CH340) | assorted clones |
| `239a:8029` | RAK4631 (nRF52) |
| `303a:1001` (ESP32-S3 native USB) | Heltec V3, LilyGO T3S3 |

These are generic USB-serial chips, so a non-RNode device using the same chip also gets a `/dev/rnodeN` link. That is harmless, because the radio only comes up when `lora.conf` says so.

For a product, look first at radios built on a module that carries its own FCC/CE modular certification (the RAK4631 / RAK4630 WisBlock line is the usual candidate; confirm its current grants). See the resale notes below.

## Enclosure

- Mount the RNode inside the case on a USB pigtail or a short internal cable, and bring the antenna out through an **SMA bulkhead** with a u.FL-to-SMA pigtail. Never power up a LoRa radio without an antenna attached.
- Keep the antenna away from the board's metal, and avoid metal cases or cut a window for the antenna.
- Quark's wooden cases are concept renders. Their pattern of a nice shelf object rather than a beige box is a good one to copy for a home product.

## Resale checklist

- **Unique credentials per unit:** `provision-unit.sh` handles this. The UK PSTI Act, California SB-327 and the EU RED cybersecurity rules all forbid a universal default password.
- **Radio certification:** a device you sell that transmits needs certification (FCC Part 15 in the US, RED/CE in the EU). Using a pre-certified radio module and following its integration rules is the practical path. Many hobby LoRa boards are not certified as modules.
- **No default frequency:** already the case. The end user sets the legal frequency for their region.
- **Power supply:** ship a certified PSU (UL/CE) and don't bundle a random one.
- Get a professional opinion on certification before selling at volume. These notes are a starting point, not legal advice.
