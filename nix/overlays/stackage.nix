# stackageの最新スナップショットでビルド・テストできることを検証するプロジェクト群。
# 通常の`project`(cabalProject)は、
# Cabalソルバーがindex-state時点のHackageから制約を満たす最新版を選びますが、
# stackageは固定されたバージョンセット(snapshot)でビルドするため、
# 別経路の検証として価値があります。
# `resolver`を`stack.yaml`にハードコードすると更新忘れが起きるため、
# `flake.lock`に固定された`haskell.nix`のstackageデータの中から、
# 最新のLTSを自動的に選択します。
# `nix flake update`でhaskell.nixが更新されれば検証対象も自動で追従します。
#
# nightlyではなくLTSを選ぶのは、
# nightlyはGHCのメジャーバージョンを上げた直後に、
# 新しいGHCにまだ対応していないパッケージを大量に外すからです。
# 2026-12-20にGHC 9.14.2へ移行した時は、
# himariが依存する`deriving-aeson`や`monad-logger`、
# テストに使う`hlint`や`sandwich`などが外れました。
# 外れたパッケージがnightlyに戻るまでの数か月は、
# himariに問題が無くてもビルドできません。
# LTSはnightlyが落ち着いてから切り出されるので、
# himariの外の事情で壊れることが少なくなります。
# 新しいパッケージのバージョンとの組み合わせは、
# 通常の`project`がHackageの最新版で検証しています。
final: _prev: {
  himari-stackage-projects =
    let
      snapshotNames = builtins.attrNames final.haskell-nix.snapshots;
      # `lts-25.10`は`lts-25.9`より新しいので、
      # 文字列としてではなくバージョンとして比較して最新を選びます。
      latestLts =
        "lts-"
        + final.lib.last (
          builtins.sort final.lib.versionOlder (
            map (final.lib.removePrefix "lts-") (builtins.filter (final.lib.hasPrefix "lts-") snapshotNames)
          )
        );
      # 指定したresolverのstackageスナップショットでビルドするプロジェクトを作ります。
      mkStackageProject =
        resolver:
        let
          # スナップショットが指定するGHCです。
          # `version`が`9.12.5`なら`nix-name`は`ghc9125`です。
          snapshotCompiler =
            (final.haskell-nix.stackage.${resolver} final.haskell-nix.hackageForStack).compiler;
          # スナップショットが指定するGHCをhaskell.nixが持っていない時に、
          # 代わりに使うGHCのバージョンです。
          # 持っている時は`null`です。
          # StackageはGHCのパッチリリースが出るとすぐに追従しますが、
          # haskell.nixは全てのパッチリリースを収録するわけではありません。
          # LTS 25はGHC 9.12.5を指定していますが、
          # haskell.nixの9.12系は9.12.4までしかありません。
          # その時は同じ系列でhaskell.nixが持つ最新のGHCを使います。
          # パッチリリースの違いだけなので、
          # スナップショットのパッケージのバージョンの組み合わせはそのまま検証できます。
          # haskell.nixがスナップショットのGHCを収録すれば、
          # 自動でそちらを使うようになります。
          # 代用している間は、
          # `base`や`ghc-internal`などのGHC同梱パッケージのバージョンがスナップショットと異なるという警告を、
          # haskell.nixが評価のたびに出します。
          # GHC同梱のものを使うのは意図した動作なので問題ありません。
          substituteCompilerVersion =
            if final.haskell-nix.compiler ? ${snapshotCompiler.nix-name} then
              null
            else
              let
                # `9.12.5`から`ghc912`を作ります。
                # haskell.nixは`ghc912`のような系列の名前を、
                # その系列で持っている最新のGHCの名前に解決します。
                seriesNixName = "ghc${
                  builtins.replaceStrings [ "." ] [ "" ] (final.lib.versions.majorMinor snapshotCompiler.version)
                }";
              in
              final.haskell-nix.compiler.${final.haskell-nix.resolve-compiler-name seriesNixName}.version;
          # `cabalFileset`を基に`stack.yaml`を動的生成したソースツリーを作ります。
          # GHCを代用する時は、
          # stackでスナップショットのGHCを差し替える時と同じく`compiler`で指定します。
          stackageSrc = final.runCommand "himari-stackage-src-${resolver}" { } ''
            cp -r ${(import ../lib/source.nix final.lib).cabalFileset} "$out"
            chmod -R +w "$out"
            printf 'resolver: ${resolver}\n${
              final.lib.optionalString (
                substituteCompilerVersion != null
              ) "compiler: ghc-${substituteCompilerVersion}\\n"
            }packages:\n  - .\n' > "$out/stack.yaml"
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
      lts = mkStackageProject latestLts;
    };
}
