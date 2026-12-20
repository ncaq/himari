# このリポジトリの開発とCIで使うnixpkgsに当てるoverlayです。
# 利用側には提供しません。
{ haskellNix }:
[
  haskellNix.overlay
  (import ./haskell-tools.nix)
  (import ./project.nix)
  (import ./stackage.nix)
  (import ./changelog-lint.nix)
  (import ./nix-fast-build.nix)
]
