# reepticular

A plug-in [Reticulum](https://reticulum.network) node in a box. Plug it into your router (and optionally a LoRa radio), and it becomes a Reticulum transport node plus an LXMF propagation node for your home or neighbourhood mesh.

The packaging follows the same pattern as [Quark](https://github.com/autobutler-org/quark): an [Armbian](https://github.com/armbian/build) image with one extension that turns it into an appliance. Supported boards are the ODROID-M1S, C4 and N2, and the Raspberry Pi 4. Reticulum itself is installed unmodified from PyPI and pinned. This repo is the appliance around it, not a fork of the stack.

## What the box runs

| Piece | What it does |
| --- | --- |
| `rnsd` | Reticulum transport node, shared instance, config rendered from `/etc/reepticular` on every start |
| `lxmd` | LXMF propagation node, so Sideband / NomadNet / MeshChat users can store-and-forward messages |
| AutoInterface | finds other Reticulum peers on the LAN with no setup |
| TCP server `:4242` | LAN clients (Sideband, MeshChat) and other nodes connect here |
| LoRa (optional) | any USB RNode; enabled once you set a legal frequency in `/etc/reepticular/lora.conf` |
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
      etc/reepticular/        reticulum.conf, lora.conf, lxmd.conf, interfaces.d/
      etc/systemd/system/     rnsd, lxmd, firstboot units
      etc/udev/rules.d/       /dev/rnodeN symlinks for common LoRa boards
      usr/local/bin/reep
      usr/local/libexec/reepticular/render-config
ci/smoke.sh                   renders the shipped config and boots rnsd + lxmd against it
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
| `ARMBIAN_REF` | `v26.5.1` | armbian/build tag |
| `RELEASE` | `noble` | Armbian userspace |

CI (`.github/workflows/image.yml`) builds all four boards on a `v*` tag or by hand.

## Provision a unit for sale

Every box you ship needs its own credentials and identity. Run this once per unit against the built image, then flash the result:

```bash
sudo ./image/provision-unit.sh build/armbian/output/images/Armbian-*.img.xz units/
```

It writes `units/reepticular-<xxxx>.img`, appends `date,hostname,user,password` to `units/units.csv` (mode 600, keep it safe), and prints the label text. The password has to be changed at first login. SSH host keys, `machine-id` and the Reticulum identity are all generated on the unit's first boot, so no two boxes share them.

## Turning on LoRa

1. Flash an RNode-compatible board: `reep rnodeconf --autoinstall`.
2. Plug it in. It shows up as `/dev/rnode0`.
3. Edit `/etc/reepticular/lora.conf`: `LORA_ENABLED=yes`, and set `LORA_FREQUENCY` for your region (for example `915000000` in the US, `867200000` in the EU).
4. `reep restart` then `reep status`.

The radio stays silent until a frequency is set on purpose. Shipping a default frequency would make the box illegal to use somewhere.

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
