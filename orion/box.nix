{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  nets = ["none" "own" "host"];

  command = box: builtins.unsafeDiscardStringContext (baseNameOf (lib.getExe box.package));
  boxed = lib.filterAttrs (_: box: box.package != null) config.box;

  closure = name: [config.box.${name}] ++ lib.concatMap closure config.box.${name}.use;

  launcher = name: box: let
    parts = closure name;
    all = attr: lib.unique (lib.concatMap (part: part.${attr}) parts);
    net = lib.last (lib.filter (net: lib.any (part: part.net == net) parts) nets);
    bus = all "bus";
    pasta = "pasta --config-net --quiet --no-map-gw -t none -u none -U none -T";
    wrap = {
      none = "";
      own = "${pasta} none -- ";
      host = "";
    };

    host = path:
      if lib.hasPrefix "/" path || lib.hasPrefix "$" path
      then path
      else "$HOME/${path}";
    quote = path: ''"${lib.replaceStrings ["*"] [''"*"''] path}"'';
    mount = flag: path: {
      path = host path;
      flag =
        if lib.hasPrefix "/dev/" path
        then "--dev-bind"
        else flag;
    };
    mounts = lib.sort (a: b: a.path < b.path) (
      map (mount "--ro-bind") (all "ro") ++ map (mount "--bind") (all "rw")
    );
  in
    pkgs.writeShellApplication {
      name = command box;
      runtimeInputs = with pkgs; [
        bubblewrap
        iproute2
        passt
        xdg-dbus-proxy
      ];
      text = ''
        args=()
        bind() {
          local flag=$1 path root
          shift
          for path; do
            root=''${path%/}
            case $HOME/ in
              "$root"/*)
                echo "box: $path holds too much to share" >&2
                exit 1
                ;;
            esac
            if [ -L "$path" ] && [[ $(readlink -f "$path") == /nix/store/* ]]; then
              args+=(--symlink "$(readlink -f "$path")" "$path")
            elif [ -e "$path" ]; then
              args+=("$flag" "$path" "$path")
            fi
          done
        }

        for name in LANG TERM XDG_CONFIG_DIRS ${toString (all "env")}; do
          if [ -n "''${!name-}" ]; then
            args+=(--setenv "$name" "''${!name}")
          fi
        done
        ${lib.concatMapStrings (path: ''
          mkdir -p ${quote (host path)}
        '') (lib.filter (path: host path != path) (all "rw"))}
        ${lib.concatMapStrings ({
            path,
            flag,
          }: ''
            bind ${flag} ${quote path}
          '')
          mounts}
        ${lib.optionalString (bus != []) ''
          mkdir -p "$XDG_RUNTIME_DIR/box"
          bus=$XDG_RUNTIME_DIR/box/${name}.$$
          exec {held}< <(exec xdg-dbus-proxy --fd=1 "$DBUS_SESSION_BUS_ADDRESS" "$bus" --filter ${lib.escapeShellArgs (map (rule: "--${rule}") bus)})
          read -r -N 1 -u "$held"
          trap 'rm "$bus"' EXIT
          args+=(--ro-bind "$bus" "$XDG_RUNTIME_DIR/bus" --setenv DBUS_SESSION_BUS_ADDRESS "unix:path=$XDG_RUNTIME_DIR/bus")
        ''}
        ${lib.optionalString (bus == []) "exec "}${wrap.${net}}bwrap \
          --unshare-all --unshare-user ${lib.optionalString (net != "none") "--share-net"} ${lib.optionalString (!lib.any (part: part.userns) parts) "--disable-userns"} --die-with-parent \
          --uid "$(id -u)" --gid "$(id -g)" --hostname "$HOSTNAME" \
          --clearenv \
          --setenv HOME "$HOME" --setenv USER "$USER" --setenv LOGNAME "$USER" \
          --setenv PATH "/usr/bin" \
          --setenv XDG_RUNTIME_DIR "$XDG_RUNTIME_DIR" \
          --ro-bind /nix/store /nix/store \
          --ro-bind /etc /etc \
          --ro-bind /var/lib/machine-id /var/lib/machine-id \
          --ro-bind /usr /usr \
          --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib /lib64 \
          --tmpfs /run \
          --ro-bind /run/resolv.conf /run/resolv.conf \
          --perms 0700 --dir "$XDG_RUNTIME_DIR" \
          --dev /dev \
          --proc /proc \
          --tmpfs /tmp \
          --tmpfs "$HOME" \
          "''${args[@]}" \
          -- ${
          if box.program == null
          then lib.getExe box.package
          else box.program
        } "$@"
      '';
    };
in {
  options.box = opt (types.attrsOf (types.submodule {
    options =
      lib.genAttrs ["use" "ro" "rw" "env" "bus"] (_: opt (types.listOf types.str) [])
      // {
        package = opt (types.nullOr types.package) null;
        program = opt (types.nullOr types.str) null;
        net = opt (types.enum nets) "none";
        userns = opt types.bool false;
      };
  })) {};

  config = {
    box = {
      wayland = {
        ro = ["$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY"];
        env = ["WAYLAND_DISPLAY" "XDG_ACTIVATION_TOKEN" "XDG_SESSION_TYPE"];
      };

      gtk = {
        ro = [".config/dconf" ".config/gtk-3.0" ".config/gtk-4.0"];
      };

      gpu.ro = ["/dev/dri" "/sys/dev/char" "/sys/devices"];
      audio.ro = ["$XDG_RUNTIME_DIR/pipewire-0" "$XDG_RUNTIME_DIR/pulse"];
      fido.ro = ["/dev/hidraw*" "/sys/class/hidraw" "/sys/devices"];
      castle.ro = lib.attrNames config.castle.links;

      jail = {
        package = pkgs.writeShellScriptBin "jail" ''exec "''${@:-$SHELL}"'';
        use = ["castle"];
        ro = ["$PWD/.git" "/nix/var/nix"];
        rw = ["$PWD"];
        env = ["COLORTERM" "EDITOR" "PAGER" "SHELL" "VISUAL"];
        net = "own";
      };

      uv = {
        package = pkgs.uv;
        program = "/usr/lib/box/uv";
        use = ["jail"];
        rw = [".cache/uv"];
      };
    };

    users.users.jack.packages = lib.mapAttrsToList (_: box: box.package) boxed;
    environment.usr =
      {"lib/box/uv" = "${pkgs.uv.package}/bin/uv";}
      // lib.mapAttrs' (
        name: box: lib.nameValuePair "bin/${command box}" "${launcher name box}/bin/${command box}"
      )
      boxed;
  };
}
