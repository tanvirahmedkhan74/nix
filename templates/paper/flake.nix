# Copy this folder into any new PhD paper repo and run: direnv allow
# Recreates your exact LaTeX + Typst + Python/uv plotting environment years later!
{
  description = "Reproducible PhD paper environment (LaTeX + Typst + Python plotting)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };
      tex = pkgs.texliveMedium.withPackages (ps: with ps; [
        latexmk
        biblatex
        biber
        ieeetran
        acmart
        siunitx
        cleveref
        pgfplots
        caption      # Also provides subcaption.sty
        multirow
        algorithm2e
        algorithmicx
        csquotes
        todonotes
        enumitem
        mathtools
      ]);
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          tex
          pkgs.tectonic
          pkgs.typst
          pkgs.tinymist
          pkgs.pandoc
          pkgs.uv
          pkgs.python3
          pkgs.gnumake
        ];
      };
    };
}
