# 利用側に提供する設定ファイルの関数を、Nixから正しく使えることを検査します。
# 関数の振る舞いの細かい検査は`tool/check-config`と`tool/update-config`のテストで行います。
let
  inherit (import ../lib/config-files.nix) configFiles mkConfigFilesCheck mkConfigFilesUpdate;
in
{
  perSystem =
    { nixpkgsPackages, ... }:
    {
      checks = {
        # `mkConfigFilesCheck`が同じ設定ファイルのコピーを受け入れ、
        # 内容の異なるコピーを拒否することを検査します。
        # ここではNixから設定ファイルとコピーが正しく渡ることを確かめます。
        config-files-check-test =
          let
            accepted = mkConfigFilesCheck nixpkgsPackages {
              ".hlint.yaml" = ../../.hlint.yaml;
              "fourmolu.yaml" = ../../fourmolu.yaml;
            };
            rejected = nixpkgsPackages.testers.testBuildFailure (
              mkConfigFilesCheck nixpkgsPackages {
                "fourmolu.yaml" = nixpkgsPackages.writeText "stale-fourmolu.yaml" "indentation: 4\n";
              }
            );
          in
          nixpkgsPackages.runCommand "config-files-check-test" { } ''
            : ${accepted}
            grep -F -- '< indentation: 4' ${rejected}/testBuildFailure.log
            touch "$out"
          '';
        # `mkConfigFilesUpdate`がGitリポジトリのルートに設定ファイルを書き出すことを検査します。
        # ここではNixから設定ファイルとgitが正しく渡ることを確かめます。
        config-files-update-test =
          nixpkgsPackages.runCommand "config-files-update-test"
            {
              nativeBuildInputs = [
                (mkConfigFilesUpdate nixpkgsPackages)
                nixpkgsPackages.git
              ];
            }
            ''
              git init --quiet project
              cd project
              update-himari-config
              cmp .hlint.yaml ${configFiles.".hlint.yaml"}
              cmp fourmolu.yaml ${configFiles."fourmolu.yaml"}
              touch "$out"
            '';
      };
    };
}
