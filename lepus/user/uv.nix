{pkgs, ...}: let
  toml = pkgs.formats.toml {};
in {
  users.users.jack.packages = [pkgs.uv-release];

  castle.links.".config/uv/uv.toml" = toml.generate "uv.toml" {
    python-downloads = "never";
    python-preference = "only-system";
  };
}
