# Licensing

Not legal advice. Read the originals.

## Reticulum (`rns`) and LXMF (`lxmf`)

Both use the **Reticulum License**: MIT-style permission, including to sell, with two extra conditions:

1. The software must not be used in any system that can purposefully harm people.
2. The software must not be used, directly or indirectly, to build AI/ML training datasets.

Selling a box that runs unmodified `rns` and `lxmf` is fine, as long as you keep the copyright and license notice. The image installs them from PyPI, and the license files come with the packages. Put a "third-party licenses" page or leaflet in the box that includes the Reticulum License text.

Pass the two conditions on: put them in your own terms of sale or EULA so buyers are bound by them too.

## RNode firmware

The RNode firmware is dual-licensed, **GPLv3 or commercial**, by Mark Qvist / unsigned.io.

- If buyers flash it themselves (`reep rnodeconf --autoinstall`), you are not distributing it.
- If you pre-flash it on radios you sell, you are distributing GPLv3 binaries. Include the license and a written offer for the corresponding source, or buy a commercial license.
- Don't call your product an "RNode", and don't use the name in marketing, without checking with unsigned.io first.

Contacting Mark before selling at volume is cheap, polite, and settles any of the above.

## Armbian

Armbian's build framework is GPLv2. The images contain the Linux kernel (GPLv2), U-Boot (GPLv2) and Debian/Ubuntu packages under their own licenses. Shipping images means meeting those source obligations. The usual way is to point to the exact Armbian tag (`ARMBIAN_REF`) and the upstream source packages, and to keep build artifacts per release.

## Quark

Quark is MIT-0. Nothing from Quark is copied here. Only the approach (an Armbian appliance extension and per-board images) is the same.

## This repo

No license has been chosen yet. MIT-0 would match Quark; pick one before going public.
