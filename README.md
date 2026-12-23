# TailRemote for Pacstall

This is a [Pacstall](https://github.com/pacstall/pacstall) recipe for building
and installing
[TailRemote](https://github.com/LewisOrton/tailremote) on Ubuntu and
Debian-based systems.

TailRemote is a zero-client remote desktop host that serves its viewer over
HTTPS on a Tailscale tailnet. This package builds the native Wayland host from
upstream source and installs the `tailremote` CLI, the systemd user service,
the desktop entry, and the web viewer assets.

## Requirements

* Pacstall
* A Wayland desktop session with PipeWire
* An AMD, Intel, or NVIDIA GPU for hardware encoding (software encoding also
  works, but is slower)
* Optionally, Tailscale for zero-config HTTPS access

The package declares `libc6 (>= 2.43)` because it is built against the glibc
shipped in Ubuntu 26.04. Older Ubuntu releases cannot install this build.

## Installation

1. Install Pacstall if it is not already installed:

   ```bash
   sudo bash -c "$(curl -fsSL https://pacstall.dev/q/install)"
   ```

2. From this directory, install the package:

   ```bash
   sudo pacstall -P -I tailremote.pacscript
   ```

3. Enable the host service in your desktop session:

   ```bash
   systemctl --user enable --now tailremote-host.service
   ```

4. Check the detected encoder and environment:

   ```bash
   tailremote status
   ```

## KDE Plasma and GNOME

The upstream host was originally written for Hyprland/Omarchy. On KDE Plasma
and GNOME Wayland the fork release packaged here uses xdg-desktop-portal for
screen capture and RemoteDesktop/libei input; on KDE Plasma the capture and
input sessions are split so the selected display is honored. The first
connection per display shows the compositor's screen-sharing dialog; later
connections reuse the saved restore token. Portal virtual displays are
supported as well.

This recipe also:

* patches the systemd unit to use `graphical-session.target` instead of the
  Hyprland-only `hyprland-session.target`, so it starts with Plasma or GNOME;
* suggests `xdg-desktop-portal-kde` (or the GNOME portal) and the VA-API
  drivers, which Ubuntu does not install by default.

## Tailscale setup

`tailscale serve` needs operator rights for the current user:

```bash
sudo tailscale set --operator=$USER
systemctl --user restart tailremote-host.service
```

## Hardware encoding

Ubuntu and Kubuntu ship no VA-API driver by default. Install the one that
matches the GPU:

```bash
# Intel Gen8+
sudo apt install intel-media-va-driver

# Older Intel
sudo apt install i965-va-driver

# AMD
sudo apt install mesa-va-drivers
```

NVIDIA uses NVENC through the proprietary driver and does not need a VA-API
driver for encoding.

## Package details

* Supported architectures: amd64 and arm64
* Upstream project: [LewisOrton/tailremote](https://github.com/LewisOrton/tailremote)
* Build system: CMake and Ninja, plus a pinned minimal Mbed TLS build
* The build downloads the pinned Mbed TLS 3.6.4 tarball, so the recipe sets
  `external_connection=true`

## Updating the package recipe

To update the recipe to the latest TailRemote release, refresh its source
checksum, and regenerate the package metadata:

```bash
./update-package.sh
```

You can also specify a release version:

```bash
./update-package.sh 2.0.0
```
