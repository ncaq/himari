# Dhallソースから`.hlint.yaml`などを生成・検査する`generate-hlint`の出力です。
{
  perSystem =
    { pkgs, config, ... }:
    let
      # Dhallソースから`.hlint.yaml`を生成・検査するHaskell製のコマンド。
      # Dhallの評価からYAMLの書き出しや差分の表示まで、
      # 生成の流れは全てこのコマンドの中で行います。
      # `cabal.project`には含めずnixpkgsの`haskellPackages`でビルドします。
      # Hackageのdhallとdhall-jsonはaesonなどの上限が古く、
      # himariと同じビルド計画に入れると依存解決ができないためです。
      # dhallはtemplate-haskellの上限でGHC 9.14にも対応していません。
      # nixpkgsは上限を緩めてビルドできるものを提供しています。
      # 依存のhimariには、
      # overlayで足した`himari-nixpkgs`と同じものがパッケージセットから選ばれます。
      # `nix flake check`でビルドするものをそのまま使うので、
      # nixpkgs版のhimariを2回コンパイルすることはありません。
      # himariのテストは`.hlint.yaml`を読むので、
      # テストが通らない状態では`generate-hlint`をビルドできません。
      # Dhallのルールとそれを期待するテストを両方変える時は、
      # 先にDhallだけを変えて`.hlint.yaml`を再生成してからテストを変えてください。
      generate-hlint-unwrapped =
        pkgs.haskellPackages.callCabal2nix "generate-hlint" ../../tool/generate-hlint
          { };
      # nixpkgsのDhall Preludeをキャッシュとして渡した`generate-hlint`。
      # Dhallはハッシュ付きのimportをまずキャッシュから探すので、
      # `prelude.dhall-lang.org`にアクセスせずサンドボックスの中でも生成できます。
      # `hlint/Prelude.dhall`のimportのバージョンとハッシュは、
      # nixpkgsの`dhallPackages.Prelude`と一致させる必要があります。
      # ずれている場合は通信を試みずに原因の分かるメッセージで失敗します。
      # `generate-hlint`は生成したYAMLを`nix fmt`と同じtreefmtで整形するので一緒に渡します。
      generate-hlint = import ../lib/wrapper.nix pkgs {
        name = "generate-hlint";
        package = generate-hlint-unwrapped;
        args = [
          "--dhall-cache"
          "${pkgs.dhallPackages.Prelude}/.cache/dhall"
        ];
        path = [ config.treefmt.build.wrapper ];
      };
    in
    {
      packages = { inherit generate-hlint; };

      # `generate-hlint`はhaskell.nixのプロジェクトに含められないので、
      # appは自動では定義されず、ここで定義する必要があります。
      apps.generate-hlint = {
        type = "app";
        meta.description = "Generate .hlint.yaml from Dhall source";
        # カレントディレクトリから上に向かってプロジェクトルートを探して書き出します。
        # `nix flake check`の検査と同じコマンドで生成することになります。
        program = pkgs.lib.getExe generate-hlint;
      };

      # `generate-hlint`が生成するファイルが、生成元と一致することを検査します。
      # Dhallソースの変更やバージョンの更新の後に再生成を忘れた場合に失敗します。
      checks.generated-files-up-to-date =
        pkgs.runCommand "generated-files-up-to-date"
          {
            nativeBuildInputs = [ generate-hlint ];
            # prettierは`.editorconfig`を読んで行の長さなどを決めるので、
            # リポジトリで実行した時と同じ結果になるように含めます。
            # `flake.nix`はtreefmtがプロジェクトルートを見つける目印として必要です。
            src = pkgs.lib.fileset.toSource {
              root = ../..;
              fileset = pkgs.lib.fileset.unions [
                ../../.editorconfig
                ../../.hlint.yaml
                ../../README.md
                ../../flake.nix
                ../../fourmolu.yaml
                ../../himari.cabal
                ../../hlint
              ];
            };
          }
          ''
            generate-hlint --project-root "$src" --check
            touch "$out"
          '';
    };
}
