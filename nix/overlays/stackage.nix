# stackageの最新スナップショットでビルド・テストできることを検証するプロジェクト群。
# 通常の`project`(cabalProject)は、
# Cabalソルバーがindex-state時点のHackageから制約を満たす最新版を選びますが、
# stackageは固定されたバージョンセット(snapshot)でビルドするため、
# 別経路の検証として価値があります。
# `resolver`を`stack.yaml`にハードコードすると更新忘れが起きるため、
# `flake.lock`に固定された`haskell.nix`のstackageデータの中から、
# 最新のnightlyを自動的に選択します。
# `nix flake update`でhaskell.nixが更新されれば検証対象も自動で追従します。
final: _prev: {
  himari-stackage-projects =
    let
      snapshotNames = builtins.attrNames final.haskell-nix.snapshots;
      # `nightly-YYYY-MM-DD`は0埋めされており、
      # 文字列の昇順ソートが日付の昇順と一致するため、単純な文字列比較で最新を選べます。
      latestNightly = final.lib.last (
        builtins.sort (a: b: a < b) (builtins.filter (final.lib.hasPrefix "nightly-") snapshotNames)
      );
      # 指定したresolverのstackageスナップショットでビルドするプロジェクトを作ります。
      mkStackageProject =
        resolver:
        let
          # `cabalFileset`を基に`stack.yaml`を動的生成したソースツリーを作ります。
          stackageSrc = final.runCommand "himari-stackage-src-${resolver}" { } ''
            cp -r ${(import ../lib/source.nix final.lib).cabalFileset} "$out"
            chmod -R +w "$out"
            printf 'resolver: ${resolver}\npackages:\n  - .\n' > "$out/stack.yaml"
          '';
          # haskell.nixはstackageがピンするboot library(unix, filepathなど)を、
          # Hackageから再ビルドしようとするが、
          # unixの`os-string`依存の配線失敗などでビルドが壊れる。
          # stackage本家のCIはこれらをGHC同梱のグローバルパッケージとして扱い再ビルドしないため、
          # これはhaskell.nix固有の問題。
          # 再ビルドせずGHC同梱版を使ってもスナップショットとの忠実性は損なわれない。
          # むしろグローバルパッケージをGHCに固定するstackage本家の挙動に一致する。
          # override無しの素のプロジェクトを用意し、
          # その既定の`nonReinstallablePkgs`にGHC同梱パッケージ全体を加える。
          # `nonReinstallablePkgs`のマージは最後の定義が優先される(全置換)仕様のため、
          # 既定値を読み取って継ぎ足すことでhaskell.nixの既定リストの変化にも追従する。
          baseProject = final.haskell-nix.stackProject' { src = stackageSrc; };
          # プロジェクトが実際に使うGHCの同梱パッケージ名一覧。
          # スナップショットがGHCバージョンを跨いで変わっても自動追従するよう、
          # 名前をハードコードせずGHCから取得する。
          # GHCのグローバルなパッケージDBのファイルの名前から、
          # `ghc-boot-th-9.12.4-inplace.conf`のようにバージョンなどを取り除いて求めます。
          # パッケージDBの場所はhaskell.nixのGHCの`libDir`から分かります。
          ghcBundledPkgs =
            let
              ghc = baseProject.pkg-set.config.ghc.package;
              packageName =
                file:
                let
                  m = builtins.match "(.+)-[0-9][0-9.]*(-[a-z0-9]+)?\\.conf" file;
                in
                if m == null then [ ] else [ (builtins.head m) ];
            in
            final.lib.unique (
              final.lib.concatMap packageName (
                builtins.attrNames (builtins.readDir "${ghc}/${ghc.libDir}/package.conf.d")
              )
            );
        in
        final.haskell-nix.stackProject' {
          src = stackageSrc;
          modules = [
            { nonReinstallablePkgs = baseProject.pkg-set.config.nonReinstallablePkgs ++ ghcBundledPkgs; }
          ];
        };
    in
    {
      nightly = mkStackageProject latestNightly;
    };
}
