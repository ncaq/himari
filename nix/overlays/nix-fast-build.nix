# このリポジトリの`checks`をビルドするための`nix-fast-build`のラッパーです。
# CIでは`nix flake check`の代わりに実行します。
# 開発環境にも入れているので、
# 開発環境の中で`nix-fast-build`を実行するとこのラッパーが使われます。
# `nix flake check`は`checks`の他に`devShells`なども評価しますが、
# `nix-fast-build`は`checks`だけを評価するのでその分早く終わります。
# キャッシュ済みのものは取得せずに飛ばせて、
# 評価が済んだものから順にビルドを始められる点も速さに効いています。
final: prev: {
  nix-fast-build-wrapper =
    let
      # flakeの`nixConfig`を`--option 名前 値`の並びにしたものです。
      # `nix-fast-build`はまず`nix-eval-jobs`でflakeを評価して、
      # その結果のderivationのパスを`nix build`に渡してビルドします。
      # `nix-eval-jobs`はflakeを読むので`nixConfig`も適用されますが、
      # `nix build`はパスを受け取るだけなので`nixConfig`は適用されません。
      # CIのNixにはcache.nixos.orgと、
      # niks3-actionが追加するniks3のバイナリキャッシュしか設定されていません。
      # そのためビルドの時に`cache.iog.io`などのバイナリキャッシュが使われず、
      # そこから取れるはずのものまで手元でビルドすることになります。
      # `--option`で渡すと評価とビルドの両方に適用されます。
      # `nixConfig`は値を直接書いた属性集合なので、
      # `flake.nix`をimportしても`outputs`を評価せずに取り出せます。
      nixConfigOptions = final.lib.concatLists (
        final.lib.mapAttrsToList (name: value: [
          "--option"
          name
          (
            if builtins.isList value then
              builtins.concatStringsSep " " value
            else if builtins.isBool value then
              final.lib.boolToString value
            else
              toString value
          )
        ]) (import ../../flake.nix).nixConfig
      );
    in
    import ../lib/wrapper.nix final {
      name = "nix-fast-build";
      package = prev.nix-fast-build;
      # 評価するのは今のシステムの`checks`だけにします。
      # haskell.nixはIFDを使うので、評価の途中でビルドが必要になります。
      # 他のシステムの`checks`まで評価すると、
      # このマシンではビルドできないIFDにぶつかって失敗するためです。
      args = [
        "--flake"
        ".#checks.${final.stdenv.hostPlatform.system}"
      ]
      ++ nixConfigOptions;
    };
}
