# What its makers ship ready to run: it is only put in place
{
  p, # NAME, and what is special about it: a package
  source,
  sources,
  file,
  llvm-tools,
  compilers,
  ...
}: self:
with self; let
  inherit (builtins) attrNames attrValues concatStringsSep filter fromJSON mapAttrs readFile toFile;
  lines = f: set: concatStringsSep "\n" (attrValues (mapAttrs f set));
  # SCRIPT runs in what becomes /usr, with $from as what they ship. It stays as it is: many carry more than strip knows of
  placed = name: more: script:
    p name ({
        source = null;
        build = ''
          llvm-strip() { :; }
          ${if sources ? ${name} then "from=${source name}" else ""}
          cd /build/out/usr
          mkdir bin lib share
          ${script}
          chmod -R u+w .
          rmdir bin lib share 2>/dev/null || true
        '';
      }
      // more);
  # programs that stand alone
  programs = name: files: placed name {} (lines (to: from: "install -m 755 $from${from} bin/${to}") files + "\n[ ! -d $from ] || find $from/ -name '*.1' -exec install -Dm644 -t share/man/man1 {} +");
  # What nixpkgs has finished: nothing of theirs is evaluated, and their cache has signed it. It brings its own C library, and
  # only its commands meet ours. So it is for a program nothing here is built on or loads, that is dear to compile, and that
  # its makers don't ship
  borrowed = name: placed name {} "for d in bin share; do [ ! -d $from/$d ] || cp -rs $from/$d .; done";
  # packages of Debian's, in /build/deb
  unpacked = debs: "mkdir /build/deb; (cd /build/deb; for d in ${concatStringsSep " " debs}; do llvm-ar x $d data.tar.xz; tar xJf data.tar.xz; done)";
  # an entry in the menu
  entry = name: keys: ''
    mkdir -p share/applications
    cp ${toFile "entry" ("[Desktop Entry]\nType=Application\n" + lines (k: v: "${k}=${v}") keys + "\n")} share/applications/${name}.desktop; chmod 644 share/applications/${name}.desktop
  '';
  icon = size: name: from: "install -Dm644 ${from} share/icons/hicolor/${size}/apps/${name}";
  # what every program built on Chromium asks for: some when it starts, some when it is needed
  chromium = [alsa-lib at-spi2-core cairo cups dbus expat fontconfig glib gtk3 libdrm libglvnd libpulse libva libx11 libxcb libxcomposite libxdamage libxext libxfixes libxkbcommon libxrandr mesa nspr nss pango pciutils pipewire systemd vulkan-loader wayland];
in {
  # ---- windows

  firefox-nightly = placed "firefox-nightly" {
    uses = [alsa-lib at-spi2-core cairo cups curl dbus ffmpeg fontconfig freetype gdk-pixbuf glib gsettings-desktop-schemas gtk3 libdrm libglvnd libpulse libva libx11 libxcb libxcomposite libxcursor libxdamage libxext libxfixes libxi libxrandr libxrender mesa pango pciutils pipewire systemd vulkan-loader];
  } ''
    cp -r $from lib/firefox; chmod -R u+w lib/firefox
    touch lib/firefox/is-packaged-app # so it leaves updates to others
    ln -s ../lib/firefox/firefox bin/firefox-nightly
    for n in 16 32 48 64 128; do ${icon "\${n}x\${n}" "firefox-nightly.png" "$from/browser/chrome/icons/default/default$n.png"}; done
    ${entry "firefox-nightly" {
      Name = "Firefox Nightly";
      GenericName = "Web Browser";
      Exec = "firefox-nightly %U";
      Icon = "firefox-nightly";
      StartupWMClass = "firefox-nightly";
      Categories = "Network;WebBrowser;";
      MimeType = "application/xhtml+xml;text/html;text/xml;x-scheme-handler/http;x-scheme-handler/https;";
      Actions = "new-window;new-private-window;";
    }}
    cat >>share/applications/firefox-nightly.desktop <<'END'

    [Desktop Action new-window]
    Name=New Window
    Exec=firefox-nightly --new-window %U

    [Desktop Action new-private-window]
    Name=New Private Window
    Exec=firefox-nightly --private-window %U
    END
  '';
  zed = placed "zed" {uses = [alsa-lib glib libglvnd libx11 libxcb libxkbcommon vulkan-loader wayland];} ''
    mkdir lib/zed; cp -r $from/bin $from/libexec lib/zed/; cp -r $from/share .
    ln -s ../lib/zed/bin/zed bin/zed
  '';
  obsidian = placed "obsidian" {uses = chromium;} ''
    cp -r $from lib/obsidian; chmod -R u+w lib/obsidian
    rm lib/obsidian/chrome-sandbox # it uses the kernel's namespaces
    ln -s ../lib/obsidian/obsidian bin/obsidian; ln -s ../lib/obsidian/obsidian-cli bin/obsidian-cli
    ${icon "scalable" "obsidian.svg" "${source "obsidian-icon"}"}
    ${entry "md.obsidian.Obsidian" {
      Name = "Obsidian";
      Comment = "Knowledge base";
      Exec = "obsidian %u";
      Icon = "obsidian";
      StartupWMClass = "md.obsidian.Obsidian";
      Categories = "Office;";
      MimeType = "x-scheme-handler/obsidian;";
    }}
  '';
  discord-phoenix = placed "discord-phoenix" {
    uses = chromium;
    tools = [node];
  } ''
    node ${source "phoenix-patcher"}/scripts/patchDesktop.ts --input $from --output /build/app
    mv /build/app lib/discord-phoenix
    ln -s ../lib/discord-phoenix/bin/discord-phoenix bin/discord-phoenix
    ${icon "scalable" "discord.svg" "${source "discord-icon"}"}
    ${entry "com.discord.libdiscord" {
      Name = "Discord";
      Exec = "discord-phoenix --secrets file";
      Icon = "discord";
      Categories = "Network;InstantMessaging;";
    }}
  '';
  # icons beside the clock, as Spotify wants them. Debian has these old libraries built
  ayatana = placed "deb-appindicator" {uses = [at-spi2-core cairo gdk-pixbuf glib gtk3 pango]; tools = [xz];} ''
    ${unpacked (map source ["deb-appindicator" "deb-dbusmenu" "deb-dbusmenu-gtk" "deb-ido" "deb-indicator"])}
    cp -P /build/deb/usr/lib/x86_64-linux-gnu/*.so.* lib/
  '';
  spotify = placed "spotify" {uses = chromium ++ [ayatana curl gdk-pixbuf harfbuzz libatomic]; tools = [squashfs-tools];} ''
    unsquashfs -d /build/snap $from usr/share/spotify
    mv /build/snap/usr/share/spotify lib/spotify; chmod -R u+w lib/spotify
    ln -s ../lib/spotify/spotify bin/spotify
    ln -s /usr/lib/libcurl.so.4 lib/spotify/libcurl-gnutls.so.4 # the same calls, by another name
    for i in 16 22 24 32 48 64 128 256 512; do ${icon "\${i}x\${i}" "spotify-client.png" "lib/spotify/icons/spotify-linux-$i.png"}; done
    mkdir -p share/applications; sed 's/^Icon=.*/Icon=spotify-client/' lib/spotify/spotify.desktop >share/applications/spotify.desktop
  '';

  # ---- agents, and a terminal for them

  claude-code = programs "claude-code" {claude = "";};
  agy = programs "agy" {agy = "/antigravity";};
  pi = placed "pi" {uses = [fd libxcb ripgrep wl-clipboard];} "cp -r $from lib/pi; ln -s ../lib/pi/pi bin/pi";
  hunk = placed "hunk" {} "cp -r $from lib/hunk; ln -s ../lib/hunk/hunk bin/hunk";
  rex = placed "rex" {uses = [pam];} ''
    install -m 755 $from/rex* bin/; ln -s rex bin/rex-open
    for name in x/xterm-rex r/rex; do install -Dm644 ${source "rex-nix"}/xterm-rex.bin share/terminfo/$name; done
    install -Dm644 ${source "rex-nix"}/50-rex.conf share/rex/ssh_config.d/50-rex.conf
  '';

  # Wine's makers ship no build for all of Linux; these are the ones most take
  wine = placed "wine" {uses = [alsa-lib dbus fontconfig freetype gnutls libglvnd libpulse libxkbcommon systemd vulkan-loader wayland];} ''
    cp -r $from lib/wine-staging
    for b in wine wineserver; do ln -s ../lib/wine-staging/bin/$b bin/$b; done
  '';
  rex-wine = placed "rex-wine" {uses = [bash coreutils diffutils nushell rex util-linux wine]; tools = [icoutils zig];} ''
    to=lib/rex-wine; mkdir $to
    cp $from $to/rexapp.exe; cp ${source "dxvk"}/x64/d3d11.dll ${source "dxvk"}/x64/dxgi.dll ${../rex-wine/Bellatrix.ini} ${../rex-wine/config.ini} $to/
    mv $to/*-Bellatrix.ini $to/Bellatrix.ini; mv $to/*-config.ini $to/config.ini
    zig cc -target x86_64-windows-gnu -O2 -s -o $to/rex-bridge.exe ${../rex-wine/bridge.c} -lws2_32 -ladvapi32; rm -f $to/*.pdb $to/*.lib
    echo '${sources.rex-wine.version} ${sources.wine.version} ${sources.dxvk.version}' >$to/made-of
    install -m 755 ${../rex-wine/rex-wine} bin/rex-wine
    mkdir /build/icons; wrestool -x -t 14 -n APPICON $to/rexapp.exe >/build/icons/rex.ico; (cd /build/icons; icotool -x rex.ico)
    for i in /build/icons/rex_*x32.png; do size=$(echo $i | sed 's/.*_\([0-9]*\)x[0-9]*x32.png/\1/'); ${icon "\${size}x\${size}" "rex-wine.png" "$i"}; done
    ${entry "rex-wine" {
      Name = "Rex";
      GenericName = "Terminal Multiplexer";
      Exec = "rex-wine %U";
      Icon = "rex-wine";
      StartupWMClass = "rexapp.exe";
      Categories = "System;TerminalEmulator;";
      MimeType = "x-scheme-handler/rex;";
    }}
  '';

  # ---- what nixpkgs has finished: they share much of what they bring along

  gdb = borrowed "gdb";
  netcat = borrowed "netcat"; # the one OpenBSD has
  sbctl = borrowed "sbctl";
  sequoia-sop = borrowed "sequoia-sop";
  sequoia-sq = borrowed "sequoia-sq";

  # ---- languages

  bun = placed "bun" {} "install -m 755 $from/bin/bun bin/; ln -s bun bin/bunx";
  # Node asks for GCC's library of atomics; LLVM has the same in one file
  libatomic = p "libatomic" {
    source = null;
    build = ''
      echo 'LIBATOMIC_1.0 { global: __atomic_*; local: *; };' >names
      cp ${source "libatomic"} atomic.c; cp ${source "libatomic-assembly"} assembly.h
      mkdir /build/out/usr/lib
      clang -O2 -mcx16 -fPIC -shared -Wl,-soname,libatomic.so.1 -Wl,--version-script=names -o /build/out/usr/lib/libatomic.so.1 atomic.c
      ln -s libatomic.so.1 /build/out/usr/lib/libatomic.so
    '';
  };
  node = placed "node" {uses = [libatomic];} ''
    mkdir lib/node; cp -r $from/bin $from/include $from/lib lib/node/
    for b in node npm npx; do ln -s ../lib/node/bin/$b bin/$b; done
  '';
  go = placed "go" {} ''
    cp -r $from lib/go; chmod -R u+w lib/go; rm -r lib/go/test lib/go/api lib/go/doc
    for b in go gofmt; do ln -s ../lib/go/bin/$b bin/$b; done
  '';
  # beside the Python that builds things, which is another
  python-release = placed "python-release" {} ''
    cp -r $from lib/python-release; chmod -R u+w lib/python-release
    cd lib/python-release; rm -r bin/idle* bin/pip* lib/python3*/site-packages/pip*; cd ../..
    for b in lib/python-release/bin/*; do ln -s ../$b bin/; done
    ln -s python-release/lib/libpython3.15.so.1.0 lib/
  '';
  uv = programs "uv" {uv = "/uv"; uvx = "/uvx";};
  zig = placed "zig" {} "mkdir lib/zig; cp -r $from/lib $from/zig lib/zig/; ln -s ../lib/zig/zig bin/zig";
  zig-nightly = placed "zig-nightly" {} "mkdir lib/zig-nightly; cp -r $from/lib $from/zig lib/zig-nightly/; ln -s ../lib/zig-nightly/zig bin/zig-nightly";
  zls = programs "zls" {zls = "/zls";};
  elan = placed "elan" {} "install -m 755 $from/elan-init bin/elan; for b in lean lake leanc leanchecker leanmake leanpkg; do ln -s elan bin/$b; done";
  # goes with the Rust that builds things, of the same version
  rust-more = placed "clippy" {uses = [rust];} ''
    for d in $from/clippy-preview ${source "rustfmt"}/rustfmt-preview ${source "rust-analyzer"}/rust-analyzer-preview; do cp -r $d/bin $d/share .; chmod -R u+w .; done
  '';
  # the LLVM that builds things, and the rest of it
  clang = placed "clang" {inherit (sources.libatomic) version; uses = compilers;} ''
    cp -r ${llvm-tools}/bin .; chmod u+w bin
    for n in addr2line dwp; do ln -s llvm-$n bin/$n; done
  '';
  typescript = placed "typescript" {} "cp -r $from lib/typescript; ln -s ../lib/typescript/lib/tsc bin/tsc";

  # ---- what one types. Linked to glibc where there is a choice: with musl's malloc nu takes a quarter longer

  nushell = programs "nushell" (builtins.listToAttrs (map (n: {name = n; value = "/${n}";}) ["nu" "nu_plugin_formats" "nu_plugin_gstat" "nu_plugin_inc" "nu_plugin_query"]));
  helix = placed "helix" {} "mkdir lib/helix; cp -r $from/hx $from/runtime lib/helix/; ln -s ../lib/helix/hx bin/hx"; # it looks beside itself
  jujutsu = programs "jujutsu" {jj = "/jj";};
  ripgrep = programs "ripgrep" {rg = "/rg";};
  fd = programs "fd" {fd = "/fd";};
  eza = programs "eza" {eza = "/eza";};
  zoxide = programs "zoxide" {zoxide = "/zoxide";};
  hyperfine = programs "hyperfine" {hyperfine = "/hyperfine";};
  ast-grep = programs "ast-grep" {ast-grep = "/ast-grep";};
  git-absorb = programs "git-absorb" {git-absorb = "/git-absorb";};
  onefetch = programs "onefetch" {onefetch = "/onefetch";};
  jq = programs "jq" {jq = "";};

  # ---- what editors ask, and what puts code in order

  ruff = programs "ruff" {ruff = "/ruff";};
  ty = programs "ty" {ty = "/ty";};
  tombi = programs "tombi" {tombi = "/tombi";};
  alejandra = programs "alejandra" {alejandra = "";};
  shellcheck = programs "shellcheck" {shellcheck = "/shellcheck";};
  shfmt = programs "shfmt" {shfmt = "";};
  # bash-language-server and yaml-language-server, with all they need by the lock file
  language-servers = let
    all = (fromJSON (readFile ../patches/language-servers.lock)).packages;
    unpack = at: let
      one = all.${at};
    in "mkdir -p lib/language-servers/${at}; tar xzf ${file one.resolved one.integrity} -C lib/language-servers/${at} --strip-components=1";
  in
    placed "language-servers" {inherit (all."node_modules/bash-language-server") version; uses = [node];} ''
      ${concatStringsSep "\n" (map unpack (filter (at: at != "") (attrNames all)))}
      ${lines (at: one: lines (to: from: "chmod 755 lib/language-servers/${at}/${from}; ln -s ../lib/language-servers/${at}/${from} bin/${to}") one.bin) {inherit (all) "node_modules/bash-language-server" "node_modules/yaml-language-server";}}
    '';
  # those of Visual Studio Code: each is one file that Node runs
  vscode-servers = placed "vscodium" {uses = [node];} ''
    from=$from/resources/app/extensions; to=lib/vscode-servers
    mkdir -p $to/node_modules; cp -r $from/node_modules/typescript $to/node_modules/
    put() { mkdir -p $to/$1; { echo '#!/usr/bin/node'; cat $3; } >$to/$1/$2.js; chmod 755 $to/$1/$2.js; ln -s ../$to/$1/$2.js bin/vscode-$2-language-server; }
    for l in css html json; do put $l-language-features/server/dist/node $l $from/$l-language-features/server/dist/node/''${l}ServerMain.js; done
    put eslint/server/out eslint ${source "vscode-eslint"}/extension/server/out/eslintServer.js
  '';

  # ---- the rest

  yazi = programs "yazi" {yazi = "/yazi"; ya = "/ya";};
  tailscale = placed "tailscale" {uses = [iproute2];} ''
    install -m 755 $from/tailscale $from/tailscaled bin/
    mkdir -p lib/systemd/system
    sed 's|/usr/sbin/|/usr/bin/|; s|^EnvironmentFile=.*|Environment=PORT=41641 FLAGS=|' $from/systemd/tailscaled.service >lib/systemd/system/tailscaled.service
  '';
  ntpd-rs = placed "ntpd-rs" {tools = [xz];} "${unpacked ["$from"]}; cp /build/deb/usr/bin/* bin/; cp -r /build/deb/usr/share/man share/";
  syncthing = programs "syncthing" {syncthing = "/syncthing";};
  gh = placed "gh" {uses = [git];} "cp $from/bin/gh bin/; cp -r $from/share .";
  sops = programs "sops" {sops = "";};
  age = placed "age" {} "install -m 755 $from/age* bin/";
  carapace = programs "carapace" {carapace = "/carapace";};
  himalaya = programs "himalaya" {himalaya = "/himalaya";};
  yt-dlp = placed "yt-dlp" {uses = [ffmpeg python-release];} "install -m 755 $from bin/yt-dlp";

  # ---- letters

  fonts = placed "font-noto" {name = "fonts"; uses = [fontconfig];} ''
    mkdir -p share/fonts/noto
    for f in $from/fonts/*/unhinted; do
      for kind in variable-ttf otf ttf; do [ ! -d $f/$kind ] || { cp $f/$kind/*.?tf share/fonts/noto/; break; }; done
    done
    cp ${source "font-noto-cjk"} share/fonts/noto/NotoSansCJK-VF.otf.ttc; cp ${source "font-noto-emoji"} share/fonts/noto/NotoColorEmoji.ttf
    mkdir share/fonts/jetbrains share/fonts/julia share/fonts/liberation share/fonts/inter share/fonts/source-serif
    cp ${source "font-jetbrains"}/JetBrainsMonoNLNerdFont-* ${source "font-jetbrains"}/JetBrainsMonoNLNerdFontMono-* share/fonts/jetbrains/
    cp ${source "font-julia"}/JuliaMono-Regular.ttf ${source "font-julia"}/JuliaMono-Bold.ttf share/fonts/julia/
    cp ${source "font-liberation"}/*.ttf share/fonts/liberation/
    cp ${source "font-inter"}/InterVariable*.ttf ${source "font-inter"}/Inter.ttc share/fonts/inter/
    cp ${source "font-source-serif"}/VAR/*.otf ${source "font-source-serif"}/OTF/*.otf share/fonts/source-serif/
  '';

  # ---- whom to trust. Programs look for it in /etc/ssl/certs/ca-certificates.crt and /etc/ssl/cert.pem

  ca-certificates = placed "ca-certificates" {} "mkdir share/ca-certificates; cp $from share/ca-certificates/ca-certificates.crt";
}
