# haskell-language-serverと同じビルド計画のHaskellのツールです。
final: _prev:
let
  inherit (import ../lib/versions.nix) ghc-version hls-version;
  # haskell.nixのtoolsで参照されるhaskell-language-server。
  tool-haskell-language-server =
    final.haskell-nix.tool ghc-version "haskell-language-server"
      hls-version;
in
{
  # nixpkgsとhaskell-language-serverの対応バージョンが異なる場合があるため、
  # hlsからパッケージを取ってくる。
  inherit (tool-haskell-language-server.project.hsPkgs.fourmolu.components.exes) fourmolu;
  inherit (tool-haskell-language-server.project.hsPkgs.hlint.components.exes) hlint;
  # エディタは`haskell-language-server-wrapper`という名前でHLSを起動します。
  # HLS本来のwrapperはプロジェクトのGHCのバージョンを調べて、
  # `PATH`にある対応するHLSを起動するので、
  # `flake.variants`のシェルでもそのシェルのHLSが使われます。
  inherit (tool-haskell-language-server.project.hsPkgs.haskell-language-server.components.exes)
    haskell-language-server-wrapper
    ;
}
