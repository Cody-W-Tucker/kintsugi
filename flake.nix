{
  description = "Kintsugi: say what your system should do for you, and an agent mends it when it slips";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
    # nixperf: ignore[PERF078]
    kiwari = {
      url = "github:Cody-W-Tucker/kiwari";
      inputs = {
        nixpkgs.follows = "nixpkgs";
      };
    };
  };

  outputs =
    { self, ... }@inputs:

    let
      inherit (inputs.nixpkgs) lib;
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      bloodFor = import ./nix/blood.nix;
      kintsugiBin = import ./nix/kintsugi-bin.nix;
      kin = import ./nix/kin;
      protocols = import ./nix/protocols;
      protocolsCheck = import ./nix/checks/protocols.nix;
      coverageCheck = import ./nix/checks/coverage.nix;
      workaroundsCheck = import ./nix/checks/workarounds.nix;
      probesCheck = import ./nix/checks/probes.nix;
      perSystem = lib.genAttrs supportedSystems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
          blood = bloodFor { inherit pkgs; };
          kintsugi = kintsugiBin { inherit pkgs blood; };
          formatter = pkgs.treefmt.withConfig {
            runtimeInputs = [
              pkgs.nixfmt
              pkgs.shfmt
            ];
            settings = {
              on-unmatched = "info";
              formatter = {
                nixfmt = {
                  command = "nixfmt";
                  includes = [ "*.nix" ];
                };
                shfmt = {
                  command = "shfmt";
                  options = [
                    "--write"
                    "--indent"
                    "2"
                    "--case-indent"
                  ];
                  includes = [
                    "*.sh"
                    "*.bash"
                  ];
                };
              };
            };
          };
        in
        {
          inherit formatter;

          packages = {
            inherit kintsugi;
            turn-check = inputs.kiwari.packages.${system}.turn-check;
            skills = inputs.kiwari.packages.${system}.kiwari;
            kin = kin { inherit pkgs kintsugi; };
            package-conflict = (protocols { inherit pkgs kintsugi; }).package-conflict;
          };

          checks = {
            kiwari = pkgs.runCommandLocal "kiwari-lint" { } ''
              cd ${self}
              ${inputs.kiwari.packages.${system}.lint}/bin/lint
              touch $out
            '';
            formatting = formatter.check self;
            docs = pkgs.runCommandLocal "docs" { } ''
              cd ${self}
              ${inputs.kiwari.packages.${system}.kiwari}/bin/kiwari docs check
              touch $out
            '';
            coverage = coverageCheck { inherit pkgs; };
            workarounds = workaroundsCheck { inherit pkgs; };
            probes = probesCheck { inherit pkgs; };
            protocols = protocolsCheck { inherit pkgs; };
          };

          devShells.default = pkgs.mkShellNoCC {
            shellHook = ''
              ${inputs.kiwari.packages.${system}.tools}/bin/kiwari open bash blood nix
              bash ${./nix/link-skills.sh} ${blood}/bin/share/skill
            '';

            packages = [
              blood
              pkgs.clang
              inputs.kiwari.packages.${system}.tools
              pkgs.deadnix
              pkgs.nix-tree
              pkgs.nixd
              pkgs.cachix
              pkgs.nixfmt
              pkgs.statix
              pkgs.vulnix
            ];
          };
        }
      );
      output = name: lib.mapAttrs (_: outputs: outputs.${name}) perSystem;
      packages = output "packages";
      skillEntries = builtins.readDir ./skills;
      skills = lib.mapAttrs (name: _: ./skills + "/${name}") (
        lib.filterAttrs (_: type: type == "directory") skillEntries
      );
    in
    {
      inherit packages skills;
      checks = output "checks";
      devShells = output "devShells";
      formatter = output "formatter";
      nixosModules.default = ./nix/kintsugi.nix;
      nixosModules.needs = ./nix/needs.nix;
      nixosModules.workarounds = ./nix/workarounds.nix;
      homeManagerModules.kin = import ./nix/kin/home-manager.nix {
        inherit packages skills;
      };
      homeManagerModules.needs = ./nix/needs.nix;
      homeManagerModules.workarounds = ./nix/workarounds.nix;
    };
}
