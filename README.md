# scrcpy for Pacstall

This repository contains a [Pacstall](https://github.com/pacstall/pacstall)
recipe for building and installing
[scrcpy](https://github.com/Genymobile/scrcpy) on Ubuntu and Debian-based
systems.

This package is based on the
[official Pacstall scrcpy recipe](https://github.com/pacstall/pacstall-programs/blob/master/packages/scrcpy/scrcpy.pacscript).

scrcpy displays and lets you control an Android device from your computer. This
package builds scrcpy from its upstream source and installs the matching
prebuilt scrcpy server.

## Requirements

* Pacstall
* An Android device with USB debugging enabled

The package installs its required build and runtime dependencies, including
ADB, FFmpeg, SDL, and libusb.

## Installation

1. Install Pacstall if it is not already installed:

   ```bash
   sudo bash -c "$(curl -fsSL https://pacstall.dev/q/install)"
   ```

2. From the directory containing this repository, install the package:

   ```bash
   sudo pacstall -P -I scrcpy.pacscript
   ```

3. Connect and authorize your Android device, then start scrcpy:

   ```bash
   scrcpy
   ```

## Package details

* Supported architectures: amd64 and arm64
* Upstream project: [Genymobile/scrcpy](https://github.com/Genymobile/scrcpy)
* Build system: Meson and Ninja

## Updating the package recipe

To update the recipe to the latest scrcpy release and refresh its source
checksums:

```bash
./update-package.sh
```

You can also specify a release version:

```bash
./update-package.sh 5.0.1
```
