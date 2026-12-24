{
  description = "A first project that uses caisson";

  inputs = {
    caisson.url = "github:nix-caisson/caisson";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # caisson takes the library of nixpkgs from the input named
    # nixpkgs-lib. This input follows the nixpkgs input, so the library
    # comes from the same nixpkgs checkout.
    nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs =
    inputs@{ caisson, ... }:
    let
      lib = caisson.lib.caisson.mkLib {
        # The pinned dependencies of the project and its identity, read
        # from the inputs of the flake.
        inherit (caisson.lib.caisson.pins.flake inputs)
          dependencies
          root
          ;

        # The name of the project: the namespace its lib overlays
        # contribute to (`lib.my-project`) and the name of the
        # configuration registered in configs/flake-parts/my-project.
        name = "my-project";

        # The systems the configurations are evaluated for.
        systems = [ "x86_64-linux" ];

        # The integrations of caisson join the library under
        # `lib.caisson`, and its modules join the module registry under
        # `caisson/<name>`.
        projects = dependencies: { inherit (dependencies) caisson; };

        # The registrations, read from the directories.
        inherit (caisson.lib.caisson.conventions ./.)
          modules
          configs
          libOverlays
          pkgOverlays
          ;
      };
    in
    lib.caisson.flake-parts.mkTopConfiguration { };
}
