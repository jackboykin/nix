{pkgs, ...}: let
  explanation = "Zed is managed by Nix.";
in {
  environment.systemPackages = [pkgs.zed-editor];

  launchd.user = {
    envVariables.ZED_UPDATE_EXPLANATION = explanation;

    agents.zed-update-explanation.serviceConfig = {
      ProgramArguments = ["/bin/launchctl" "setenv" "ZED_UPDATE_EXPLANATION" explanation];
      RunAtLoad = true;
    };
  };
}
