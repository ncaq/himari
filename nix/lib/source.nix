# Haskellのビルドに渡すソースです。
# 引数はnixpkgsの`lib`です。
lib:
let
  # himariのパッケージのビルドに必要なファイルです。
  # 関係ないファイル(.editorconfig, .githubなど)の変更で内部derivationのhashが動き、
  # キャッシュミスが発生するのを避ける。
  himariFiles = [
    # dir
    ../../example
    ../../src
    ../../test
    # file
    ../../himari.cabal
    # license-file
    ../../LICENSE
    # extra-source-files
    ../../.hlint.yaml
    # extra-doc-files
    ../../CHANGELOG.md
    ../../README.md
  ];
in
{
  # himariのパッケージだけのソースです。
  # nixpkgsやstackageでhimariだけをビルドする時に使います。
  # toolのパッケージを含めないので、
  # toolを変更してもこれらのビルドのキャッシュは無効になりません。
  cabalFileset = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions himariFiles;
  };
  # `cabal.project`に書いたパッケージを全て含むソースです。
  # haskell.nixのプロジェクトに使います。
  projectFileset = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions (
      himariFiles
      ++ [
        ../../cabal.project
        ../../tool/check-cabal
        ../../tool/check-config
        ../../tool/format-cabal
        ../../tool/update-config
      ]
    );
  };
}
