# reepticular

A long-range [Reticulum](https://reticulum.network) node in a box. It has a built-in LoRa radio and plugs into your router. Out of the box it bridges your home network onto a kilometres-wide LoRa mesh, routes for everyone in range, and holds messages for people who are offline.

The packaging follows the same pattern as [Quark](https://github.com/autobutler-org/quark): an [Armbian](https://github.com/armbian/build) image with one extension that turns it into an appliance. Supported boards are the ODROID-M1S, C4 and N2, and the Raspberry Pi 4. Reticulum itself is installed unmodified from PyPI and pinned. This repo is the appliance around it, not a fork of the stack.

## What the box runs

| Piece | What it does |
| --- | --- |
| `rnsd` | Reticulum transport node, shared instance, config rendered from `/etc/reepticular` on every start |
| `lxmd` | LXMF propagation node, so Sideband / NomadNet / MeshChat users can store-and-forward messages |
| AutoInterface | finds other Reticulum peers on the LAN with no setup |
| TCP server `:4242` | LAN clients (Sideband, MeshChat) and other nodes connect here |
| LoRa | an RNode inside the case (USB) or up on the roof (WiFi); region presets keep it legal, airtime limits included |
| `reep` | admin CLI: `reep status`, `reep peers`, `reep lxmd`, `reep logs`, `reep rnodeconf ...` |

Firewall is default-deny with only `22/tcp`, `4242/tcp`, the AutoInterface UDP ports and mDNS open. Root is locked. The device is reachable as `reepticular.local`.

## Layout

```
image/
  build.sh                    clones a pinned armbian/build, drops in userpatches, compiles
  provision-unit.sh           per-unit password, hostname, identity scrub, label line
  userpatches/extensions/reepticular-image/
    reepticular-image.sh      the Armbian extension
    requirements.txt          pinned rns / lxmf and deps
    overlay/                  files copied into the rootfs
      etc/reepticular/        reticulum.conf, lora.conf, regions/, lxmd.conf, interfaces.d/
      etc/systemd/system/     rnsd, lxmd, firstboot units
      etc/udev/rules.d/       /dev/rnodeN symlinks for common LoRa boards
      usr/local/bin/reep
      usr/local/libexec/reepticular/render-config
ci/smoke.sh                   renders the shipped config and boots rnsd + lxmd against it
ci/render-test.sh             radio rules: regions, band edges, power and airtime caps
docs/                         hardware, licensing, resale notes
```

## Build an image

Needs a Linux host with Docker (Armbian builds inside a container) and roughly 40 GB free.

```bash
./image/build.sh odroidm1s
./image/build.sh odroidc4 RELEASE=bookworm
```

Images land in `build/armbian/output/images/`. Any `REEPTICULAR_*` variable in your environment is forwarded to the build:

| Variable | Default | |
| --- | --- | --- |
| `REEPTICULAR_HOSTNAME` | `reepticular` | |
| `REEPTICULAR_LOGIN_USER` | `reep` | password locked until provisioned |
| `REEPTICULAR_AUTHORIZED_KEYS` | | path under `image/userpatches/`, e.g. `userpatches/authorized_keys`, for dev builds |
| `REEPTICULAR_ENABLE_SSH` | `yes` | |
| `REEPTICULAR_ENABLE_PROPAGATION` | `yes` | run `lxmd` |
| `REEPTICULAR_LORA_REGION` | | bake a region into the image (single-market batches); otherwise set per unit |
| `ARMBIAN_REF` | `v26.5.1` | armbian/build tag |
| `RELEASE` | `noble` | Armbian userspace |

CI (`.github/workflows/image.yml`) builds all four boards on a `v*` tag or by hand.

## Provision a unit for sale

Every box you ship needs its own credentials and identity. Run this once per unit against the built image, then flash the result:

```bash
sudo ./image/provision-unit.sh --region us915 build/armbian/output/images/Armbian-*.img.xz units/
```

It writes `units/reepticular-<xxxx>.img` with the radio region set, appends `date,hostname,region,user,password` to `units/units.csv` (mode 600, keep it safe), and prints the label text. The password has to be changed at first login. SSH host keys, `machine-id` and the Reticulum identity are all generated on the unit's first boot, so no two boxes share them.

## LoRa

The radio is core to the box. Each unit is provisioned for the market it's sold into (`--region`), so it transmits legally from first boot. Until a region is set, the radio stays silent and the logs say why.

| Region | Preset | Limits enforced |
| --- | --- | --- |
| `us915` | 914.875 MHz, 125 kHz, SF8, 17 dBm | 902-928 MHz, 22 dBm max |
| `eu868` / `uk868` | 867.2 MHz, 125 kHz, SF8, 14 dBm | 865-868 MHz, 14 dBm, 1% duty cycle |
| `eu869` | 869.525 MHz, 125 kHz, SF8, 20 dBm | 869.40-869.65 MHz, 10% duty cycle |
| `au915` | 917 MHz, 125 kHz, SF8, 17 dBm | 915-928 MHz, 22 dBm max |

```bash
reep lora                 # settings in effect + live radio status
reep lora regions
reep lora region eu868    # switch region and restart
```

Owners can override anything in `/etc/reepticular/lora.conf`, for example `LORA_FREQUENCY` or `LORA_SPREADINGFACTOR`, to match their local mesh. Nodes only hear each other when frequency, bandwidth, SF and CR all match. Overrides are checked against the region: a frequency outside the band keeps the radio off, and TX power or airtime above the region's limit is clamped down. `ci/render-test.sh` covers these rules.

**Radio placement decides range.** A radio on a shelf indoors reaches a few hundred metres to a couple of km. The same radio on a roof or mast can reach 10+ km. The box supports both:

- **Internal:** an RNode on USB inside the case with an SMA antenna on the back. It appears as `/dev/rnode0`, and rnsd restarts on hotplug.
- **Remote:** an RNode in WiFi mode up high in a weatherproof box. Set `LORA_PORT=tcp://<rnode-ip-or-name>`. The box stays indoors on Ethernet, and rnsd reconnects to the radio on its own.

Flashing radios: `reep rnodeconf --autoinstall` on the box, or on your bench before boxing. See [docs/licensing.md](docs/licensing.md) on pre-flashing.

## Adding uplinks

Drop extra interface stanzas in `/etc/reepticular/interfaces.d/*.conf`. They are appended to the rendered config:

```
  [[Upstream Hub]]
    type = TCPClientInterface
    enabled = yes
    target_host = rns.example.org
    target_port = 4242
```

The generated `/var/lib/reticulum/rns/config` is overwritten on every start, so `/etc/reepticular` is the source of truth.

See [docs/hardware.md](docs/hardware.md) and [docs/licensing.md](docs/licensing.md) before selling anything.
