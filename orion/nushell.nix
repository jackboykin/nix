{pkgs, ...}: {
  nushell.autoload."20-orion" = pkgs.writeText "orion.nu" ''
    alias nb = nh os boot
    alias np = run0 systemctl start winnow
    def nbu [] { nup; nh os boot }

    $env.config.hooks.pre_execution = ($env.config.hooks.pre_execution? | default [] | append {||
      let door = $"/views/('/views/current' | path expand | path basename)/door"
      $env.PATH = ($env.PATH | where {|dir| not ($dir | str ends-with "/door")} | each {|dir| if $dir == "/usr/bin" {[$door $dir]} else {$dir}} | flatten)
    })
  '';
}
