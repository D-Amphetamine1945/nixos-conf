{
  description = "NixOS-Desktop: Hyprland, Rosé-Pine-Theme, Privacy-Setup";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Secure Boot (modules/boot/secureboot.nix)
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      home-manager,
      sops-nix,
      lanzaboote,
      ...
    }@inputs:
    let
      # ── Zentrale Einstellungen ────────────────────────────────────────
      username = "nixuser"; # ANPASSEN: dein Linux-Benutzername
      hostname = "nixbox"; # ANPASSEN: Rechnername
      system = "x86_64-linux";
      # ──────────────────────────────────────────────────────────────────

      palette = import ./theme/rose-pine.nix;
      specialArgs = {
        inherit
          inputs
          username
          hostname
          palette
          ;
      };
    in
    {
      nixosConfigurations.${hostname} = nixpkgs.lib.nixosSystem {
        inherit specialArgs;
        modules = [
          ./hosts/desktop
          sops-nix.nixosModules.sops
          lanzaboote.nixosModules.lanzaboote
          home-manager.nixosModules.home-manager
          {
            home-manager = {
              useGlobalPkgs = true;
              useUserPackages = true;
              backupFileExtension = "hm-backup";
              extraSpecialArgs = specialArgs;
              users.${username} = import ./home;
            };
          }
        ];
      };

      formatter.${system} = nixpkgs.legacyPackages.${system}.nixfmt;
    };
}
