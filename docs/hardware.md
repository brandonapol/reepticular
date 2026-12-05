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

## LoRa radio (required)

Long range is the whole point, so every unit ships with a radio. Reticulum has no driver for an SPI LoRa HAT. It talks to LoRa through RNode firmware running on a small ESP32 or nRF52 board, connected over USB serial or WiFi. So the box is always compute board + RNode board.

| Option | Good for | Notes |
| --- | --- | --- |
| Heltec LoRa32 V3, LilyGO T3S3 (SX1262) | prototypes and first batches | cheap, plentiful, up to 22 dBm; check module certification before selling |
| RAK4631 WisBlock (nRF52 + SX1262) | the product | sold as a certified module family; confirm current grants |
| Any RNode with WiFi, mounted outdoors | best range | connect with `LORA_PORT=tcp://...`, power with PoE splitter or a long USB run |

Pick the **SX1262** chips (22 dBm, better receive sensitivity) over older SX127x boards.

The udev rule ships symlinks for the common USB bridges:

| USB ID | Typical boards |
| --- | --- |
| `10c4:ea60` (CP210x) | Heltec LoRa32 V2, older LilyGO |
| `1a86:55d4` (CH9102) | LilyGO T-Beam, T3S3 |
| `1a86:7523` (CH340) | assorted clones |
| `239a:8029` | RAK4631 (nRF52) |
| `303a:1001` (ESP32-S3 native USB) | Heltec V3, LilyGO T3S3 |

These are generic USB-serial chips, so a non-RNode device using the same chip also gets a `/dev/rnodeN` link. That is harmless, because the radio only comes up when `lora.conf` says so.

For a product, look first at radios built on a module that carries its own FCC/CE modular certification (the RAK4631 / RAK4630 WisBlock line is the usual candidate; confirm its current grants). See the resale notes below.

## Getting range

Antenna height and placement matter more than anything else, more than TX power or spreading factor.

- Indoor shelf with a stock stubby antenna: a few hundred metres to ~2 km.
- Attic or window with a decent 3-5 dBi antenna: several km.
- Roof or mast with clear line of sight: 10-20+ km.
- SF8 at 125 kHz is the default balance. Higher SF reaches further but cuts throughput, and on duty-cycled EU bands it eats airtime fast.
- TX power in the config is conducted power. Antenna gain adds on top for EIRP, which is the number regulators care about. A high-gain antenna can push a 22 dBm radio over a limit.

A good product line: the **indoor box** with an internal radio, plus an optional **outdoor radio kit** (a WiFi RNode in an IP65 box with an N-type antenna and PoE) that the indoor box talks to over the LAN.

## Enclosure

- Mount the RNode inside the case on a USB pigtail or a short internal cable, and bring the antenna out through an **SMA bulkhead** with a u.FL-to-SMA pigtail. Never power up a LoRa radio without an antenna attached.
- Keep the antenna away from the board's metal, and avoid metal cases or cut a window for the antenna.
- Quark's wooden cases are concept renders. Their pattern of a nice shelf object rather than a beige box is a good one to copy for a home product.

## Resale checklist

- **Unique credentials per unit:** `provision-unit.sh` handles this. The UK PSTI Act, California SB-327 and the EU RED cybersecurity rules all forbid a universal default password.
- **Radio certification:** a device you sell that transmits needs certification (FCC Part 15 in the US, RED/CE in the EU). Using a pre-certified radio module and following its integration rules is the practical path. Many hobby LoRa boards are not certified as modules.
- **Per-market region:** `provision-unit.sh --region` sets the band, power and duty cycle for the market the unit ships to. Region presets cap TX power and airtime, but antenna gain is on you: pick the antenna so preset power plus gain stays within the EIRP limit.
- **US note:** FCC Part 15 treats a single, non-hopping 125 kHz LoRa channel differently from wideband (500 kHz+) or frequency-hopping systems, and the allowed power differs a lot between those cases. Most of the hobby community runs 125 kHz without much thought. A product needs this settled properly as part of certification.
- **Power supply:** ship a certified PSU (UL/CE) and don't bundle a random one.
- Get a professional opinion on certification before selling at volume. These notes are a starting point, not legal advice.
