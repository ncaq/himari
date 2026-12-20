# 開発に使うGHCとツールのバージョンです。
let
  # `cabal.project`の`with-compiler`で指定したGHCバージョンを尊重し、
  # 対応するnixpkgsのパッケージセットを選択します。
  # こうすることでGHCバージョンの管理が`cabal.project`に一元化されます。
  cabalHaskellGhcVersion =
    let
      m = builtins.match ".*with-compiler:[[:space:]]*ghc-([0-9.]+).*" (
        builtins.readFile ../../cabal.project
      );
    in
    if m == null then throw "cabal.projectにwith-compilerが見つかりません" else builtins.head m;
in
{
  ghc-version = "ghc${builtins.replaceStrings [ "." ] [ "" ] cabalHaskellGhcVersion}";
  cabal-version = "3.16.1.0";
  # treefmtと開発環境のcabal-gildを揃えるために、ここで一緒に管理します。
  cabal-gild-version = "1.6.0.4";
  hls-version = "2.13.0.0";
}
