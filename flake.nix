{
  inputs = {
    nixpkgs.url = "https://flakehub.com/f/DeterminateSystems/nixpkgs-weekly/0.1";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    nix-bitcoin.url = "github:fort-nix/nix-bitcoin/release";

    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";

    # Strata, a keyboard-first file manager (https://github.com/lgse/strata):
    # a git clone of the release tag, built against this nixpkgs.
    strata.url = "git+https://github.com/lgse/strata?ref=refs/tags/v1.2.2";
    strata.inputs.nixpkgs.follows = "nixpkgs";

    # Serpantinum, a Quickshell desktop shell
    # (https://github.com/ilyamiro/serpantinum), in niri on pc: a git clone of
    # the release tag, built against this nixpkgs. Ski, its file manager, is a
    # source-only input, cloned at the revision its own lock pins. Its
    # wallpapers input isn't used by anything this config takes from it (pc
    # uses the repo's own wallpapers/), so it points at this flake instead of
    # being downloaded.
    serpantinum.url = "git+https://github.com/ilyamiro/serpantinum?ref=refs/tags/v2.7.2";
    serpantinum.inputs.nixpkgs.follows = "nixpkgs";
    serpantinum.inputs.ski.follows = "serpantinum-ski";
    serpantinum.inputs.serpantinum-wallpapers.follows = "";
    serpantinum-ski.url = "git+https://github.com/ilyamiro/Ski?rev=13cf910797e87808fd418999db91c0a1dbae99b0&shallow=1";
    serpantinum-ski.flake = false;

    # nix-darwin, for the work MacBook (pro14.nix). Its branch must match the
    # nixpkgs release (lib.version): nix-darwin-YY.MM for YY.MM, master for
    # the one after the latest release.
    nix-darwin.url = "git+https://github.com/nix-darwin/nix-darwin?ref=nix-darwin-26.11&shallow=1";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    # Builds the Dygma Sonsei's ZMK firmware (zmk/).
    zmk-nix.url = "github:lilyinstarlight/zmk-nix";
    zmk-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
    ...
  } @ inputs: let
    system = "x86_64-linux";

    pkgs = import nixpkgs {
      inherit system;
    };

    username = "darksome";

    specialArgs = {
      inherit inputs username;
    };
    extraSpecialArgs = specialArgs;
  in {
    nixosConfigurations = {
      # The existing install, with its original partitions.
      x16 = nixpkgs.lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          ./nixos/x16.nix
          ./nixos/x16-legacy-fs.nix
        ];
      };

      # x16 on a disk partitioned by disko. Install this one from the installer
      # ISO with `install-nixos`.
      x16-disko = nixpkgs.lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          ./nixos/x16.nix
          inputs.disko.nixosModules.disko
          ./nixos/disko.nix
        ];
      };

      # Desktop PC (Ryzen 9 9950X3D, RX 9070 XT), on a disk partitioned by
      # disko. Install it from the installer ISO with `install-nixos`.
      pc = nixpkgs.lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          ./nixos/pc.nix
          inputs.disko.nixosModules.disko
          ./nixos/disko.nix
        ];
      };

      # Small disko host for the installer VM test (tests/installer.nix).
      installer-test = nixpkgs.lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          inputs.disko.nixosModules.disko
          ./tests/installer-test-host.nix
        ];
      };

      installer = nixpkgs.lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
          ./nixos/installer
        ];
      };
    };

    packages = let
      # The Dygma Sonsei's ZMK firmware and flasher (zmk/firmware.nix):
      # nix build .#sonsei-firmware, or nu zmk/flash.nu to build and flash.
      sonsei = sys:
        nixpkgs.legacyPackages.${sys}.callPackage ./zmk/firmware.nix {
          zmk-nix = inputs.zmk-nix.legacyPackages.${sys};
        };
    in {
      ${system} =
        {
          # nix build .#installer-iso
          installer-iso = self.nixosConfigurations.installer.config.system.build.isoImage;
        }
        // sonsei system;

      # The Mac the keyboard is also used with.
      aarch64-darwin = sonsei "aarch64-darwin";
    };

    # Boot the ISO in a VM, install a test host and boot it: nix flake check
    checks.${system} = {
      installer = import ./tests/installer.nix {
        inherit pkgs username;
        inherit (self.nixosConfigurations) installer;
      };
    };

    homeConfigurations = {
      core = home-manager.lib.homeManagerConfiguration {
        inherit pkgs extraSpecialArgs;
        modules = [./home-manager/core.nix];
      };

      x16 = home-manager.lib.homeManagerConfiguration {
        inherit pkgs extraSpecialArgs;
        modules = [./home-manager/desktop.nix];
      };
    };
    
    # Work MacBook Pro 14: darwin-rebuild switch --flake ~/config#pro14
    darwinConfigurations.pro14 = inputs.nix-darwin.lib.darwinSystem {
      specialArgs = {inherit inputs username;};
      modules = [
        home-manager.darwinModules.home-manager
        ./pro14.nix
      ];
    };

    formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.alejandra;

    devShells.x86_64-linux.default = pkgs.mkShell {
      buildInputs = with pkgs; [
        pmbootstrap
      ];
    };
  };
}
