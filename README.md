
![chiaki-ng Logo](gui/res/chiaking-logo.svg)

# [chiaki-ng](https://chiaki-ng.github.io/chiaki-ng/)

An open source PlayStation remote play project serving as the next-generation of Chiaki with improvements and ongoing support now that the original Chiaki project is in maintenance mode only. [Click here to see the accompanying site for documentation, updates and more](https://chiaki-ng.github.io/chiaki-ng/).

## Discord
[chiaki-ng community Discord](https://discord.gg/tAMbRuwXDH)

## Official downloads
Only download chiaki-ng from these sources:

- [GitHub Releases](https://github.com/chiaki-ng/chiaki-ng/releases)
- [Flathub](https://flathub.org/apps/io.github.streetpea.Chiaki4deck)
- winget: `winget install --id=StreetPea.chiaki-ng -e`
- Homebrew: `brew install --cask streetpea/streetpea/chiaki-ng`

Other websites offering chiaki-ng downloads, such as chiaki-ng.com, are not run by this project, and we can't vouch for the files they serve.

## Disclaimer
This project is not endorsed or certified by Sony Interactive Entertainment LLC.

Chiaki is a Free and Open Source Software Client for PlayStation 4 and PlayStation 5 Remote Play
for Linux, FreeBSD, OpenBSD, Android, macOS, Windows, Nintendo Switch and potentially even more platforms.

## Replay fork extras

This fork (TheXyL0X/chiaki-ng) adds on top of upstream chiaki-ng:

- **Linux first-class support**: documented from-source build for modern
  distros (CMake 3.16–4.x, Qt6, libplacebo ≥ 7.349) — see
  [docs/linux-build.md](docs/linux-build.md) and `scripts/build-linux.sh`.
- **Built-in auto-updater** (Linux AppImage + Windows portable/installer):
  checks this repository's `replay-*` releases at startup and can download,
  verify (sha256) and apply updates — see Settings → About → Updates.
  Assets (AppImage, portable zip, signed installer) are published automatically
  on `replay-*` tags by `.github/workflows/build-replay-release.yml`.
- **Latency presets**: Settings → Stream → *Latency Preset* offers *Balanced*,
  *Low Latency* and *Ultra Low Latency* bundles (resolution, codec, audio
  buffer/jitter, AV reorder timeout, controller poll rate, vsync, renderer
  preset, …) on top of fine-grained manual overrides.
