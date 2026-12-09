{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (config.users.users.jack) home;
  grimoire = "${home}/core/grimoire";

  memory =
    lib.mapAttrsToList (repo: checkout: {
      dir = "${home}/${checkout}";
      file = "${grimoire}/${repo}/MEMORY.md";
    })
    config.claude.memory;

  models = (pkgs.formats.json {}).generate "models.json" {
    providers."llama.cpp".modelOverrides.qwen4 = {
      reasoning = true;
      thinkingLevelMap = {
        off = "off";
        minimal = null;
        low = "low";
        medium = null;
        high = "high";
        xhigh = "xhigh";
      };
      compat = {
        thinkingFormat = "openai";
        supportsReasoningEffort = true;
      };
    };
  };

  context = pkgs.writeText "context.ts" ''
    import { spawnSync } from "node:child_process";
    import { existsSync, readFileSync } from "node:fs";
    import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

    const memory: { dir: string; file: string }[] = ${builtins.toJSON memory};

    const run = (command: string, cwd: string): string =>
      spawnSync(command, { cwd, shell: true, encoding: "utf8", timeout: 10_000 }).stdout?.trim() ?? "";

    export default function (pi: ExtensionAPI) {
      let sections: Record<string, string> | undefined;

      pi.on("before_agent_start", async (event, ctx) => {
        if (!sections) {
          sections = {};
          const ago = run("${lib.getExe pkgs.ago}", ctx.cwd);
          if (ago) sections.ago = ago;
          const notes = memory.find((m) => ctx.cwd === m.dir || ctx.cwd.startsWith(`''${m.dir}/`));
          if (notes && existsSync(notes.file)) sections.memory = readFileSync(notes.file, "utf8");
        }
        Object.assign(event.systemPromptOptions.sections, sections);
      });
    }
  '';
in {
  users.users.jack.packages = [
    (pkgs.symlinkJoin {
      name = "pi";
      paths = [pkgs.pi-coding-agent];
      nativeBuildInputs = [pkgs.makeWrapper];
      postBuild = ''
        wrapProgram $out/bin/pi \
          --set-default LLAMA_BASE_URL http://127.0.0.1:8080 \
          --prefix PATH : ${lib.makeBinPath [pkgs.wl-clipboard]}
      '';
    })
  ];

  castle.links = {
    ".pi/agent/AGENTS.md" = "${grimoire}/rules.md";
    ".pi/agent/models.json" = models;
    ".pi/agent/settings.json" = "${grimoire}/pi.json";
    ".pi/agent/skills" = "${grimoire}/skills";
    ".pi/agent/extensions/context.ts" = context;
    ".pi/agent/extensions/quarry" = inputs.quarry;
  };
}
