{ stdenv, lib, fetchurl, dpkg, autoPatchelfHook, wrapGAppsHook3
, gtk3, webkitgtk_4_1, libsoup_3, glib-networking
, libayatana-appindicator
, gst_all_1, alsa-lib, libnotify, xdg-utils, mesa }:

stdenv.mkDerivation rec {
  pname = "hushio";
  version = "1.0.1";

  src = fetchurl {
    url = "https://github.com/Nexvyn/hushio/releases/download/v${version}/Hushio-${version}-linux-amd64.deb";
    hash = "sha256-D/UcV86hRsxo0noT4l/1SO8vTvPqk7zOOKHtu1LVmrk=";
  };

  nativeBuildInputs = [ dpkg autoPatchelfHook wrapGAppsHook3 ];

  buildInputs = [
    gtk3 webkitgtk_4_1 libsoup_3 glib-networking
    libayatana-appindicator
    gst_all_1.gstreamer gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good gst_all_1.gst-plugins-bad gst_all_1.gst-libav
    alsa-lib libnotify xdg-utils mesa
  ];

  unpackPhase = "dpkg-deb -x $src .";

  installPhase = ''
    mkdir -p $out
    cp -r usr/* $out/
  '';

  preFixup = ''
    gappsWrapperArgs+=(
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [ libayatana-appindicator ]}
    )
  '';

  meta = {
    description = "Free music player with synced lyrics and offline downloads (unofficial Nix package)";
    homepage = "https://hushio.nexvyn.dev";
    license = lib.licenses.unfree; # <-- upstream repo ka LICENSE dekh ke sahi karo
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "hushio-desktop";
  };
}
