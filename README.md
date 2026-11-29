# hushio-nix

Unofficial Nix flake for [**Hushio**](https://hushio.nexvyn.dev), a free music player with synced lyrics and offline downloads.

Hushio is made by [Nexvyn](https://github.com/Nexvyn/hushio). This repository only packages their official Linux release for Nix and NixOS. It is **not affiliated with or endorsed by Nexvyn**, and all credit for the app goes to them.

---

## Table of contents

- [What this does](#what-this-does)
- [Requirements](#requirements)
- [Quick start](#quick-start)
- [Installation](#installation)
  - [Try it without installing](#1-try-it-without-installing)
  - [Install into your user profile](#2-install-into-your-user-profile)
  - [NixOS (flake-based config)](#3-nixos-flake-based-config)
  - [Home Manager](#4-home-manager)
  - [Overlay](#5-overlay)
- [Running Hushio](#running-hushio)
- [Troubleshooting](#troubleshooting)
- [How the package works](#how-the-package-works)
- [Updating to a new Hushio version](#updating-to-a-new-hushio-version)
- [Repository layout](#repository-layout)
- [Contributing](#contributing)
- [License and disclaimer](#license-and-disclaimer)

---

## What this does

Hushio ships `.deb`, `.rpm`, `.exe`, `.dmg` and `.apk` files, but nothing that works out of the box on NixOS. Nix has no `/usr/lib`, so a normal Linux binary can't find its libraries.

This flake:

1. Downloads the official `.deb` from the Hushio GitHub release (checked against a fixed hash).
2. Unpacks it with `dpkg`.
3. Patches the binary with `autoPatchelfHook` so it finds its libraries in the Nix store.
4. Wraps it so GTK, WebKitGTK, GStreamer and the system tray library are all available at runtime.

The result is a package you can run, install or add to your NixOS or Home Manager config.

## Requirements

- Nix with flakes enabled (`nix-command` and `flakes` experimental features)
- `x86_64-linux` (the upstream release is x86-64 only)
- A graphical session (Wayland or X11)

To enable flakes on NixOS, add this to your configuration:

```nix
nix.settings.experimental-features = [ "nix-command" "flakes" ];
```

## Quick start

```bash
nix run github:YOUR-USERNAME/hushio-nix
```

That downloads, builds and launches Hushio in one step.

## Installation

Replace `YOUR-USERNAME` with the GitHub user or organisation that hosts this repo.

### 1. Try it without installing

```bash
nix run github:YOUR-USERNAME/hushio-nix
```

### 2. Install into your user profile

```bash
nix profile install github:YOUR-USERNAME/hushio-nix
```

Remove it later with:

```bash
nix profile remove hushio
```

### 3. NixOS (flake-based config)

Add the input to your system `flake.nix`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    hushio = {
      url = "github:YOUR-USERNAME/hushio-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, hushio, ... }@inputs: {
    nixosConfigurations.my-host = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };   # makes `inputs` available in modules
      modules = [ ./configuration.nix ];
    };
  };
}
```

Then in `configuration.nix`:

```nix
{ pkgs, inputs, ... }:
{
  environment.systemPackages = [
    inputs.hushio.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
```

Apply it:

```bash
sudo nixos-rebuild switch --flake /etc/nixos#my-host
```

### 4. Home Manager

With the same flake input and `inputs` passed through `extraSpecialArgs`:

```nix
{ pkgs, inputs, ... }:
{
  home.packages = [
    inputs.hushio.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
```

### 5. Overlay

The flake also exposes an overlay, so you can use `pkgs.hushio` anywhere:

```nix
{ inputs, ... }:
{
  nixpkgs.overlays = [ inputs.hushio.overlays.default ];

  environment.systemPackages = [ pkgs.hushio ];
}
```

## Running Hushio

The executable is called `hushio-desktop`:

```bash
hushio-desktop
```

If you installed it system-wide or through a profile, it should also appear in your application launcher.

Hushio stores its data in `~/.local/share/hushio`.

## Troubleshooting

### The app crashes immediately with an `appindicator` error

```
Failed to load ayatana-appindicator3 or appindicator3 dynamic library
```

Hushio loads the system tray library at **runtime** instead of linking it, so patching alone can't see it. This package already handles that by adding `libayatana-appindicator` to `LD_LIBRARY_PATH` in the wrapper. If you see this error, you are probably running an older or hand-written build. Use this flake's package instead.

### The window is blank or white

Hushio is a Tauri app, which uses WebKitGTK. On some GPU or Wayland setups the renderer misbehaves. Try one of these:

```bash
WEBKIT_DISABLE_DMABUF_RENDERER=1 hushio-desktop
WEBKIT_DISABLE_COMPOSITING_MODE=1 hushio-desktop
GDK_BACKEND=x11 hushio-desktop
```

If one of them helps, make it permanent by adding a flag to the wrapper in `package.nix`:

```nix
preFixup = ''
  gappsWrapperArgs+=(
    --set WEBKIT_DISABLE_DMABUF_RENDERER 1
    --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libayatana-appindicator ]}
  )
'';
```

### The panel or taskbar shows a generic Wayland icon

On Wayland, the panel matches a window to its icon using the window's `app_id` and the `.desktop` file. If the two don't match, you get a generic icon. This is a known cosmetic issue. Check the details with:

```bash
ls /run/current-system/sw/share/applications | grep -i hushio
qdbus org.kde.KWin /KWin org.kde.KWin.queryWindowInfo   # KDE Plasma; click the Hushio window
```

If you find that the window's `resourceClass` differs from the `.desktop` file name, set `StartupWMClass` in the `.desktop` file to that value (a `postInstall` step in `package.nix` can do this). Pull requests with a confirmed fix are welcome.

After changing icons, fully close the app and, if needed, log out and back in, because panels cache icons.

### No tray icon on GNOME

GNOME doesn't show tray icons by default. Install the AppIndicator extension:

```nix
environment.systemPackages = [ pkgs.gnomeExtensions.appindicator ];
```

Then enable it in the Extensions app.

### No sound or streaming errors

The package includes GStreamer (base, good, bad, libav) and `glib-networking` for HTTPS. If audio still doesn't work, check that PipeWire or PulseAudio is running:

```bash
pactl info
```

### `error: hash mismatch in fixed-output derivation`

The upstream file changed, or you edited `version` without updating `hash`. See [Updating](#updating-to-a-new-hushio-version).

### Debugging a crash

Run it from a terminal to see the real error message:

```bash
RUST_BACKTRACE=1 hushio-desktop
```

When opening an issue, please include this output.

## How the package works

| Piece | Why it is there |
|---|---|
| `dpkg` | Unpacks the `.deb` (`dpkg-deb -x`) |
| `autoPatchelfHook` | Rewrites the binary's interpreter and RPATH to point at the Nix store |
| `wrapGAppsHook3` | Sets GTK, GIO and GStreamer environment variables in a wrapper |
| `webkitgtk_4_1`, `libsoup_3`, `gtk3` | Hushio's UI engine (Tauri / WebKitGTK) |
| `gst_all_1.*` | Audio and video codecs for playback |
| `glib-networking` | TLS support for HTTPS streaming |
| `libayatana-appindicator` | System tray icon, loaded at runtime (hence the `LD_LIBRARY_PATH` wrapper) |

Note that `autoPatchelfHook` only knows about libraries the binary lists as dependencies. Anything an app loads with `dlopen` at runtime has to be added by hand, which is exactly what happened with the tray library.

## Updating to a new Hushio version

1. Check the latest release at <https://github.com/Nexvyn/hushio/releases>.
2. In `package.nix`, change `version`.
3. Set `hash = lib.fakeHash;`.
4. Run `nix build`. It fails and prints the correct hash.
5. Paste that hash into `package.nix`.
6. Run `nix build` again and test with `./result/bin/hushio-desktop`.
7. Commit and push.

You can also get the hash directly:

```bash
nix store prefetch-file --json \
  https://github.com/Nexvyn/hushio/releases/download/vX.Y.Z/Hushio-X.Y.Z-linux-amd64.deb
```

If a new release adds new libraries, `autoPatchelfHook` will tell you which ones are missing. Add the matching package to `buildInputs`. Use `nix-locate libfoo.so` to find which package provides a library.

## Repository layout

```
hushio-nix/
├── flake.nix      # flake outputs: package, app, overlay
├── flake.lock     # pinned nixpkgs revision (commit this)
├── package.nix    # the actual derivation
└── README.md
```

Flake outputs:

| Output | Description |
|---|---|
| `packages.x86_64-linux.default` | The Hushio package |
| `packages.x86_64-linux.hushio` | Same as above, by name |
| `apps.x86_64-linux.default` | What `nix run` launches |
| `overlays.default` | Adds `pkgs.hushio` |

## Contributing

Issues and pull requests are welcome. Useful contributions include:

- A confirmed fix for the generic panel icon on Wayland
- Testing on GNOME, KDE Plasma, Hyprland, Sway and X11
- Testing on different GPUs (Intel, AMD, NVIDIA)
- Automatic version updates (for example a scheduled GitHub Action)
- Packaging from source instead of the prebuilt `.deb`

When reporting a bug, please include your Nix and NixOS version, your desktop environment or compositor, whether you use Wayland or X11, and the output of `RUST_BACKTRACE=1 hushio-desktop`.

For problems with the app itself (not the packaging), please report them to the [Hushio issue tracker](https://github.com/Nexvyn/hushio/issues).

## License and disclaimer

The Nix expressions in this repository are released under the MIT License (add a `LICENSE` file if you want to use it).

Hushio itself belongs to Nexvyn and is covered by its own license. This repository does not host or redistribute the Hushio binary: the package downloads the official release directly from Nexvyn's GitHub at build time. Check the [upstream repository](https://github.com/Nexvyn/hushio) for the license that applies to the app, and set `meta.license` in `package.nix` to match.

Hushio and the Hushio logo are the property of their respective owners.
