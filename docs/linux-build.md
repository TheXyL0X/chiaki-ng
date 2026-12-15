# Building chiaki-ng on Linux

chiaki-ng is fully supported on Linux (it is its primary platform). This page
covers building from source on a fresh machine.

## 1. Install the build dependencies

### Debian / Ubuntu (24.04, 26.04, …)

```sh
sudo apt update
sudo apt install -y \
  build-essential cmake ninja-build pkg-config git python3 \
  qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-tools-dev libqt6svg6-dev \
  libplacebo-dev \
  libavcodec-dev libavutil-dev libavformat-dev libswscale-dev libswresample-dev \
  libsdl2-dev libopus-dev libjson-c-dev libminiupnpc-dev libevent-dev libspeexdsp-dev \
  libssl-dev libhidapi-dev libfftw3-dev libudev-dev libevdev-dev \
  libva-dev libvdpau-dev libpulse-dev \
  libxkbcommon-dev libgl-dev libegl-dev libgles-dev libxcb-cursor-dev
```

Notes:

- `qt6-base-private-dev` is only needed when Qt >= 6.10 is used (the GUI links
  `Qt6::GuiPrivate` then).
- `libplacebo-dev` must be >= 7.349.0 (Ubuntu 24.04+ and Debian 13+ ship a
  recent enough version).
- `libminiupnpc-dev` can be skipped if you configure with
  `-DCHIAKI_LIB_MINIUPNPC_EXTERNAL_PROJECT=ON` (it is then fetched and built
  from source).
- CMake >= 3.16 is required (CMake 4.x works too).
- Hardware-accelerated decoding at runtime additionally benefits from
  `mesa-va-drivers` / `mesa-vdpau-drivers` and a Vulkan driver
  (`mesa-vulkan-drivers`).

### Fedora

```sh
sudo dnf install -y \
  gcc-c++ cmake ninja-build pkgconf-pkg-config git python3 \
  qt6-qtbase-devel qt6-qtbase-private-devel qt6-qtdeclarative-devel qt6-qttools-devel qt6-qtsvg-devel \
  libplacebo-devel \
  ffmpeg-devel SDL2-devel opus-devel json-c-devel miniupnpc-devel libevent-devel speexdsp-devel \
  openssl-devel hidapi-devel fftw-devel libudev-devel libevdev-devel \
  libva-devel libvdpau-devel pulseaudio-libs-devel \
  libxkbcommon-devel mesa-libGL-devel mesa-libEGL-devel
```

### Arch Linux

```sh
sudo pacman -S --needed \
  base-devel cmake ninja pkgconf git python \
  qt6-base qt6-declarative qt6-tools qt6-svg \
  libplacebo ffmpeg sdl2 opus json-c miniupnpc libevent speexdsp \
  openssl hidapi fftw libusb libudev libevdev libva libvdpau \
  libpulse libxkbcommon mesa
```

## 2. Build

```sh
git clone --recursive https://github.com/TheXyL0X/chiaki-ng.git
cd chiaki-ng
./scripts/build-linux.sh          # configure + build + run tests
```

Or manually:

```sh
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build -j"$(nproc)"
ctest --test-dir build --output-on-failure
./build/gui/chiaki                # run the GUI
```

Install system-wide (desktop file, icon, metainfo):

```sh
sudo cmake --install build
```

## 3. Useful CMake options

| Option | Default | Description |
|---|---|---|
| `CHIAKI_ENABLE_GUI` | ON | Qt6/QML GUI |
| `CHIAKI_ENABLE_CLI` | ON | `chiaki-cli` |
| `CHIAKI_ENABLE_TESTS` | ON | unit tests (`ctest`) |
| `CHIAKI_ENABLE_STEAMDECK_NATIVE` | ON | Steam Deck gyro/haptics (needs `libhidapi-dev`, `libfftw3-dev`) |
| `CHIAKI_ENABLE_SETSU` | AUTO | touchpad via evdev (auto-disabled with SDL2 >= 2.0.14) |
| `CHIAKI_ENABLE_SPEEX` | AUTO | mic echo cancellation (needs `libspeexdsp-dev`) |
| `CHIAKI_LIB_MINIUPNPC_EXTERNAL_PROJECT` | OFF | build miniupnpc from source instead of system lib |
| `CHIAKI_ENABLE_FFMPEG_DECODER` | ON (with GUI) | FFmpeg video decoder (required by the GUI) |

## 4. Running without a display (CI / tests)

```sh
QT_QPA_PLATFORM=offscreen ./build/gui/chiaki
# open the settings dialog (About tab) automatically, e.g. for QML smoke tests:
CHIAKI_DEBUG_OPEN_SETTINGS=1 QT_QPA_PLATFORM=offscreen ./build/gui/chiaki
```

## 5. Auto-update on Linux

The built-in updater (Settings → About → Updates) checks
`github.com/TheXyL0X/chiaki-ng` releases and downloads the matching
`chiaki-ng.AppImage_x86_64` asset. It can only self-replace when the app is
running **from an AppImage**; for Flatpak, distro packages or from-source
builds it opens the release page instead (Flatpak updates go through
`flatpak update io.github.streetpea.Chiaki4deck`).

To publish a Linux asset on a `replay-*` tag, push the tag — the
`build-replay-release.yml` workflow builds and attaches the AppImage (plus the
Windows portable zip and signed installer) to the GitHub release.
