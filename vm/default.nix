{
  config,
  lib,
  opt,
  pkgs,
  ...
}: let
  secrets = pkgs.runCommand "vm-secrets" {nativeBuildInputs = with pkgs; [age openssl sops];} ''
    mkdir $out
    age-keygen -o $out/key.txt
    for name in ${toString (lib.attrNames config.sops.secrets)}; do
      echo "$name: test"
    done | grep -v ^user-password: > plain.yaml
    echo "user-password: '$(openssl passwd -6 right)'" >> plain.yaml
    SOPS_AGE_RECIPIENTS=$(age-keygen -y $out/key.txt) sops --config /dev/null -e plain.yaml > $out/secrets.yaml
  '';
  inherit (config.system) build;
in {
  options.vm.next = opt (lib.types.nullOr lib.types.package) null;

  config = {
    boot = {
      kernelParams = ["console=ttyS0"];
      initrd = {
        availableKernelModules = [
          "9p"
          "9pnet_virtio"
          "virtio_blk"
          "virtio_net"
          "virtio_pci"
          "virtio_rng"
        ];
        luks = lib.mkForce {
          root = {
            device = "/dev/disk/by-id/virtio-luksroot";
            key = "/luks.key";
          };
        };
        contents."/luks.key" = pkgs.writeText "luks.key" "right";
        bin = [pkgs.util-linux];
        systemd.services = {
          fill = {
            requiredBy = ["unlocked.service" "sysroot.mount"];
            before = ["sysroot.mount"];
            after = ["systemd-cryptsetup@root.service"];
            unitConfig.DefaultDependencies = false;
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecStart = "/bin/bcachefs format --quiet /dev/dm-0";
            };
          };
          unlocked = {
            requiredBy = ["initrd-root-fs.target"];
            before = ["initrd-root-fs.target"];
            bindsTo = ["dev-mapper-root.device"];
            after = ["dev-mapper-root.device"];
            unitConfig.DefaultDependencies = false;
            serviceConfig = {
              Type = "oneshot";
              ExecStart = "/bin/touch /run/unlocked";
            };
          };
        };
      };
    };

    fileSystems = lib.mkForce {
      "/" = {
        device = "/dev/mapper/root";
        fsType = "bcachefs";
        options = ["x-initrd.mount"];
      };
      "/nix/store" = {
        device = "store";
        fsType = "9p";
        options = [
          "x-initrd.mount"
          "trans=virtio"
          "version=9p2000.L"
          "msize=1048576"
          "cache=loose"
          "ro"
        ];
      };
    };

    networking.networks."10-vm" = ''
      [Match]
      Name=en* eth*

      [Network]
      DHCP=yes
    '';

    sops = {
      defaultSopsFile = lib.mkForce "${secrets}/secrets.yaml";
      age.keyFile = lib.mkForce "/etc/vm-key";
    };
    environment.etc.vm-key.source = "${secrets}/key.txt";
    systemd.tmpfiles.settings."/var/lib/sops-nix".d.mode = "0700";

    system.build.vm = pkgs.writeShellScript "vm" ''
      exec ${pkgs.qemu_kvm}/bin/qemu-system-x86_64 -machine accel=kvm -cpu host -smp 4 -m 4096 \
        -nographic -no-reboot -serial mon:stdio \
        -kernel ${build.kernel} -initrd ${build.initrd}/initrd \
        -append "${toString config.boot.kernelParams} init=${build.toplevel}/init $VM_PARAMS" \
        -virtfs local,path=/nix/store,security_model=none,mount_tag=store,readonly=on \
        -device virtio-rng-pci -nic user,model=virtio-net-pci \
        -drive file="$1",if=none,id=luks,format=raw -device virtio-blk-pci,drive=luks,serial=luksroot
    '';

    systemd.services.probe = {
      restartIfChanged = false;
      description = "Say how the machine is, and turn it off";
      wantedBy = ["multi-user.target"];
      after = ["multi-user.target"];
      serviceConfig.Type = "idle";
      path = with pkgs; [bash gawk gnused iproute2 iputils kmod pamtester socat util-linux];
      script = ''
        set +e
        sleep 30
        exec >/dev/ttyS0 2>&1
        echo "PROBE state=$(systemctl is-system-running)"
        systemctl --failed --no-legend --plain | sed 's/^/PROBE failed /'
        for s in login kde physlock; do
          echo right | pamtester $s jack authenticate acct_mgmt >/dev/null 2>&1 && echo "PROBE pam $s right ok" || echo "PROBE pam $s right REFUSED"
          echo wrong | pamtester $s jack authenticate >/dev/null 2>&1 && echo "PROBE pam $s wrong ACCEPTED" || echo "PROBE pam $s wrong refused"
        done
        echo "PROBE sessions $(loginctl list-sessions --no-legend | tr -s ' ' | tr '\n' ';')"
        loginctl list-sessions --no-legend | tr -s " " | sed "s/^/PROBE session /"
        echo "PROBE luks unlocked in initrd: $(test -e /run/unlocked && echo yes) $(ls -l /dev/mapper/root | grep -o 'root ->.*')"
        echo "PROBE cmdline $(cat /proc/cmdline | tr ' ' '\n' | grep -E '^lsm|^consoleblank' | tr '\n' ' ') lsm=$(cat /sys/kernel/security/lsm)"
        echo "PROBE swap $(swapon --show --noheadings | tr -s ' ') locale=$(systemctl show-environment | grep -c LOCALE)"
        echo "PROBE tools $(for t in man modprobe nft hx nu git fusermount3; do PATH=/run/wrappers/bin:/run/current-system/sw/bin:/etc/profiles/per-user/jack/bin type -P $t >/dev/null && echo -n "$t " || echo -n "NO-$t "; done)"
        mv /run/secrets/rendered/shadow /run/hidden && systemctl restart shadow 2>/dev/null
        echo right | pamtester login jack authenticate >/dev/null 2>&1 && echo "PROBE login survives without sops" || echo "PROBE login LOST without sops"
        echo "PROBE etc $(findmnt -no OPTIONS /etc | cut -d, -f1) $(touch /etc/x 2>&1 | grep -o 'Read-only.*')"
        echo "PROBE shadow $(stat -Lc '%a %U:%G' /etc/shadow) jack=$(id jack)"
        echo "PROBE machine-id $(cat /etc/machine-id | cut -c1-6) home=$(stat -c '%a %U:%G' /home/jack) linger=$(loginctl show-user jack -p Linger --value)"
        systemd-tmpfiles --create 2>&1 | head -5 | sed 's/^/PROBE tmpfiles /'
        journalctl -b -p err --no-pager -o cat | sort | uniq -c | sort -rn | head -25 | sed 's/^/PROBE err /'
        for i in $(seq 3); do ip -4 -br addr show scope global | sed 's/^/PROBE addr /'; break; done
        seg() { # name subnet
          ip netns add $1-far; ip link add $1 type veth peer name far netns $1-far
          ip addr add 10.$2.0.1/24 dev $1; ip link set $1 up
          ip -n $1-far addr add 10.$2.0.2/24 dev far; ip -n $1-far link set far up
        }
        systemctl stop tailscaled; ip link del tailscale0 2>/dev/null; seg tailscale0 92 2>&1 | sed "s/^/PROBE seg /"; seg wan0 93
        for port in 7296 9999; do socat TCP-LISTEN:$port,fork,reuseaddr OPEN:/dev/null & done; sleep 3
        for hop in "tailscale0 92" "wan0 93"; do set -- $hop
          for port in 7296 9999; do
            ip netns exec $1-far timeout 2 socat -u OPEN:/dev/null TCP:10.$2.0.1:$port && r=open || r=blocked
            echo "PROBE firewall $1 port $port $r"
          done
          ip netns exec $1-far ping -c1 -W2 10.$2.0.1 >/dev/null && echo "PROBE ping $1 ok" || echo "PROBE ping $1 no"
        done
        echo "PROBE user manager $(systemctl is-active user@1000)"
        systemctl --user -M jack@ --failed --no-legend --plain | sed 's/^/PROBE user-failed /'
        run0 --user=jack --pipe ${pkgs.bash}/bin/sh -c 'echo "PROBE run0 as $(${pkgs.coreutils}/bin/id -un) loginuid=$(${pkgs.coreutils}/bin/cat /proc/self/loginuid)"' || echo "PROBE run0 failed"
        systemd-analyze | sed 's/^/PROBE /'
        for u in $(systemctl --failed --no-legend --plain | cut -d' ' -f1); do journalctl -b -u $u --no-pager -o cat | tail -6 | sed "s/^/PROBE log $u: /"; done
        echo "PROBE root $(findmnt -no FSTYPE,SOURCE /)"
        if [ -n "${toString config.vm.next}" ]; then
          ${toString config.vm.next}/bin/switch-to-configuration test 2>&1 | sed 's/^/PROBE switch /'
          echo "PROBE switched etc=$(cat /etc/switched) id=$(cat /etc/machine-id | cut -c1-6) mounts=$(findmnt -rn /etc | wc -l) system=$(readlink /run/current-system | cut -c45-60) state=$(systemctl is-system-running)"
          systemctl --failed --no-legend --plain | sed 's/^/PROBE failed after /'
          echo right | pamtester login jack authenticate >/dev/null 2>&1 && echo "PROBE login works after switch"
        fi
        echo "PROBE done"
        systemctl poweroff
      '';
    };
  };
}
