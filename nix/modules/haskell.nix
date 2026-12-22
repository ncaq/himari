# haskell.nixのプロジェクトとstackage、nixpkgsでhimariをビルドする出力です。
{
  perSystem =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    let
      flake = pkgs.project.flake { };
    in
    {
      # `haskell.nix`の生成したパッケージとその他のものをまとめます。
      packages = flake.packages // {
        # CIから`nix run '.#nix-fast-build'`で実行できるようにします。
        nix-fast-build = pkgs.nix-fast-build-wrapper;
        # stackageのスナップショットでビルドしたhimariライブラリ。
        himari-stackage-lts = pkgs.himari-stackage-projects.lts.hsPkgs.himari.components.library;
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
        # stackageのライブラリは`himari-stackage-lts-test`がビルドの依存に含むので外します。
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
            himari-stackage-lts-test = pkgs.haskell-nix.haskellLib.check pkgs.himari-stackage-projects.lts.hsPkgs.himari.components.tests.himari-test;
          }
        ) [ "himari-stackage-lts" ];

      # haskell.nixはライブラリのコンポーネントにも、
      # `himari:lib:himari`のような名前の`apps`を作ります。
      # ライブラリには実行するものが無いので外します。
      # 残しておくと、
      # stable-haskellのGHCで既定になるv2のビルダーではライブラリに`exePath`が無いので、
      # `nix flake check`の評価が失敗します。
      # v1のビルダーでは評価は通りますが、存在しないファイルを指す`apps`になります。
      # haskell.nixの側で直ったら、このフィルタは外せます。
      # https://github.com/ican-group/haskell.nix/issues/2738
      apps = lib.filterAttrs (name: _: !lib.hasInfix ":lib:" name) flake.apps;

      inherit (flake) devShells;
    };
}
