# 出力設定

## 言語

AIは人間に話すときは日本語を使ってください。

しかし既存のコードのコメントなどが日本語ではない場合は、
コメント等は既存の言語に合わせてください。

## 記号

ASCIIに対応する全角形(Fullwidth Forms)は使用禁止。

具体的には以下のような文字は右のように変換してください:

- 全角括弧 `（）` → 半角 `()`
- 全角コロン `：` → 半角 `:`
- 全角カンマ `，` → 半角 `,`
- 全角数字 `０-９` → 半角 `0-9`

# 使用する技術スタックやライブラリ

実装には[Haskell](https://www.haskell.org/)をメインに使っています。

環境構築には[Nix Flakes](https://wiki.nixos.org/wiki/Flakes/ja)を利用しています。
Nix FlakesでHaskell部分を管理するには、
[haskell.nix](https://ican-group.github.io/haskell.nix/)を使っています。
Haskellのビルドに使うツールは[Cabal](https://www.haskell.org/cabal/)です。

# 重要コマンド

## フォーマット

nix fmtでフォーマットとリントを実行できます。

```console
nix fmt
```

[nix-tasuke](https://github.com/ncaq/konoka/tree/master/plugins/nix-tasuke)プラグインにより、
Claudeの応答完了時にStopフックで`nix fmt`が自動実行されます。
ファイルの差分が出ることがあります。

## 統合チェック

対応しているフォーマット・ビルド・テストを全て実行します。

```console
nix flake check
```

例えば`nix fmt`, `cabal build`, `cabal test`も全て含まれています。

# ディレクトリ構成

## ルートディレクトリ

### `.hlint.yaml`

`.hlint.yaml`は他の`hlint`ディレクトリ以下のDhallファイルから自動生成しているため、
直接の読み書きは想定していません。

`.hlint.yaml`は通常のHaskellプロジェクトと異なり、
このプロジェクトのリンターというだけではなく、
他のユーザにも配るhimariライブラリのリンター設定として開発しています。

### `fourmolu.yaml`

`fourmolu.yaml`は手書きのファイルですが、
`.hlint.yaml`と同じく利用側にコピーしてもらう設定ファイルです。

先頭の行のhimariのバージョンだけは、
`nix run '.#generate-hlint'`が`himari.cabal`から書き込みます。
直接編集しないでください。

### `README.md`

`README.md`のうち、
リリースのタグを指すURLなどの参照のタグと、
目印のコメントで囲んだ推奨する言語拡張の一覧は、
`nix run '.#generate-hlint'`が書き込みます。
直接編集しないでください。

言語拡張の一覧は、
`hlint/rules/parse-extensions.dhall`の`arguments`から書き写しています。

### `himari.cabal`のバージョン

`.hlint.yaml`と`fourmolu.yaml`と`README.md`には`himari.cabal`のバージョンが書かれています。
リリースのためにバージョンを上げたら、
`nix run '.#generate-hlint'`を実行して書き写してください。
忘れると`nix flake check`の`generated-files-up-to-date`が失敗します。

### `CHANGELOG.md`

[Keep a Changelog](https://keepachangelog.com/en/1.1.0/)形式で変更履歴を管理しています。

このChangeLogは英語で記述してください。

行は最大100文字の長さまで収めてください。

編集したあとは`nix fmt`で正しく書けているかチェックしてください。

`changelog-lint`を使うには`.changelog-lint.toml`をconfigとして使う必要があるため、
簡単に実行するために`nix fmt`を使用してください。

#### 破壊的変更の基準

何を破壊的変更として扱うかはPVPと異なります。
破壊的変更の基準とバージョン番号の上げ方は、
`README.md`の「互換性の方針」に従ってください。

破壊的変更ではない変更に対して、
以下のことをしないでください。

- バージョンの`A.B`を上げる
- コミットメッセージに`!`や`BREAKING CHANGE`を付ける
- IssueやPRに`Type: Breaking Change`ラベルを付ける

#### 開発者用ツールのバージョン変更は記載しない

ライブラリ利用者に影響しない開発者用ツール・テスト専用依存のバージョン更新はCHANGELOGに記載しない。

## hlint

`.hlint.yaml`ファイルを生成するためのDhallソースコードが配置されています。

```zsh
nix run '.#generate-hlint'
```

コマンドで`.hlint.yaml`が新しく生成されます。
同時に`fourmolu.yaml`と`README.md`の、
`himari.cabal`やDhallソースから書き写す部分も更新されます。

生成は`tool/generate-hlint`のHaskell製のコマンドが行います。
Dhallの評価からYAMLの書き出し、
treefmtによる整形までをこのコマンドが担当します。

`nix flake check`は、
`.hlint.yaml`がDhallソースから生成したものと一致することや、
書き写した部分が最新であることも検査します。
Dhallソースを変更したら再生成してください。
この検査はNixのビルドとして行われるので、
新規に追加したDhallファイルはGitにステージングする必要があります。

生成のコマンドはテストを通したhimariに依存しています。
himariのテストは`.hlint.yaml`を読むので、
テストが通らない状態では生成のコマンドをビルドできません。
Dhallのルールとそれを期待するテストを両方変える時は、
先にDhallだけを変えて`.hlint.yaml`を再生成してからテストを変えてください。

## tool

### `tool/generate-hlint`

`.hlint.yaml`を生成・検査するコマンドのHaskellパッケージです。
`fourmolu.yaml`と`README.md`の、
`himari.cabal`やDhallソースから書き写す部分の更新と検査もこのコマンドが行います。

Hackageのdhallとdhall-jsonは依存の上限が古く、
himariと同じビルド計画に入れられないので、
`cabal.project`には含めずにnixpkgsの`haskellPackages`でビルドしています。

```zsh
nix build '.#generate-hlint'
```

でビルドとテストが実行されます。

### `cabal.project`に含めるtool

以下のパッケージは`cabal.project`に1つずつ明示的に書いていて、
himariと同じビルド計画でビルドします。
`tool/generate-hlint`を含めないために、
ワイルドカードは使っていません。
新しいtoolを追加する時は`cabal.project`と、
`nix/lib/source.nix`の`projectFileset`の両方に追加してください。

- `tool/update-config`:
  利用側の設定ファイルをhimariのもので上書きする`update-himari-config`です。
  flakeの`lib`の`mkConfigFilesUpdate`が利用側のnixpkgsでビルドします
- `tool/check-config`:
  利用側の設定ファイルがhimariのものと一致することを検査する`check-himari-config`です。
  flakeの`lib`の`mkConfigFilesCheck`が利用側のnixpkgsでビルドします
- `tool/format-cabal`:
  treefmtから実行して、
  Gitで管理している全てのcabalファイルをcabal-gildで整形します
- `tool/check-cabal`:
  treefmtから実行して、
  渡されたcabalファイルのディレクトリごとに`cabal check`を実行します

`tool/format-cabal`と`tool/check-cabal`は、
テストスイートを除いてhimariに依存させていません。
`nix fmt`がこれらをビルドするので、
himariの編集中のコンパイルエラーで`nix fmt`が動かなくなるのを避けるためです。

flakeの中でシェルスクリプトを書く代わりに、
ロジックを持つ処理はこのようなHaskellのパッケージとして切り出しています。
引数や`PATH`を足すだけのラッパーは、
`nix/lib/wrapper.nix`でmakeWrapperを使って作ります。

## src

カスタムPreludeとしてのhimariライブラリのソースコードが配置されています。

## test

動作を継続的にある程度確認するためのテストコードが配置されています。

# Nix

## Nixのファイルの構成

`flake.nix`にはinputsと`nixConfig`と、
flake-partsのモジュールの一覧だけを書いています。
出力の定義は`nix`ディレクトリに分けています。
`nix fmt`の設定は、
treefmt-nixの流儀に合わせてルートの`treefmt.nix`に書いています。

- `nix/modules`:
  flake-partsのモジュールです。
  `perSystem`で使う`pkgs`は`nix/modules/pkgs.nix`が`_module.args`で渡します
- `nix/overlays`:
  開発とCIで使うnixpkgsに当てるoverlayです。
  haskell.nixのプロジェクトなどを定義します
- `nix/lib`:
  モジュールやoverlayから使う関数です。
  利用側に提供するflakeの`lib`の実装もここにあり、
  haskell.nixを評価せずに使えるように、このflakeのnixpkgsやhaskell.nixには依存させていません

## Gitへのステージング

Nix Flakesはgitで管理されていないファイルを意図的に無視します。
よって新規にソースコードなどを追加した時に`nix flake check`を通すためには、
Gitにステージングする必要があります。
以下のコマンドでステージングだけを行ってください。
単純に`git add`するのに比べて差分をあまり壊さなくて済みます。

```zsh
git ls-files --others --exclude-standard -z | git add --intent-to-add --pathspec-from-file=- --pathspec-file-nul
```

## himari

このhimariプロジェクトはrioに変わるカスタムPreludeライブラリを提供することを目的としています。
このプロジェクト自身でもhimariライブラリを使えます。

```haskell
import Himari
```

ただし`Himari`モジュール自身がimportしているモジュールは循環参照の問題のためimport出来ません。

`Himari.Prelude`は外部モジュールしかimportしていないので、
循環参照の問題がある場合は以下のようにしてください。

```haskell
import Himari.Prelude
```

外部のプロジェクトで`Himari.Prelude`をわざわざimportする必要はないはずです。
`Himari`を直接importしてください。

# このプロジェクトのテストや品質保証の基準

このhimariプロジェクトのテストフレームワークには、
[sandwich: Yet another test framework for Haskell](https://hackage.haskell.org/package/sandwich)
を使用しています。

主要なAPIは
[Test.Sandwich](https://hackage.haskell.org/package/sandwich/docs/Test-Sandwich.html)
を参照してください。
テストモジュールは
[sandwich-discover](https://codedownio.github.io/sandwich/docs/discovery/)
で自動的に集めています。
`test/Spec`以下に置いたモジュールは全てテストとして扱われるので、
`tests :: TopSpec`をexportしてください。
テストではない補助のモジュールは`test/Spec`の外に置いてください。

sandwichはhspecにAPIを寄せていますが、
あくまで違うライブラリであることに注意してください。
特に以下の点がhspecと異なります。

- `shouldSatisfy`や`shouldReturn`はありません。
  `shouldBeJust`や`shouldContainPredicate`のような、
  値の中身を検査する関数を使ってください
- `shouldBe`などの関数にはfixity宣言がありません。
  右辺に演算子を含む式を書く時は括弧で囲むか、
  変数に束縛してから比較してください
- テストの間で値を共有するには`introduce`で導入して、
  `getContext`で取り出します
- QuickCheckのプロパティは、
  [sandwich-quickcheck](https://hackage.haskell.org/package/sandwich-quickcheck)
  の`introduceQuickCheck`の中で`prop`を使って定義します
