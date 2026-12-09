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

### `CHANGELOG.md`

[Keep a Changelog](https://keepachangelog.com/en/1.1.0/)形式で変更履歴を管理しています。

このChangeLogは英語で記述してください。

行は最大100文字の長さまで収めてください。

編集したあとは`nix fmt`で正しく書けているかチェックしてください。

`changelog-lint`を使うには`.changelog-lint.toml`をconfigとして使う必要があるため、
簡単に実行するために`nix fmt`を使用してください。

#### 破壊的変更の基準

何を破壊的変更として扱うかはPVPと異なります。
`README.md`の「互換性の方針」に従ってください。

- ランタイムの動作が静かに変わる変更は破壊的変更です
- コンパイル時に検出されても、
  アプリケーション側が多数の設計変更を強いられる変更は破壊的変更です
- 再エクスポートの追加や削除は破壊的変更ではありません。
  コンパイラが検出し、
  importの追加や`hiding`や修飾で追随できるからです
- hlintのルールの追加や変更は破壊的変更ではありません

破壊的変更ではない変更に対して、
以下のことをしないでください。

- バージョンの`A.B`を上げる
- コミットメッセージに`!`や`BREAKING CHANGE`を付ける
- IssueやPRに`Type: Breaking Change`ラベルを付ける

バージョン番号は、
破壊的変更で`A.B`を、
機能の追加と再エクスポートの追加や削除とhlintのルールの追加で`C`を、
修正で`D`を上げます。

#### 開発者用ツールのバージョン変更は記載しない

ライブラリ利用者に影響しない開発者用ツール・テスト専用依存のバージョン更新はCHANGELOGに記載しない。

## hlint

`.hlint.yaml`ファイルを生成するためのDhallソースコードが配置されています。

```zsh
nix run '.#generate-hlint'
```

コマンドで`.hlint.yaml`が新しく生成されます。

生成は`tool/generate-hlint`のHaskell製のコマンドが行います。
Dhallの評価からYAMLの書き出し、
treefmtによる整形までをこのコマンドが担当します。

`nix flake check`は、
`.hlint.yaml`がDhallソースから生成したものと一致することも検査します。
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

Hackageのdhallとdhall-jsonは依存の上限が古く、
himariと同じビルド計画に入れられないので、
`cabal.project`には含めずにnixpkgsの`haskellPackages`でビルドしています。

```zsh
nix build '.#generate-hlint'
```

でビルドとテストが実行されます。

## src

カスタムPreludeとしてのhimariライブラリのソースコードが配置されています。

## test

動作を継続的にある程度確認するためのテストコードが配置されています。

# Nix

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
