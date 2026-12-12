{
  config,
  lib,
  pkgs,
  ...
}:
let
  agentSkills = [
    "olafkfreund/nix-skills/skills/home-manager"
    "olafkfreund/nix-skills/skills/nix-darwin"
    "olafkfreund/nix-skills/skills/nix-workflow"
    "olafkfreund/nix-skills/skills/nix-language"
    "olafkfreund/nix-skills/skills/nixos-operations"
    "olafkfreund/nix-skills/skills/nixos-wiki"
    "olafkfreund/nix-skills/skills/nixpkgs-development"
    "olafkfreund/nix-skills/skills/microvm-nix"
    "AtomicMegaNerd/agent-skills/rcd-golang"
    "AtomicMegaNerd/agent-skills/rcd-go-task"
    "AtomicMegaNerd/agent-skills/rcd-golangci-lint"
    "vercel-labs/skills/skills/find-skills"
    "apple/container/skills/container"
    "github/awesome-copilot/skills/multi-stage-dockerfile"
    "khaneliman/khanelinix/modules/common/ai-tools/skills/lua-toolkit"
    # python-coder agent skills
    "astral-sh/agent-plugins/plugins/astral/skills/uv"
    "astral-sh/agent-plugins/plugins/astral/skills/ruff"
    "astral-sh/agent-plugins/plugins/astral/skills/ty"
    "percebus/ai-tooling/.agents/skills/python-foundational"
    "wshobson/agents/plugins/python-development/skills/python-testing-patterns"
    # react-coder agent skills
    "vercel-labs/agent-skills/skills/react-best-practices"
    "antfu/skills/skills/vite"
    "wshobson/agents/plugins/javascript-typescript/skills/typescript-advanced-types"
    "anthropics/skills/skills/webapp-testing"
  ];

  skillName = skill: lib.last (lib.splitString "/" skill);
in
{
  home.packages = [ pkgs.skills ];

  home.activation.installAgentSkills = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    export PATH="${
      lib.makeBinPath [
        pkgs.git
        pkgs.skills
      ]
    }:$PATH"

    ${lib.concatMapStrings (
      skill:
      let
        name = skillName skill;
        skillFile = "${config.home.homeDirectory}/.agents/skills/${name}/SKILL.md";
      in
      ''
        if [ ! -f ${lib.escapeShellArg skillFile} ]; then
          run echo "Installing skill: ${skill}"
          run skills add ${lib.escapeShellArg skill} --global --yes
        else
          run echo "Skill already installed: ${name}, skipping"
        fi
      ''
    ) agentSkills}

    run echo "Updating global skills"
    run skills update -g -y
  '';
}
