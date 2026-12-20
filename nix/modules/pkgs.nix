# `perSystem`の各モジュールに渡すnixpkgsです。
{ inputs, lib, ... }:
{
  perSystem =
    { system, ... }:
    {
      _module.args = {
        # 開発とCIで使うnixpkgsです。
        # 利用側に提供するoverlayも当てて、
        # `himari-nixpkgs`をそのoverlay越しに組みます。
        pkgs = import inputs.nixpkgs {
          inherit system;
          overlays = import ../overlays { inherit (inputs) haskellNix; } ++ [
            (import ../lib/nixpkgs-overlay.nix lib)
          ];
          inherit (inputs.haskellNix) config;
        };
        # overlayを当てない通常のnixpkgsです。
        # 利用側の設定ファイル関数は、利用側の環境に近いこのnixpkgsで検査します。
        nixpkgsPackages = inputs.nixpkgs.legacyPackages.${system};
      };
    };
}
