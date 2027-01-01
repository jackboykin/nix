{
  workshop,
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  inherit (lib) types;
  inherit (workshop) kit ground whole;
  inherit (config.system) build;
  cfg = config.environment;

  file = {
    name,
    config,
    ...
  }: {
    options = {
      text = opt (types.nullOr types.lines) null;
      source = opt (types.either types.path types.str) (
        if config.text == null
        then throw "etc.${name}: give it a text or a source"
        else pkgs.writeText "etc-${lib.replaceStrings ["/"] ["-"] name}" config.text
      );
    };
  };

  own = [
    (pkgs.linkFarm "settings" cfg.usr)
    (pkgs.linkFarm "etc" (
      lib.mapAttrs' (path: file: lib.nameValuePair "etc/${path}" file.source) cfg.etc
    ))
    build.units
  ];
  made = whole (lib.filter (package: !(package ? chained)) config.system.packages);
  packages = pkgs.packagesOf [own config.system.packages];
  paths = map (package: "${package}");
in {
  options = {
    environment = {
      etc = opt (types.attrsOf (types.submodule file)) {};
      usr = opt (types.attrsOf (types.either types.path types.str)) {};
    };
    system = {
      packages = opt (types.listOf types.package) [];
      build = opt (types.lazyAttrsOf types.raw) {};
    };
  };

  config = {
    environment.usr = {
      "bin/sh" = "bash";
      sbin = "bin";
    };

    system = {
      packages =
        cfg.systemPackages
        ++ lib.concatMap (user: user.packages) (lib.attrValues config.users.users);

      build = {
        caches = pkgs.runCommand "caches" {nativeBuildInputs = packages ++ own ++ made;} ''
          mkdir -p $out/share/{glib-2.0/schemas,mime,applications} $out/lib/{udev,gdk-pixbuf-2.0/2.10.0,fontconfig/cache}
          mkdir work
          cd work

          glib-compile-schemas --strict --targetdir=$out/share/glib-2.0/schemas /usr/share/glib-2.0/schemas
          gdk-pixbuf-query-loaders >$out/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache

          ln -s /usr/share/mime/packages $out/share/mime/packages
          PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database $out/share/mime >/dev/null
          rm $out/share/mime/packages

          cp -r /usr/share/applications .
          chmod -R u+w applications
          update-desktop-database applications
          cp applications/mimeinfo.cache $out/share/applications/

          for theme in /usr/share/icons/*/index.theme; do
            theme=$(basename "$(dirname "$theme")")
            cp -rs "/usr/share/icons/$theme" .
            chmod -R u+w "$theme"
            gtk-update-icon-cache --quiet --force --ignore-theme-index "$theme"
            [ ! -e "$theme/icon-theme.cache" ] || install -Dm444 "$theme/icon-theme.cache" "$out/share/icons/$theme/icon-theme.cache"
          done

          ln -s /usr/etc/fonts /etc/fonts
          mkdir -p /var/cache/fontconfig
          fc-cache --force
          cp /var/cache/fontconfig/*.cache-* $out/lib/fontconfig/cache/

          mkdir -p hwdb/usr/lib/udev
          cp -rL /usr/lib/udev/hwdb.d hwdb/usr/lib/udev/
          systemd-hwdb --root=$PWD/hwdb --usr --strict update
          cp hwdb/usr/lib/udev/hwdb.bin $out/lib/udev/
          udevadm verify --resolve-names=late --no-style /usr/lib/udev/rules.d
        '';
        view = kit.run "view" kit.names (
          paths (own ++ [build.caches]) ++ ["-under"] ++ paths (packages ++ made ++ import ../ways.nix {inherit kit;} ++ [ground])
        );
      };
    };
  };
}
