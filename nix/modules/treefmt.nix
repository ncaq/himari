# `nix fmt`で実行するフォーマッターとリンターの設定です。
{ inputs, ... }:
let
  inherit (import ../lib/versions.nix) ghc-version cabal-version;
in
{
  imports = [
    inputs.treefmt-nix.flakeModule
  ];

  perSystem =
    { pkgs, ... }:
    let
      mkWrapper = import ../lib/wrapper.nix pkgs;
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
          typos = {
            enable = true;
            # 綴りの誤りは報告するだけにして、書き換えさせない。
            # 固有名詞や識別子が別の語へ黙って書き換わると、
            # コーディングエージェントなどが変更に気付かず混乱する。
            # 報告を見て、本当の誤りなら手で直し、正しい表記なら_typos.tomlへ登録する。
            autoFix = false;
          };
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
          # Haskellソースファイルの変更も検知して全てのcabalファイルを整形します。
          # 実装は`tool/format-cabal`にあります。
          cabal-gild = {
            command = pkgs.lib.getExe (mkWrapper {
              name = "format-cabal";
              package = pkgs.project.hsPkgs.format-cabal.components.exes.format-cabal;
              path = [
                (pkgs.haskell-nix.tool ghc-version "cabal-gild" "1.6.0.4")
                pkgs.git
              ];
            });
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
          # 渡されたcabalファイルのディレクトリごとに`cabal check`を実行します。
          # 実装は`tool/check-cabal`にあります。
          # `cabal check`はHackageに公開できるかの検査なので、
          # 公開しないtoolのパッケージは対象から外して、himariだけを検査します。
          cabal-check = {
            command = pkgs.lib.getExe (mkWrapper {
              name = "check-cabal";
              package = pkgs.project.hsPkgs.check-cabal.components.exes.check-cabal;
              path = [ (pkgs.haskell-nix.tool ghc-version "cabal" cabal-version) ];
            });
            includes = [ "himari.cabal" ];
          };
          changelog-lint = {
            command = pkgs.lib.getExe pkgs.changelog-lint;
            options = [
              "-config"
              ".changelog-lint.toml"
            ];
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
    };
}
