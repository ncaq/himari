# himariを足すoverlayを、nixpkgsの全てのHaskellパッケージセットに当てるoverlayを作ります。
# 引数のnixpkgsの`lib`は、`haskellOverlay`と同じものを渡します。
#
# `haskellPackages`も全てのHaskellパッケージセットの1つです。
# `haskellPackages.extend`で当てると、
# 後のoverlayが`haskellPackages`を別のGHCのパッケージセットに差し替えた時にhimariが消えます。
# nixpkgsは`haskell.packageOverrides`を全てのパッケージセットに適用するので、
# 既存の値と合成すれば他のoverlayとの順番に左右されません。
lib: final: prev: {
  haskell = prev.haskell // {
    packageOverrides = final.lib.composeExtensions prev.haskell.packageOverrides (
      import ./haskell-overlay.nix lib
    );
  };
}
