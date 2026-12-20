# nixpkgsのHaskellパッケージセットにhimariを足すoverlayを作ります。
# 引数はnixpkgsの`lib`です。
lib: hfinal: _hprev: {
  himari = hfinal.callCabal2nix "himari" (import ./source.nix lib).cabalFileset { };
}
