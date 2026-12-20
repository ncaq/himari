# 利用側に提供する、システムに依存しない出力です。
# `lib`はflake-partsがモジュールに渡すnixpkgsの`lib`です。
# このflakeの`nixpkgs`のinputを使わないので、
# 利用側はhimariのためにnixpkgs全体を取得せずに済みます。
# haskell.nixも評価しないので、利用側はGHCの取得や依存解決を待たずに使えます。
{ lib, ... }:
let
  configFilesLib = import ../lib/config-files.nix;
in
{
  # nixpkgsの`haskellPackages`でhimariを使うための出力です。
  # Haskellパッケージセットのoverlayにはflakeの標準の出力が無いので`lib`に置きます。
  # `haskellOverlays`のような独自の名前の出力は、
  # `nix flake check`が未知の出力として警告します。
  flake = {
    lib = {
      # nixpkgsのHaskellパッケージセットにhimariを足すoverlayです。
      # `haskellPackages.extend`などに渡して使います。
      haskellOverlay = import ../lib/haskell-overlay.nix lib;
      inherit (configFilesLib)
        configFiles
        mkConfigFilesCheck
        mkConfigFilesUpdate
        ;
    };
    # `haskellOverlay`をnixpkgsの全てのHaskellパッケージセットに当てるoverlayです。
    overlays.default = import ../lib/nixpkgs-overlay.nix lib;
  };
}
