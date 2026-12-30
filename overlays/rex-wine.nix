pin: final: prev: let
  inherit (prev) lib;
  inherit (import ../theme.nix) ansi colors fonts;
  wine = final.wineWow64Packages.staging;

  app = final.runCommand "rex-app" {nativeBuildInputs = [final.icoutils];} ''
    install -D ${final.fetchurl {inherit (pin) url hash;}} $out/libexec/rexapp.exe
    wrestool -x -t 14 -n APPICON $out/libexec/rexapp.exe > rex.ico
    icotool -x rex.ico
    for icon in rex_*x32.png; do
      size=$(echo "$icon" | grep -oE '[0-9]+x' | head -1)
      install -Dm444 "$icon" "$out/share/icons/hicolor/$size''${size%x}/apps/rex-wine.png"
    done
  '';

  bridge = final.pkgsCross.mingw-msvcrt-x86_64.stdenv.mkDerivation {
    name = "rex-bridge";
    src = ../orion/rex-bridge.c;
    dontUnpack = true;
    buildPhase = "$CC -O2 -Wall -Werror -o rex-bridge.exe $src -lws2_32 -ladvapi32";
    installPhase = "install -D rex-bridge.exe -t $out/bin";
  };

  palette = final.writeText "Bellatrix.ini" ''
    name = Bellatrix
    background = ${colors.background}
    foreground = ${colors.foreground}
    cursor = ${colors.foreground}
    cursor_text = ${colors.background}
    terminal_selection_background = ${colors.surface1}
    terminal_selection_foreground = ${colors.foreground}
    colors = [${lib.concatStringsSep ", " ansi}]
  '';
  config = final.writeText "config.ini" ''
    font_family = ${fonts.mono}
    ui_font_family = ${fonts.sans} Variable
    dark_theme_color_palette = Bellatrix

    [win32]
    vsync = false
  '';

  flags = lib.concatMapStringsSep " " (flag: "--config:${flag}") (
    [
      "default_shell=nu"
      "shells.nu.name=nu"
      "shells.nu.command=nu"
      "updates.check_frequency=manual"
      "updates.download_automatically=false"
      "updates.install_automatically=false"
      "win32.show_tray_icon=false"
      "win32.minimize_to_tray_on_quit=false"
    ]
    ++ map (shell: "shells.${shell}.disabled=true") [
      "cmd"
      "cmd_admin"
      "powershell"
      "powershell_admin"
      "wsl"
      "wsl_admin"
    ]
  );

  launcher = final.writeShellApplication {
    name = "rex-wine";
    runtimeInputs = [wine final.coreutils final.util-linux];
    text = ''
      data=''${XDG_DATA_HOME:-$HOME/.local/share}/rex-wine
      socket=$XDG_RUNTIME_DIR/rex/server.sock

      export WINEPREFIX=$data/prefix WINEDEBUG=''${WINEDEBUG:--all} DXVK_LOG_LEVEL=''${DXVK_LOG_LEVEL:-none}
      export WINEDLLOVERRIDES="d3d11,dxgi=n;mscoree,mshtml=;winemenubuilder.exe,winebth.sys,winebus.sys,winehid.sys,wineusb.sys=d"
      unset DISPLAY REX_SERVER REX_SESSION REX_BLOCK REX_CLIENT REX_RUNTIME_DIR
      windows=$WINEPREFIX/drive_c/windows/system32
      settings=$WINEPREFIX/drive_c/users/$USER/AppData/Local/Superlogical/Rex

      mkdir -p "$data"
      if [ "$(cat "$data/made-by" 2>/dev/null)" != "$0" ]; then
        wineboot -u
        wineserver -w
        ln -sf ${lib.getBin final.dxvk}/x64/{d3d11,dxgi}.dll "$windows"
        ln -sf ${lib.getExe final.nushell} "$windows/nu.exe"
        mkdir -p "$settings/palettes"
        ln -sf ${palette} "$settings/palettes/Bellatrix.ini"
        [ -e "$settings/config.ini" ] || install -m 644 ${config} "$settings/config.ini"
        wine reg add 'HKCU\Software\Superlogical\Rex' /v InstallPrompted /t REG_DWORD /d 1 /f >/dev/null
        wine reg add 'HKCU\Software\Wine\Fonts\Replacements' /v 'Segoe UI' /d '${fonts.sans} Variable' /f >/dev/null
        wineserver -w
        echo "$0" > "$data/made-by"
      fi

      exec {lock}> "$data/lock"
      if flock -n "$lock"; then
        exec {bridge}< <(exec wine ${bridge}/bin/rex-bridge.exe "$socket" {lock}>&-)
        read -r -t 30 -u "$bridge" || { echo "rex-wine: the bridge did not start" >&2; exit 1; }
        trap 'wineserver -k' EXIT
      fi
      wine ${app}/libexec/rexapp.exe ${flags} "$@" {lock}>&-
    '';
  };

  entry = final.makeDesktopItem {
    name = "rex-wine";
    desktopName = "Rex";
    genericName = "Terminal Multiplexer";
    exec = "rex-wine %U";
    icon = "rex-wine";
    categories = ["System" "TerminalEmulator"];
    mimeTypes = ["x-scheme-handler/rex"];
    startupWMClass = "rexapp.exe";
  };
in {
  rex-wine = final.symlinkJoin {
    pname = "rex-wine";
    inherit (pin) version;
    paths = [launcher entry app];
    meta.mainProgram = "rex-wine";
  };
}
