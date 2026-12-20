# 利用側のプロジェクトにコピーしてもらう設定ファイルと、
# そのコピーを更新・検査する関数です。
# flakeの`lib`として利用側に提供します。
# haskell.nixを評価せずに使えるように、
# このflakeのnixpkgsやhaskell.nixには依存させず、利用側のnixpkgsを引数で受け取ります。
let
  mkHaskellOverlay = import ./haskell-overlay.nix;
  mkWrapper = import ./wrapper.nix;
  # 利用側のプロジェクトにコピーしてもらう設定ファイルです。
  # キーはコピー先のファイルの名前です。
  # ファイルごとに名前を指定してストアにコピーします。
  # Nixのバージョンによっては`.hlint.yaml`のようにドットで始まる名前をストアパスに使えないためです。
  # ファイルごとにストアパスを分けると、
  # 利用側の検査がこのリポジトリのソース全体に依存しなくなる利点もあります。
  configFiles = {
    ".hlint.yaml" = builtins.path {
      path = ../../.hlint.yaml;
      name = "himari-hlint.yaml";
    };
    "fourmolu.yaml" = builtins.path {
      path = ../../fourmolu.yaml;
      name = "himari-fourmolu.yaml";
    };
  };
  # `configFiles`を1つのディレクトリに集めたものです。
  # ディレクトリの中のファイルの名前が`configFiles`のキーになります。
  # 設定ファイルのコマンドに`--source-dir`として渡します。
  mkConfigFilesDir = pkgs: pkgs.linkFarm "himari-config-files" configFiles;
  # 設定ファイルのコマンドを、利用側のnixpkgsのHaskellパッケージセットでビルドします。
  # 利用側はhimariを使うHaskellのプロジェクトなので、
  # GHCは既に持っているはずです。
  # `name`はtoolの下のパッケージの名前で、`exe`はその実行ファイルの名前です。
  # `src`はパッケージのディレクトリです。
  mkConfigFilesTool =
    pkgs:
    {
      name,
      exe,
      src,
      testTools ? [ ],
      path ? [ ],
    }:
    let
      haskellPackages = pkgs.haskellPackages.extend (mkHaskellOverlay pkgs.lib);
      package = pkgs.haskell.lib.compose.overrideCabal (drv: {
        testToolDepends = (drv.testToolDepends or [ ]) ++ testTools;
      }) (haskellPackages.callCabal2nix name src { });
    in
    mkWrapper pkgs {
      name = exe;
      inherit package path;
      args = [
        "--source-dir"
        "${mkConfigFilesDir pkgs}"
      ];
    };
in
{
  inherit configFiles;
  # 利用側の手元のコピーを`configFiles`で上書きするコマンドを作ります。
  # 実装は`tool/update-config`にあります。
  # 利用側のflakeの`apps`に入れて、`nix run .#update-himari-config`のように実行します。
  # 引数は利用側のnixpkgsです。
  # himariのflakeの`apps`には置きません。
  # `nix run`は`apps`でappを見つけた後も`packages`の同じ名前の属性を探すので、
  # haskell.nixの出力を含む`packages`の評価にIFDでのcabalの依存解決が必要になり、
  # 設定ファイルを書き換えるだけのためにhaskell.nixのプロジェクトの評価を待つことになるためです。
  # 利用側のflakeに置けば、評価するのは利用側のflakeとこの関数だけで済みます。
  #
  # 引数を省略すると全ての設定ファイルを更新して、
  # 引数にファイルの名前を並べるとそのファイルだけを更新します。
  mkConfigFilesUpdate =
    pkgs:
    mkConfigFilesTool pkgs {
      name = "update-config";
      exe = "update-himari-config";
      src = ../../tool/update-config;
      # テストと実行の両方でGitのリポジトリのルートを調べるためにgitを使います。
      testTools = [ pkgs.git ];
      path = [ pkgs.git ];
    };
  # 利用側の手元のコピーが`configFiles`と一致することを検査するderivationを作ります。
  # 検査の実装は`tool/check-config`にあります。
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
      check-himari-config = mkConfigFilesTool pkgs {
        name = "check-config";
        exe = "check-himari-config";
        src = ../../tool/check-config;
      };
    in
    if names == [ ] then
      throw "mkConfigFilesCheck: 検査する設定ファイルを1つ以上指定してください。"
    else if unknownNames != [ ] then
      throw "mkConfigFilesCheck: 未知の設定ファイルです: ${toString unknownNames}。指定できるのは次のファイルです: ${toString (builtins.attrNames configFiles)}"
    else
      pkgs.runCommand "himari-config-files-check" { nativeBuildInputs = [ check-himari-config ]; } ''
        check-himari-config ${
          lib.escapeShellArgs (lib.mapAttrsToList (name: copy: "${name}=${toStorePath name copy}") copies)
        }
        touch "$out"
      '';
}
