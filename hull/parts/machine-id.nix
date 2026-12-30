_: {
  boot.initrd.systemd.services.machine-id = {
    description = "Give the sealed /etc the machine's own id";
    wantedBy = ["initrd-fs.target"];
    before = ["initrd-fs.target"];
    after = ["sysroot-etc.mount" "sysroot.mount"];
    requires = ["sysroot-etc.mount"];
    unitConfig.DefaultDependencies = false;
    serviceConfig.Type = "oneshot";
    script = ''
      id=/sysroot/var/lib/machine-id
      if [ ! -s "$id" ]; then
        mkdir -p /sysroot/var/lib
        old=$(cat /sysroot/.rw-etc/upper/machine-id 2>/dev/null) || true
        new=$(cat /proc/sys/kernel/random/uuid)
        echo "''${old:-''${new//-/}}" > "$id.new"
        chmod 444 "$id.new"
        mv "$id.new" "$id"
      fi
      mount --bind "$id" /sysroot/etc/machine-id
    '';
  };
}
