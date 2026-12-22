# `cabal.project`をhaskell.nixでビルドするプロジェクトです。
final: prev:
let
  inherit (import ../lib/versions.nix)
    ghc-version
    cabal-version
    cabal-gild-version
    hls-version
    ;
in
{
  project = final.haskell-nix.cabalProject' {
    src = (import ../lib/source.nix final.lib).projectFileset;
    # `flake.variants`の各variantは、
    # `compiler-nix-name`を通常の優先度で指定して別のGHCバージョンに上書きします。
    # このオプションの型は`str`なので、
    # こちらも通常の優先度で書くと異なる値の定義が衝突します。
    # そのため`mkDefault`で優先度を下げておきます。
    compiler-nix-name = final.lib.mkDefault ghc-version;
    modules = [
      # `nix flake check`レベルではcabalの警告をエラーとして扱います。
      # ライブラリの問題ない範囲の不一致とか考えるとcabalの警告はエラーにしないべきですが、
      # CIでは通したくないので警告も含めてエラーにします。
      # 注意点としてsrcやtestはビルドされますが、
      # executableであるappはビルドされません。
      # 「appはエントリーポイントとしてのみ使う」習慣を守っていれば、
      # 問題にはならないはずです。
      (
        { lib, config, ... }:
        {
          # パッケージたちをハードコーディングすると変更忘れが発生するので、
          # `config.package-keys`で取得。
          options.packages = lib.genAttrs config.package-keys (
            _name:
            lib.mkOption {
              type = lib.types.submodule (
                { config, lib, ... }:
                # `cabal.project`に`source-repository-package`などで書かれていたりする、
                # 外部パッケージは変更したくないので、
                # `isProject`でフィルタリングしています。
                lib.mkIf config.package.isProject {
                  # この書き方で上書きではなく追加として扱われる。
                  ghcOptions = [ "-Werror" ];
                }
              );
            }
          );
        }
      )
      # Gitのリポジトリを作って試すテストにgitを渡します。
      {
        packages = {
          format-cabal.components.tests.format-cabal-test.build-tools = [ final.buildPackages.git ];
          update-config.components.tests.update-config-test.build-tools = [ final.buildPackages.git ];
        };
      }
    ];
    # `ghc-version`だけではなく、
    # `variants`で定義したGHCバージョンも`nix flake check`で自動的にテストされます。
    # ただしGHC 9.14以降は例外で、
    # テストを外してライブラリとexampleのビルドだけを検査しています。
    # 個別ビルド: `nix build .#ghc9103:himari:lib:himari`
    # サポート方針としてはサポートできるものは基本的にサポートしていきます。
    # あまりにも古かったり、ビルドが何かしらの問題で出来ないものは除外します。
    # haskell.nixが持つGHCの中にはCIの対象外のものがあり、
    # それらは`cache.zw3rk.com`に無いのでソースからビルドします。
    # CIの対象のGHCは以下の表で確認できます。
    # https://github.com/ican-group/haskell.nix#compiler-ci-status
    flake.variants =
      let
        # hlintがまだ対応していないGHCのvariantです。
        withoutTests = compiler-nix-name: {
          inherit compiler-nix-name;
          # テストのビルドツールのhlintがGHC 9.14にまだ対応していないので、
          # ライブラリとexampleのビルドだけを検査します。
          # hlint 3.10が依存する`ghc-lib-parser`は`base <4.22`を要求します。
          # hlintのGHC 9.14対応がリリースされたら、
          # `configureArgs`は外せます。
          # https://github.com/ndmitchell/hlint/pull/1673
          # https://github.com/ndmitchell/hlint/pull/1713
          configureArgs = "--disable-tests --disable-benchmarks";
          # haskell-language-serverなどもGHC 9.14に対応していないので、
          # 開発には使わないこのvariantのシェルからはツールを外します。
          # `nix flake check`はシェルも評価するので、
          # 外さないとツールの依存解決で失敗します。
          shell.tools = final.lib.mkForce { };
        };
      in
      {
        ghc9102.compiler-nix-name = "ghc9102"; # GHC 9.10.2
        ghc9103.compiler-nix-name = "ghc9103"; # GHC 9.10.3
        # GHC 9.12.1と9.12.2はCIの対象外で、
        # ソースからのビルドもhaddockのリンクで失敗するため除外します。
        # ブートストラップに使うGHC 9.8.4のRTSと`ghc_unique_counter64`が多重定義になります。
        ghc9123.compiler-nix-name = "ghc9123"; # GHC 9.12.3
        # 9.12.4はデフォルト選択なので省略。
        ghc9141 = withoutTests "ghc9141"; # GHC 9.14.1
        ghc9142 = withoutTests "ghc9142"; # GHC 9.14.2
        # stable-haskellのGHC 9.14です。
        # haskell.nixはこのGHCではv2のビルダーを既定で使います。
        ghc914-sh = withoutTests "ghc914-sh";
        # 開発中のGHC 9.15のスナップショットの`ghc915`は、
        # ソースからのビルドが`configure`で失敗するため除外します。
        # ブートストラップにGHC 9.10以降を要求しますが、
        # haskell.nixは9.8.4を渡します。
      };
    shell = {
      tools = {
        cabal = cabal-version;
        cabal-gild = cabal-gild-version; # treefmtで管理されているが広く使えるように。
        haskell-language-server = hls-version;
        implicit-hie = "0.1.4.0";
      };
      # ランタイム依存。
      buildInputs = with prev; [
        # treefmtで指定したプログラムの単体版。
        actionlint
        deadnix
        editorconfig-checker
        final.changelog-lint
        fourmolu
        hlint
        nixfmt
        prettier
        shellcheck
        shfmt
        statix
        typos
        zizmor

        # GitHub関連ツール。
        gh

        # Nix関連ツール。
        final.nix-fast-build-wrapper

        # Dhall関連ツール。
        dhall
        dhall-docs
        dhall-lsp-server
        dhall-yaml

        # Haskell関連ツール。
        parallel
        zlib # aesonを開発環境でビルド。

        # その他。
        yamllint

        final.haskell-language-server-wrapper
      ];
    };
  };
}
