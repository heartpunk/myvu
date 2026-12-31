{
  description = "MYVU design checks";
  inputs.ifrl.url = "github:heartpunk/ifrl/5f67049576962b25e664515a1b1db4b8dc6eeb24";
  inputs.nixpkgs.follows = "ifrl/nixpkgs";

  outputs = { ifrl, nixpkgs, ... }: {
    devShells = nixpkgs.lib.genAttrs
      [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ]
      (system:
        let
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ ifrl.overlays.cosmic-ray ];
          };
          python = pkgs.python312.withPackages (ps: [ ps.coverage ps.cosmic-ray ]);
          bazel = import "${ifrl}/nix/bazel.nix" { inherit pkgs; };
        in {
          default = pkgs.mkShell {
            IFRL_SRC = ifrl.outPath;
            IFRL_NIX_PYTHON_ROOT = python;
            IFRL_NIX_PYTHON_RUNTIME = pkgs.python312;
            packages = [ bazel pkgs.git pkgs.ruff python ];
          };
        });
  };
}
