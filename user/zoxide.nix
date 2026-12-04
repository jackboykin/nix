{
  lib,
  pkgs,
  ...
}: {
  users.users.jack.packages = [pkgs.zoxide];

  nushell.autoloads = [
    (pkgs.runCommand "zoxide-nushell" {} ''
      mkdir -p $out/share/nushell/vendor/autoload
      ${lib.getExe pkgs.zoxide} init nushell > $out/share/nushell/vendor/autoload/20-zoxide.nu
      cat >> $out/share/nushell/vendor/autoload/20-zoxide.nu <<'EOF'
      def --env --wrapped z [...rest: directory] {
        let hit = match $rest {
          [$arg] if ($arg | path expand | path type) != dir => (^zoxide query --list --exclude $env.PWD | lines | where ($it | path basename | str lowercase) == ($arg | str lowercase))
          _ => []
        }
        if ($hit | is-empty) { __zoxide_z ...$rest } else { cd $hit.0 }
      }
      EOF
    '')
  ];
}
