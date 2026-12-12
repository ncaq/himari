{
  inputs = {
    nixpkgs.follows = "haskellNix/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
      };
    };
    haskellNix.url = "github:ican-group/haskell.nix";
  };

  outputs =
    inputs@{
      nixpkgs,
      flake-parts,
      treefmt-nix,
      haskellNix,
      ...
    }:
    let
      # `cabal.project`の`with-compiler`で指定したGHCバージョンを尊重し、
      # 対応するnixpkgsのパッケージセットを選択します。
      # こうすることでGHCバージョンの管理が`cabal.project`に一元化されます。
      cabalHaskellGhcVersion =
        let
          m = builtins.match ".*with-compiler:[[:space:]]*ghc-([0-9.]+).*" (
            builtins.readFile ./cabal.project
          );
        in
        if m == null then throw "cabal.projectにwith-compilerが見つかりません" else builtins.head m;
      ghc-version = "ghc${builtins.replaceStrings [ "." ] [ "" ] cabalHaskellGhcVersion}";
      cabal-version = "3.16.1.0";
      hls-version = "2.13.0.0";
      # cabalビルドに必要なファイルのみを含める。
      # 関係ないファイル(.editorconfig, .githubなど)の変更で内部derivationのhashが動き、
      # キャッシュミスが発生するのを避ける。
      cabalFileset =
        lib:
        lib.fileset.toSource {
          root = ./.;
          fileset = lib.fileset.unions [
            # dir
            ./example
            ./src
            ./test
            # file
            ./cabal.project
            ./himari.cabal
            # license-file
            ./LICENSE
            # extra-source-files
            ./.hlint.yaml
            # extra-doc-files
            ./CHANGELOG.md
            ./README.md
          ];
        };
      # 利用側のプロジェクトにコピーしてもらう設定ファイルです。
      # キーはコピー先のファイルの名前です。
      # ファイルごとに名前を指定してストアにコピーします。
      # Nixのバージョンによっては`.hlint.yaml`のようにドットで始まる名前をストアパスに使えないためです。
      # ファイルごとにストアパスを分けると、
      # 利用側の検査がこのリポジトリのソース全体に依存しなくなる利点もあります。
      configFiles = {
        ".hlint.yaml" = builtins.path {
          path = ./.hlint.yaml;
          name = "himari-hlint.yaml";
        };
        "fourmolu.yaml" = builtins.path {
          path = ./fourmolu.yaml;
          name = "himari-fourmolu.yaml";
        };
      };
      # 利用側の手元のコピーを`configFiles`で上書きするコマンドを作ります。
      # 利用側のflakeの`apps`に入れて、`nix run .#update-himari-config`のように実行します。
      # 引数は利用側のnixpkgsです。
      # himariのflakeの`apps`には置きません。
      # `nix run`は`apps`でappを見つけた後も`packages`の同じ名前の属性を探すので、
      # haskell.nixの出力を含む`packages`の評価にIFDでのcabalの依存解決が必要になり、
      # 設定ファイルを書き換えるだけのためにGHCの取得を待つことになるためです。
      # 利用側のflakeに置けば、評価するのは利用側のflakeとこの関数だけで済みます。
      #
      # 引数を省略すると全ての設定ファイルを更新して、
      # 引数にファイルの名前を並べるとそのファイルだけを更新します。
      # Gitのリポジトリのルートに書き出すので、どのディレクトリから実行しても同じ場所を更新します。
      # 書き出した後に整形はしません。
      # 利用側のフォーマッターで整形すると`mkConfigFilesCheck`の検査で一致しなくなるためです。
      # コミットもしません。差分を確かめてから人がコミットの単位を決めるためです。
      mkConfigFilesUpdate =
        pkgs:
        let
          inherit (pkgs) lib;
        in
        pkgs.writeShellApplication {
          name = "update-himari-config";
          runtimeInputs = with pkgs; [
            coreutils
            git
          ];
          text = ''
            declare -A sources=(
              ${lib.concatStrings (
                lib.mapAttrsToList (name: source: "[${lib.escapeShellArg name}]=${source}\n") configFiles
              )}
            )
            names=(${lib.escapeShellArgs (builtins.attrNames configFiles)})
            usage() {
              echo "Usage: update-himari-config [FILE...]"
              echo "Overwrite the config files at the root of the Git repository with those of himari."
              echo "Without FILE, all of the following files are updated: ''${names[*]}"
            }
            if [ "$#" -eq 0 ]; then
              set -- "''${names[@]}"
            fi
            # 1つでも知らない名前があれば、どのファイルも書き換えずに終了します。
            for name in "$@"; do
              case "$name" in
                -h | --help)
                  usage
                  exit 0
                  ;;
              esac
              if [ -z "''${sources[$name]+set}" ]; then
                echo "Unknown config file: $name" >&2
                usage >&2
                exit 1
              fi
            done
            root="$(git rev-parse --show-toplevel)"
            for name in "$@"; do
              # ストアのファイルは読み取り専用なので、利用側で編集できる権限で書き出します。
              install -m 644 "''${sources[$name]}" "$root/$name"
              echo "Updated: $root/$name"
            done
          '';
        };
      # 利用側の手元のコピーが`configFiles`と一致することを検査するderivationを作ります。
      # 利用側のflakeの`checks`に入れて使います。
      # 最初の引数は利用側のnixpkgsです。
      # 次の引数は`configFiles`のキーから手元のコピーへの属性集合で、検査するファイルだけを渡します。
      # 内容をバイト単位で比べるので、
      # 独自の設定をマージしたファイルや、利用側のフォーマッターで整形したファイルは一致しません。
      mkConfigFilesCheck =
        pkgs: copies:
        let
          inherit (pkgs) lib;
          names = builtins.attrNames copies;
          unknownNames = builtins.filter (name: !(builtins.hasAttr name configFiles)) names;
          # パスはストアにコピーする時にファイル名をストアパスの名前に使うので、
          # `configFiles`と同じ理由で名前を指定してコピーします。
          # derivationの出力のような文字列はそのまま使います。
          toStorePath =
            name: copy:
            if builtins.isPath copy then
              builtins.path {
                path = copy;
                name = "copy-of-${name}";
              }
            else
              copy;
          # 差分は手元のコピーから見たものにして、更新すると何が変わるかを示します。
          compare = name: copy: ''
            if ! diff -u \
              --label ${lib.escapeShellArg name} \
              --label ${lib.escapeShellArg "himari/${name}"} \
              ${toStorePath name copy} ${configFiles.${name}}; then
              failed+=(${lib.escapeShellArg name})
            fi
          '';
        in
        if names == [ ] then
          throw "mkConfigFilesCheck: 検査する設定ファイルを1つ以上指定してください。"
        else if unknownNames != [ ] then
          throw "mkConfigFilesCheck: 未知の設定ファイルです: ${toString unknownNames}。指定できるのは次のファイルです: ${toString (builtins.attrNames configFiles)}"
        else
          pkgs.runCommand "himari-config-files-check" { } ''
            failed=()
            ${lib.concatStrings (lib.mapAttrsToList compare copies)}
            if [ "''${#failed[@]}" -ne 0 ]; then
              echo "himariの設定ファイルと一致しません: ''${failed[*]}" >&2
              echo "mkConfigFilesUpdateで作ったコマンドで更新してください。" >&2
              echo "READMEの例の通りにappを追加している場合は、以下のコマンドで更新できます。" >&2
              echo "nix run .#update-himari-config -- ''${failed[*]}" >&2
              exit 1
            fi
            touch "$out"
          '';
      overlays = [
        haskellNix.overlay
        (
          final: _prev:
          let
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
          }
        )
        (final: prev: {
          project = final.haskell-nix.cabalProject' {
            src = cabalFileset final.lib;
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
            ];
            # `ghc-version`だけではなく、
            # `variants`で定義したGHCバージョンも`nix flake check`で自動的にテストされます。
            # ただしGHC 9.14.1は例外で、
            # テストを外してライブラリとexampleのビルドだけを検査しています。
            # 個別ビルド: `nix build .#ghc9103:himari:lib:himari`
            # サポート方針としてはサポートできるものは基本的にサポートしていきます。
            # あまりにも古かったり、ビルドが何かしらの問題で出来ないものは除外します。
            flake.variants = {
              ghc9102.compiler-nix-name = "ghc9102"; # GHC 9.10.2
              ghc9103.compiler-nix-name = "ghc9103"; # GHC 9.10.3
              # GHC 9.12.2はhaskell.nixのCIの対象外なので`cache.zw3rk.com`に無く、
              # ソースからのビルドもhaddockのリンクで失敗するため除外します。
              # `ghc_unique_counter64`が多重定義になります。
              # CIの対象のGHCは以下の表で確認できます。
              # https://github.com/ican-group/haskell.nix#compiler-ci-status
              ghc9123.compiler-nix-name = "ghc9123"; # GHC 9.12.3
              # 9.12.4はデフォルト選択なので省略。
              # GHC 9.14.1
              ghc9141 = {
                compiler-nix-name = "ghc9141";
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
            };
            shell = {
              tools = {
                cabal = cabal-version;
                cabal-gild = "1.6.0.4"; # treefmtで管理されているが広く使えるように。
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

                (writeScriptBin "haskell-language-server-wrapper" ''
                  #!${stdenv.shell}
                  exec haskell-language-server "$@"
                '')
              ];
            };
          };
          # stackageの最新スナップショットでビルド・テストできることを検証するプロジェクト群。
          # 通常の`project`(cabalProject)は、
          # Cabalソルバーがindex-state時点のHackageから制約を満たす最新版を選びますが、
          # stackageは固定されたバージョンセット(snapshot)でビルドするため、
          # 別経路の検証として価値があります。
          # `resolver`を`stack.yaml`にハードコードすると更新忘れが起きるため、
          # `flake.lock`に固定された`haskell.nix`のstackageデータの中から、
          # 最新のnightlyを自動的に選択します。
          # `nix flake update`でhaskell.nixが更新されれば検証対象も自動で追従します。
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
                    cp -r ${cabalFileset final.lib} "$out"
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
                  ghcBundledPkgs =
                    let
                      ghc = baseProject.pkg-set.config.ghc.package;
                    in
                    builtins.filter (s: s != "") (
                      final.lib.splitString "\n" (
                        final.lib.fileContents (
                          final.runCommand "ghc-bundled-package-names-${resolver}" { } ''
                            ${ghc}/bin/ghc-pkg --global list --simple-output \
                              | tr ' ' '\n' \
                              | sed -E 's/-[0-9][0-9.]*$//' \
                              | sort -u > "$out"
                          ''
                        )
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
          # nixpkgsにないので埋め込み。
          changelog-lint = final.buildGoModule {
            pname = "changelog-lint";
            version = "0.3.0";
            # flakeのinputにすると、
            # 関係のない出力を評価する時にも毎回Codebergから取得しようとします。
            # Codebergは不安定なことが多く、
            # その度に全てのコマンドが失敗していました。
            # 固定出力のderivationにすることで、
            # ビルド結果やソースがバイナリキャッシュにあればCodebergにアクセスしません。
            src = final.fetchgit {
              url = "https://codeberg.org/chavacava/changelog-lint.git";
              rev = "e9310dee1b58d2bd19223034d48a654849bc9d96";
              hash = "sha256-ZVLuE0SbNY1LZ773GeVs3em/G2vCNRXiV41VYNOtcGA=";
            };
            vendorHash = "sha256-b0cTP7aIh26/E9BvG6aGnpktmFmL49Nb8t4AhWvZzP8=";
          };
          # このリポジトリの`checks`をビルドするための`nix-fast-build`のラッパーです。
          # CIでは`nix flake check`の代わりに実行します。
          # 開発環境にも入れているので、
          # 開発環境の中で`nix-fast-build`を実行するとこのラッパーが使われます。
          # `nix flake check`は`checks`の他に`devShells`なども評価しますが、
          # `nix-fast-build`は`checks`だけを評価するのでその分早く終わります。
          # キャッシュ済みのものは取得せずに飛ばせて、
          # 評価が済んだものから順にビルドを始められる点も速さに効いています。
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
              # このファイル自身をimportしても`outputs`を評価せずに取り出せます。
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
                ]) (import ./flake.nix).nixConfig
              );
            in
            final.writeShellApplication {
              name = "nix-fast-build";
              runtimeInputs = [ prev.nix-fast-build ];
              # 評価するのは今のシステムの`checks`だけにします。
              # haskell.nixはIFDを使うので、評価の途中でビルドが必要になります。
              # 他のシステムの`checks`まで評価すると、
              # このマシンではビルドできないIFDにぶつかって失敗するためです。
              text = ''
                exec nix-fast-build \
                  --flake ".#checks.${final.stdenv.hostPlatform.system}" \
                  ${final.lib.escapeShellArgs nixConfigOptions} \
                  "$@"
              '';
            };
        })
      ];
    in
    flake-parts.lib.mkFlake { inherit inputs; } (
      { lib, ... }:
      let
        # nixpkgsのHaskellパッケージセットにhimariを足すoverlayです。
        # `haskellPackages.extend`などに渡して使います。
        # `lib`はflake-partsがモジュールに渡すnixpkgsの`lib`です。
        # このflakeの`nixpkgs`のinputを使わないので、
        # 利用側はhimariのためにnixpkgs全体を取得せずに済みます。
        haskellOverlay = hfinal: _hprev: {
          himari = hfinal.callCabal2nix "himari" (cabalFileset lib) { };
        };
        # `haskellOverlay`をnixpkgsの全てのHaskellパッケージセットに当てるoverlayです。
        # `haskellPackages`もこのパッケージセットの1つです。
        # `haskellPackages.extend`で当てると、
        # 後のoverlayが`haskellPackages`を別のGHCのパッケージセットに差し替えた時にhimariが消えます。
        # nixpkgsは`haskell.packageOverrides`を全てのパッケージセットに適用するので、
        # 既存の値と合成すれば他のoverlayとの順番に左右されません。
        nixpkgsOverlay = final: prev: {
          haskell = prev.haskell // {
            packageOverrides = final.lib.composeExtensions prev.haskell.packageOverrides haskellOverlay;
          };
        };
      in
      {
        imports = [
          treefmt-nix.flakeModule
        ];

        systems = [
          "aarch64-darwin"
          "aarch64-linux"
          "x86_64-linux"
        ];

        # nixpkgsの`haskellPackages`でhimariを使うための出力です。
        # Haskellパッケージセットのoverlayにはflakeの標準の出力が無いので`lib`に置きます。
        # `haskellOverlays`のような独自の名前の出力は、
        # `nix flake check`が未知の出力として警告します。
        flake = {
          lib = {
            inherit
              haskellOverlay
              configFiles
              mkConfigFilesCheck
              mkConfigFilesUpdate
              ;
          };
          overlays.default = nixpkgsOverlay;
        };

        perSystem =
          { system, config, ... }:
          let
            # haskell.nixのoverlayを適用していないnixpkgsです。
            # 利用側に提供する関数の検査に使います。
            # 利用側では普通のnixpkgsを渡すので、同じ条件で検査するためです。
            nixpkgsPackages = nixpkgs.legacyPackages.${system};
            pkgs = import nixpkgs {
              inherit system;
              # 利用側に提供するoverlayも当てて、
              # `himari-nixpkgs`をそのoverlay越しに組みます。
              overlays = overlays ++ [ nixpkgsOverlay ];
              inherit (haskellNix) config;
            };
            flake = pkgs.project.flake { };
            # stackageのスナップショットでビルドしたhimariライブラリ。
            himari-stackage-nightly = pkgs.himari-stackage-projects.nightly.hsPkgs.himari.components.library;
            # stackage上でのパッケージのテスト実行。
            himari-stackage-nightly-test = pkgs.haskell-nix.haskellLib.check pkgs.himari-stackage-projects.nightly.hsPkgs.himari.components.tests.himari-test;
            # nixpkgsの`haskellPackages`越しにhimariをビルド・テストする派生。
            # haskell.nixはCabalソルバーで依存解決するため柔軟だが、
            # 素のnixpkgsは1パッケージ1バージョン固定なので、
            # 依存パッケージのバージョン変動などでビルド・テストが失敗することがある。
            # nixpkgs越しでも壊れていないことを継続的に検証する。
            # 利用側に提供する`overlays.default`を当てたパッケージセットから取り出すので、
            # overlayそのものもここで検証されます。
            himari-nixpkgs = pkgs.haskellPackages.himari;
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
              pkgs.haskellPackages.callCabal2nix "generate-hlint" ./tool/generate-hlint
                { };
            # nixpkgsのDhall Preludeをキャッシュとして渡した`generate-hlint`。
            # Dhallはハッシュ付きのimportをまずキャッシュから探すので、
            # `prelude.dhall-lang.org`にアクセスせずサンドボックスの中でも生成できます。
            # `hlint/Prelude.dhall`のimportのバージョンとハッシュは、
            # nixpkgsの`dhallPackages.Prelude`と一致させる必要があります。
            # ずれている場合は通信を試みずに原因の分かるメッセージで失敗します。
            # `generate-hlint`は生成したYAMLを`nix fmt`と同じtreefmtで整形するので一緒に渡します。
            generate-hlint = pkgs.writeShellApplication {
              name = "generate-hlint";
              runtimeInputs = [
                generate-hlint-unwrapped
                config.treefmt.build.wrapper
              ];
              text = ''
                exec generate-hlint --dhall-cache "${pkgs.dhallPackages.Prelude}/.cache/dhall" "$@"
              '';
            };
            # `generate-hlint`が生成するファイルが、生成元と一致することを検査します。
            # `.hlint.yaml`はDhallソースとhimari.cabalのバージョンから生成したものと一致すること、
            # `fourmolu.yaml`と`README.md`はhimari.cabalやDhallソースから書き写す部分が最新であることを検査します。
            # Dhallソースの変更やバージョンの更新の後に再生成を忘れた場合に失敗します。
            generated-files-up-to-date =
              pkgs.runCommand "generated-files-up-to-date"
                {
                  nativeBuildInputs = [ generate-hlint ];
                  # prettierは`.editorconfig`を読んで行の長さなどを決めるので、
                  # リポジトリで実行した時と同じ結果になるように含めます。
                  # `flake.nix`はtreefmtがプロジェクトルートを見つける目印として必要です。
                  src = pkgs.lib.fileset.toSource {
                    root = ./.;
                    fileset = pkgs.lib.fileset.unions [
                      ./.editorconfig
                      ./.hlint.yaml
                      ./README.md
                      ./flake.nix
                      ./fourmolu.yaml
                      ./himari.cabal
                      ./hlint
                    ];
                  };
                }
                ''
                  generate-hlint --project-root "$src" --check
                  touch "$out"
                '';
            # `mkConfigFilesCheck`が、himariの設定ファイルと同じコピーを受け入れて、
            # 内容の違うコピーを差分と更新の方法を示して拒否することを検査します。
            config-files-check-test =
              let
                accepted = mkConfigFilesCheck nixpkgsPackages {
                  ".hlint.yaml" = ./.hlint.yaml;
                  "fourmolu.yaml" = ./fourmolu.yaml;
                };
                rejected = nixpkgsPackages.testers.testBuildFailure (
                  mkConfigFilesCheck nixpkgsPackages {
                    "fourmolu.yaml" = nixpkgsPackages.writeText "stale-fourmolu.yaml" "indentation: 4\n";
                  }
                );
              in
              nixpkgsPackages.runCommand "config-files-check-test" { } ''
                # 受け入れる検査が成功することは、この参照によって依存としてビルドされることで確かめます。
                : ${accepted}
                log=${rejected}/testBuildFailure.log
                grep -F -- '-indentation: 4' "$log"
                grep -F -- '+indentation: 2' "$log"
                grep -F -- 'update-himari-config -- fourmolu.yaml' "$log"
                touch "$out"
              '';
            # `mkConfigFilesUpdate`で作ったコマンドが、
            # 指定したファイルだけをGitのリポジトリのルートに書き出すことを検査します。
            config-files-update-test =
              nixpkgsPackages.runCommand "config-files-update-test"
                {
                  nativeBuildInputs = [
                    (mkConfigFilesUpdate nixpkgsPackages)
                    nixpkgsPackages.git
                  ];
                }
                ''
                  export HOME="$TMPDIR"
                  mkdir -p project/sub
                  cd project
                  git init --quiet
                  printf 'stale\n' > .hlint.yaml
                  # サブディレクトリから実行してもリポジトリのルートに書き出すことを確かめます。
                  (cd sub && update-himari-config fourmolu.yaml)
                  cmp fourmolu.yaml ${configFiles."fourmolu.yaml"}
                  grep -qx stale .hlint.yaml
                  test ! -e sub/fourmolu.yaml
                  # 引数を省略すると全てのファイルを更新します。
                  (cd sub && update-himari-config)
                  cmp .hlint.yaml ${configFiles.".hlint.yaml"}
                  test -w .hlint.yaml
                  # 知らない名前が混ざっていたら、どのファイルも書き換えません。
                  printf 'stale\n' > .hlint.yaml
                  if update-himari-config .hlint.yaml unknown.yaml; then
                    exit 1
                  fi
                  grep -qx stale .hlint.yaml
                  touch "$out"
                '';
            # `haskell.nix`の生成したパッケージとその他のものをまとめます。
            packages = flake.packages // {
              # CIから`nix run '.#nix-fast-build'`で実行できるようにします。
              nix-fast-build = pkgs.nix-fast-build-wrapper;
              inherit
                himari-stackage-nightly
                himari-nixpkgs
                generate-hlint
                ;
            };
          in
          {
            treefmt.config = {
              projectRootFile = "flake.nix";
              programs = {
                actionlint.enable = true;
                deadnix.enable = true;
                dhall.enable = true;
                nixfmt.enable = true;
                prettier.enable = true;
                shellcheck.enable = true;
                shfmt.enable = true;
                statix.enable = true;
                typos.enable = true;
                zizmor.enable = true;

                hlint = {
                  enable = true;
                  package = pkgs.hlint;
                  # HlintSamplesディレクトリはhlintルールのテスト用であり、
                  # 意図的に警告を出すコードを含むため、
                  # hlintの対象から除外します。
                  # 本当はこういうのはhlintの設定として書くべきかもしれませんが、
                  # 現状配布するhlintのルールとプロジェクトで使うルールが同じなので、
                  # こちらで除外しています。
                  # 乖離が激しくなってきたら配布するものは分けることも検討します。
                  excludes = [ "test/HlintSamples/*" ];
                };

                fourmolu = {
                  enable = true;
                  package = pkgs.fourmolu;
                };

                # cabal-gildはモジュール自動発見対応のためsettings.formatterでカスタム設定します。
              };
              settings.formatter = {
                # cabal-gildのモジュール自動発見機能に対応するため、
                # Haskellソースファイルの変更も検知してcabal-gildを実行します。
                # treefmt-nixの上流では、
                # 変更されたファイルだけを修正したいと言われてマージされていませんが、
                # ローカルで使う分には問題ありません。
                # https://github.com/numtide/treefmt-nix/pull/384
                cabal-gild = {
                  command = pkgs.lib.getExe (
                    pkgs.writeShellApplication {
                      name = "cabal-gild-wrapper";
                      runtimeInputs = [
                        (pkgs.haskell-nix.tool ghc-version "cabal-gild" "1.6.0.4")
                        pkgs.git
                        pkgs.parallel
                      ];
                      text = ''
                        git ls-files -z "*.cabal" | parallel --null "cabal-gild --io {}"
                      '';
                    }
                  );
                  includes = [
                    "*.cabal"
                    # Haskellソースファイルの変更を検知するために含める
                    "*.hs"
                    "*.lhs"
                    "*.hsc"
                    "*.chs"
                    "*.hsig"
                    "*.lhsig"
                  ];
                };
                cabal-check = {
                  command = pkgs.lib.getExe (
                    pkgs.writeShellApplication {
                      name = "cabal-check-wrapper";
                      runtimeInputs = [ (pkgs.haskell-nix.tool ghc-version "cabal" cabal-version) ];
                      text = ''
                        cabal check
                      '';
                    }
                  );
                  includes = [ "*.cabal" ];
                };
                changelog-lint = {
                  command = pkgs.lib.getExe (
                    pkgs.writeShellApplication {
                      name = "changelog-lint-wrapper";
                      runtimeInputs = [ pkgs.changelog-lint ];
                      text = ''
                        changelog-lint -config .changelog-lint.toml "$@"
                      '';
                    }
                  );
                  includes = [ "CHANGELOG.md" ];
                };
                editorconfig-checker = {
                  command = pkgs.editorconfig-checker;
                  includes = [ "*" ];
                  excludes = [
                    "dist-newstyle/*"
                  ];
                };
                zizmor.options = [ "--pedantic" ];
              };
            };

            checks =
              # stackageのライブラリは`himari-stackage-nightly-test`がビルドの依存に含むので外します。
              # stackageのプロジェクトはIFDを順番に辿るので評価に時間がかかります。
              # ライブラリとテストを別々のチェックにすると、
              # `nix-fast-build`の評価のワーカーが同じ評価を同時に行って両方とも塞がってしまいます。
              builtins.removeAttrs (
                # テストがないパッケージもビルドしてエラーを検出する。
                # テストの実行パッケージを後に書くことで上書き。
                packages
                // flake.checks
                // {
                  inherit
                    himari-stackage-nightly-test
                    generated-files-up-to-date
                    config-files-check-test
                    config-files-update-test
                    ;
                }
              ) [ "himari-stackage-nightly" ];

            inherit packages;

            # `generate-hlint`はhaskell.nixのプロジェクトに含められないので、
            # appは自動では定義されず、ここで定義する必要があります。
            apps = flake.apps // {
              generate-hlint = {
                type = "app";
                meta.description = "Generate .hlint.yaml from Dhall source and sync the version";
                # カレントディレクトリから上に向かってプロジェクトルートを探して書き出します。
                # `nix flake check`の検査と同じコマンドで生成することになります。
                program = pkgs.lib.getExe generate-hlint;
              };
            };

            inherit (flake) devShells;
          };
      }
    );

  nixConfig = {
    extra-substituters = [
      "https://cache.nixos.org/"
      "https://niks3-public.ncaq.net/"
      "https://ncaq.cachix.org/"
      "https://nix-community.cachix.org/"
      "https://cache.iog.io/"
      # haskell.nixのCIで検査している全てのGHCがあります。
      # `cache.iog.io`にはIOGのプロジェクトが使うGHCしかありません。
      "https://cache.zw3rk.com/"
    ];
    extra-trusted-public-keys = [
      "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
      "niks3-public.ncaq.net-1:e/B9GomqDchMBmx3IW/TMQDF8sjUCQzEofKhpehXl04="
      "ncaq.cachix.org-1:XF346GXI2n77SB5Yzqwhdfo7r0nFcZBaHsiiMOEljiE="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "hydra.iohk.io:f/Ea+s+dFdN+3Y/G+FDgSq+a5NEWhJGzdjvKNGv0/EQ="
      "loony-tools:pr9m4BkM/5/eSTZlkQyRt57Jz7OMBxNSUiMC4FkcNfk="
    ];
    allow-import-from-derivation = true; # haskell.nixの仕様でshowやcheckで必要になる。
  };
}
