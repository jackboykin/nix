{
  lib,
  pkgs,
  ...
}: {
  users.users.jack.packages = [pkgs.zoxide];

  nushell.autoload."20-zoxide" = pkgs.runCommand "zoxide.nu" {} ''
    ${lib.getExe pkgs.zoxide} init nushell > $out
    cat >> $out <<'EOF'
    def --env --wrapped z [...rest: directory] {
      let hit = match $rest {
        [$arg] if ($arg | path expand | path type) != dir => (^zoxide query --list --exclude $env.PWD | lines | where ($it | path basename | str lowercase) == ($arg | str lowercase))
        _ => []
      }
      if ($hit | is-empty) { __zoxide_z ...$rest } else { cd $hit.0 }
    }
    EOF
  '';
}
