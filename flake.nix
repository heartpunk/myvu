{
  description = "MYVU design checks";
  inputs.ifrl.url = "github:heartpunk/ifrl/e976728d8d315092bd9ada34cb7f0c70639ba284";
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
        in {
          default = pkgs.mkShell {
            packages = [
              pkgs.ruff
              (pkgs.python312.withPackages (ps: [ ps.coverage ps.cosmic-ray ]))
            ];
          };
        });
  };
}
