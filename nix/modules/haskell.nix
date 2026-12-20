# haskell.nixのプロジェクトとstackage、nixpkgsでhimariをビルドする出力です。
{
  perSystem =
    { pkgs, config, ... }:
    let
      flake = pkgs.project.flake { };
    in
    {
      # `haskell.nix`の生成したパッケージとその他のものをまとめます。
      packages = flake.packages // {
        # CIから`nix run '.#nix-fast-build'`で実行できるようにします。
        nix-fast-build = pkgs.nix-fast-build-wrapper;
        # stackageのスナップショットでビルドしたhimariライブラリ。
        himari-stackage-nightly = pkgs.himari-stackage-projects.nightly.hsPkgs.himari.components.library;
        # nixpkgsの`haskellPackages`越しにhimariをビルド・テストする派生。
        # haskell.nixはCabalソルバーで依存解決するため柔軟だが、
        # 素のnixpkgsは1パッケージ1バージョン固定なので、
        # 依存パッケージのバージョン変動などでビルド・テストが失敗することがある。
        # nixpkgs越しでも壊れていないことを継続的に検証する。
        # 利用側に提供する`overlays.default`を当てたパッケージセットから取り出すので、
        # overlayそのものもここで検証されます。
        himari-nixpkgs = pkgs.haskellPackages.himari;
      };

      checks =
        # stackageのライブラリは`himari-stackage-nightly-test`がビルドの依存に含むので外します。
        # stackageのプロジェクトはIFDを順番に辿るので評価に時間がかかります。
        # ライブラリとテストを別々のチェックにすると、
        # `nix-fast-build`の評価のワーカーが同じ評価を同時に行って両方とも塞がってしまいます。
        builtins.removeAttrs (
          # テストがないパッケージもビルドしてエラーを検出する。
          # 他のモジュールが定義したものも含めて、全ての`packages`を検査します。
          # テストの実行パッケージを後に書くことで上書き。
          config.packages
          // flake.checks
          // {
            # stackage上でのパッケージのテスト実行。
            himari-stackage-nightly-test = pkgs.haskell-nix.haskellLib.check pkgs.himari-stackage-projects.nightly.hsPkgs.himari.components.tests.himari-test;
          }
        ) [ "himari-stackage-nightly" ];

      inherit (flake) apps devShells;
    };
}
