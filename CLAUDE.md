# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repository is

This is the **Arduino core for ESP32** — not an application, but the framework/runtime that provides the Arduino (Wiring) API on top of Espressif's ESP-IDF for the ESP32, ESP32-S2, ESP32-S3 and ESP32-C3 SoCs. The code here is consumed three different ways, and a change usually has to keep all three working:

1. **Arduino IDE / arduino-cli** — driven by `boards.txt` (board menu definitions), `platform.txt` (build/upload recipes), `programmers.txt`, and the `package/` index. The toolchain and prebuilt SDK are downloaded by `tools/get.py`.
2. **PlatformIO** — driven by `tools/platformio-build*.py`.
3. **ESP-IDF component** — driven by `CMakeLists.txt` + `Kconfig.projbuild` + `idf_component.yml`. Built with `idf.py`.

There is no single "compile this repo" step. You build a *sketch* against this core.

## Architecture (the big picture)

- **`cores/esp32/`** — the core. Two layers stacked here:
  - **Arduino C++ API**: `HardwareSerial`, `Print`/`Stream`, `WString`, `IPAddress`, `Esp`, `USB*`, etc. These are the classes user sketches see.
  - **`esp32-hal-*.{c,h}`**: thin C HAL wrappers (`esp32-hal-gpio`, `-uart`, `-spi`, `-i2c`, `-ledc`, `-adc`, `-rmt`, `-tinyusb`, …) that adapt ESP-IDF drivers to the Arduino API. New peripheral support almost always lands here, then gets a C++/library wrapper on top.
  - `main.cpp` provides the ESP-IDF `app_main()` that calls Arduino `setup()`/`loop()`.
- **`libraries/`** — bundled Arduino libraries (WiFi, BLE, BluetoothSerial, SPI/Wire under `ESP32`, FS/LittleFS/FFat/SD, HTTPClient, Ethernet, Preferences, etc.). Each library follows the standard Arduino layout: `library.properties`, `src/`, `examples/`, `keywords.txt`. Examples (`*.ino`) double as the CI build test corpus.
- **`variants/`** — one directory per board (~160), each containing `pins_arduino.h` that maps board pin names to GPIO numbers. `boards.txt` ties a board entry to its variant.
- **`tools/`** — `esptool.py` (flashing), `gen_esp32part.py` + `partitions/*.csv` (partition tables), `get.py` (fetch toolchain/SDK into `tools/dist`/`tools/sdk`), PlatformIO build scripts, and the prebuilt `sdk/`.
- **`tests/`** — hardware-in-the-loop tests (see below).
- **`docs/`** — Sphinx/reStructuredText documentation published to Read the Docs.

### Critical invariant: keep `CMakeLists.txt` in sync

Every non-example `.c`/`.cpp` under `cores/esp32/` and `libraries/` **must** be listed in `CMakeLists.txt` (`CORE_SRCS` / `LIBRARY_SRCS`). CI enforces this with `.github/scripts/check-cmakelists.sh`, which diffs the files on disk against the sources CMake declares. **When you add or remove a source file, update `CMakeLists.txt` in the same change**, or the ESP-IDF component build (and CI) breaks.

### Supported target / IDF version

- Targets: `esp32`, `esp32s2`, `esp32s3`, `esp32c3`.
- ESP-IDF component build requires IDF **4.4.0–4.4.99** (enforced at the top of `CMakeLists.txt`). Bypass locally with `export ARDUINO_SKIP_IDF_VERSION_CHECK=1`.

## Common commands

Verify the CMake/source-file invariant (cheap, runs anywhere):
```bash
bash ./.github/scripts/check-cmakelists.sh
```

Build sketches the way CI does (arduino-cli wrapper). `on-push.sh` first installs the IDE and this core, then builds for all four targets in chunks:
```bash
bash ./.github/scripts/on-push.sh                 # build everything
bash ./.github/scripts/on-push.sh <chunk> <count> # build one chunk of <count>
```

Build a single sketch directly with the build helper:
```bash
.github/scripts/sketch_utils.sh build -ai <ide_path> -au <user_path> -t esp32 -s <path/to/sketch_dir>
```

Build as an ESP-IDF component (inside an IDF 4.4 project that pulls this in as a component):
```bash
idf.py build      # IDF_TARGET selects the chip; respects Kconfig.projbuild options
```

## Tests

Tests live in `tests/<name>/` and are **hardware-in-the-loop**: each test is a sketch (`<name>.ino`) plus a `pytest-embedded` script (`test_<name>.py`), optionally with a `cfg.json` listing per-target FQBNs (and multiple FQBN variants that get built/run separately). They require a real board attached over serial.

Install test deps, then build and run:
```bash
pip install -r tests/requirements.txt

# Build test sketches (mirrors CI):
.github/scripts/tests_build.sh -s <name> -t esp32     # one test
.github/scripts/tests_build.sh -c -t esp32 -i 0 -m 15 # a chunk
.github/scripts/tests_build.sh -clean                 # remove build/test artifacts

# Run a single test against attached hardware:
pytest tests -k test_<name> --build-dir tests/<name>/build
```

`tests/pytest.ini` sets `--embedded-services esp,arduino`. The full HIL matrix runs from `.github/workflows/hil.yml` (triggered by the `hil_test` PR label or nightly schedule).

## Conventions

- **Adding a peripheral / API**: implement the HAL in `cores/esp32/esp32-hal-*.{c,h}`, expose it through a core class or a library in `libraries/`, add an `examples/*.ino` (it becomes a build test), update `keywords.txt`, and register new source files in `CMakeLists.txt`.
- **Adding a board**: add the `variants/<board>/pins_arduino.h` and the corresponding entry in `boards.txt`.
- Follow the [Arduino style guide](https://docs.arduino.cc/learn/contributions/arduino-writing-style-guide) for new examples.
- License is **LGPL-2.1-or-later**; contributions must be your own work or compatibly licensed (see `CONTRIBUTING.rst`). Group commits into logical changes; squash "fix typo" commits.
- PRs are merged into Espressif's internal git for automated testing before landing on GitHub.
