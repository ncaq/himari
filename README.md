# himari

[![CI](https://github.com/ncaq/himari/actions/workflows/check.yml/badge.svg)](https://github.com/ncaq/himari/actions/workflows/check.yml)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](https://github.com/ncaq/himari/blob/master/LICENSE)

[![Haskell](https://img.shields.io/badge/language-Haskell-5D4F85.svg)](https://www.haskell.org/)
[![Hackage](https://img.shields.io/hackage/v/himari.svg?logo=haskell)](https://hackage.haskell.org/package/himari)
[![Haddock](https://img.shields.io/badge/docs-Haddock-purple.svg)](https://hackage.haskell.org/package/himari/docs/Himari.html)

![Linux](https://img.shields.io/badge/linux-x86__64%20|%20ARM64-brightgreen?logo=linux&logoColor=white)
![macOS](https://img.shields.io/badge/macOS-ARM64-brightgreen?logo=apple&logoColor=white)
![Windows](https://img.shields.io/badge/windows-x86__64-brightgreen?logo=windows&logoColor=white)

A standard library for Haskell to replace rio

このプロジェクトは、
[commercialhaskell/rio: A standard library for Haskell](https://github.com/commercialhaskell/rio)
の思想を踏襲しつつ、
よりスムーズな開発が出来ることを目指した改良ライブラリです。

## 背景

私はrioの思想が好みで長く使っています。

しかしrioの好みではない点もいくつかあります。
単純に質の問題であれば私がコントリビュートすれば良いのですが、
非互換な選択である部分が多いため、
それは受け入れられないだろうと考えて、
rioに似たライブラリであるhimariを作成することにしました。

## 目標

### 依存関係が大きくなることを恐れない

例えばrioは依存関係を小さくしようと考えているのか、
[lens](https://hackage.haskell.org/package/lens)ではなく、
[microlens](https://hackage.haskell.org/package/microlens)を採用しています。

しかし実際のライブラリでは本家のlensに依存していることも多いです。
開発でも実際のlensを使いたいです。
その結果コンフリクトすることが多発します。

Haskellは静的にビルドする言語なので、
依存関係が多いことはあまり怖くありません。

ビルドした時に使わないデッドコードはコンパイラが勝手に消してくれます。

他にも使うとは限らない依存関係もドシドシimportしてしまいます。

バージョンごとの依存関係の解決が大変なのは、
Nixなどのパッケージマネージャのレイヤーで解決することにします。

### なるべくimportを一行で済ませることを目指します

himariは基本的には以下の一行で代替Preludeを提供することを目指します。

```haskell
import Himari
```

色々と書くのは面倒なので。
衝突しない範囲で大量にimportしてしまいます。

同じシンボル名をexportしていて衝突してしまうものは仕方がないので、
qualified importを使ってもらいます。

### 一般的な名前で直接使うことが稀なものは再エクスポートしない

再エクスポートした名前が定番のライブラリの名前と衝突すると、
利用側は`import Himari hiding (...)`を書く必要があります。

以下の両方に当てはまる名前は、
再エクスポートから隠します。

- 一般的な名前で、定番のライブラリの名前と衝突しやすい
- himariを使うコードが直接使うことは稀である

例えばlensの`Context`はHakyllの`Context`と衝突しますが、
lensを使うコードでも直接書くことは稀なので隠しています。
隠した名前も元のモジュールから明示的にimportすれば使えます。
この基準で名前を隠した`Control.Lens`と`Text.Casing`は、
himariが[`reexported-modules`で再公開](#build-depends)しているので、
`lens`や`casing`を`build-depends`に足す必要はありません。

一般的な名前でも、
himariを使うコードでよく使うものは衝突しても再エクスポートします。
よく使う名前を隠すと、
衝突が起きない多くのモジュールでもimportを書き足す必要が出るからです。
例えばUnliftIOの`try`はmegaparsecの`try`と衝突しますが、
himariを使うコードでよく使うので再エクスポートしています。

### なるべく独自のシンボルを定義しない

himariはrioで言う`RIO.Text`のような独自のシンボルを定義することをなるべく避けます。
開発メンバーやコーディングエージェントに独自のシンボルを使うことを守ってもらうのが難しいからです。
しばしばオリジナルのシンボルをimportしてしまい、
コードレビューなどで手戻りが発生します。

ただし`Himari.Prelude`のサブモジュールは存在します。
`Himari.Prelude.Aeson`などのシンボルです。
これはHaddockの制限により、
`hiding`を使ったre-exportはシンボルが全て展開されてしまうからです。
シンボルの展開が発生するとドキュメントが肥大化してしまいます。
サブモジュールでhidingを隠蔽することで、
`Himari.Prelude`のドキュメントをコンパクトに保っています。

これらのサブモジュールは`Himari.Prelude`から自動的にre-exportされるため、
rioの`RIO.Text`のように個別にimportする必要はありません。
ユーザから見ると直接扱う必要は基本的にないということです。

万が一誤ってサブモジュールを直接importした場合でも、
`Himari.Prelude`と重複importすることになり、
GHCが警告を出してくれるので、
気が付きやすいです。

## テンプレート

Nix Flakesで新しくプロジェクトを作る場合は、
[ncaq/nix-templates: Flake templates](https://github.com/ncaq/nix-templates)
にあるhimariを使うテンプレートを利用できます。

テンプレートには、
[セットアップ](#セットアップ)で説明している設定が最初から含まれています。

プロジェクトのディレクトリで以下のどちらかのコマンドを実行してください。

### haskell-himari

nixpkgsのHaskellパッケージセットを使うテンプレートです。

```console
nix flake init -t 'github:ncaq/nix-templates#haskell-himari'
```

### haskell-nix-himari

[haskell.nix](https://ican-group.github.io/haskell.nix/)を使うテンプレートです。

haskell-himariに比べると重量級ですが、
Cabalのソルバーによる柔軟な依存解決などの恩恵を受けられます。

```console
nix flake init -t 'github:ncaq/nix-templates#haskell-nix-himari'
```

## セットアップ

himariを使うプロジェクトでは、
以下の設定ファイルをセットアップすることを強く推奨します。

設定ファイルの先頭の行には、
コピー元のhimariのバージョンが書かれています。
以下のコマンドのURLは、
このREADMEと同じバージョンのリリースのタグを指しています。
依存しているhimariのバージョンが違う場合は、
URLのタグをそのバージョンに合わせてください。

### build-depends

himariは、
hlintの規約でqualified importして使うモジュールを、
Cabalの`reexported-modules`で元の名前のまま再公開しています。
`Data.Text`や`Data.ByteString`や`Data.Map.Strict`などです。

そのため以下のようなimportのためだけに、
`text`や`bytestring`や`containers`などを`build-depends`に書く必要はありません。

```haskell
import Data.Map.Strict qualified as Map
import Data.Text qualified as T
import Himari
```

```cabal
  build-depends:
    himari
```

再公開しているモジュールは、
[himari.cabal](./himari.cabal)の`reexported-modules`を参照してください。
hlintの規約で別名を決めているモジュールのうち、
`base`以外のパッケージのものです。
加えて、
一般的な名前を隠して再エクスポートしている`Control.Lens`と`Text.Casing`も再公開しています。
隠した名前を元のモジュールからimportする時に、
`lens`や`casing`を`build-depends`に書かずに済みます。

以下の点に注意してください。

- 再公開していないモジュールを使う場合は、
  これまで通りそのパッケージを`build-depends`に書いてください。
  例えば`Data.Text.Encoding`や`Data.ByteString.Builder`です。
- `text`などのバージョンはhimariの`build-depends`の範囲から選ばれます。
  特定のバージョンの範囲が必要な場合は、
  利用側の`build-depends`にも書いてください。
- 利用側が`text`などに直接依存したままでも、
  モジュールが曖昧になってコンパイルが通らなくなることはありません。
  同じ名前で再公開したモジュールは元のモジュールと同じものとして扱われるためです。
- GHCの`-Wunused-packages`は、
  元のパッケージに直接依存している場合はimportをそのパッケージの利用として数えます。
  そのため不要になった`text`などを`build-depends`に残していても警告は出ません。
  不要になった依存は手で消してください。

### hlint

himariは部分関数を除去する代わりに、
hlintで警告を出すことで対処しています。
プロジェクトルートにある[.hlint.yaml](./.hlint.yaml)ファイルをコピーしてください。
既存の`.hlint.yaml`がある場合はマージしてください。

```console
curl -L 'https://raw.githubusercontent.com/ncaq/himari/v1.1.7.0/.hlint.yaml' -o '.hlint.yaml'
```

### fourmolu

[fourmolu](https://github.com/fourmolu/fourmolu)はHaskellのフォーマッタです。
fourmoluは演算子の優先順位(fixity)を正しく解決するために、
カスタムPreludeがどのモジュールをre-exportしているかを知る必要があります。

プロジェクトルートにある、
[fourmolu.yaml](./fourmolu.yaml)ファイルの、
`reexports`セクションをコピーしてください。
既存の`fourmolu.yaml`がある場合は`reexports`セクションをマージしてください。

```console
curl -L 'https://raw.githubusercontent.com/ncaq/himari/v1.1.7.0/fourmolu.yaml' -o 'fourmolu.yaml'
```

> [!NOTE]
> fourmolu.yamlにはhimari固有のフォーマット設定(indentation, column-limitなど)も含まれています。
> 素朴な設定ですが、プロジェクトに合わせて適宜変更してください。

### 言語拡張

cabalファイルでは、
以下の言語の版と言語拡張を有効にすることを推奨します。
`NoImplicitPrelude`は、
`Prelude`の代わりに`import Himari`を使うために必要です。

<!-- generate-hlint: language-extensions begin -->

```cabal
default-language: GHC2024
default-extensions:
  ApplicativeDo
  BlockArguments
  CPP
  DefaultSignatures
  DerivingVia
  DuplicateRecordFields
  FunctionalDependencies
  LexicalNegation
  LinearTypes
  MonadComprehensions
  MultiWayIf
  NegativeLiterals
  NoFieldSelectors
  NoImplicitPrelude
  OverloadedLabels
  OverloadedRecordDot
  OverloadedStrings
  ParallelListComp
  PatternSynonyms
  QualifiedDo
  QuantifiedConstraints
  QuasiQuotes
  RecordWildCards
  RecursiveDo
  StrictData
  TemplateHaskell
  TypeData
  TypeFamilies
  TypeFamilyDependencies
  ViewPatterns
```

<!-- generate-hlint: language-extensions end -->

この一覧は、
`.hlint.yaml`がコードを解析する時に有効にする言語拡張と同じものです。
一覧に無い言語拡張を`default-extensions`に加えると、
hlintがその言語拡張を使ったコードを解析できないことがあります。
その場合は使うモジュールの先頭の`LANGUAGE`プラグマで有効にしてください。

himari自身のcabalファイルは、
`DerivingVia`と`TemplateHaskell`を`default-extensions`に含めていません。
`Safe`とマークしたモジュールではこれらの言語拡張を有効にできないので、
使うモジュールでだけ有効にしているためです。
Safe Haskellを使わないプロジェクトでは、
一覧の通りに有効にして問題ありません。

### 設定ファイルをhimariの更新に追従させる

コピーした設定ファイルは、
himariを更新しても自動では変わりません。
himariを更新したら設定ファイルも更新してください。

Nixのflakeを使っているプロジェクトでは、
himariのflakeの`lib`が提供する関数で、
設定ファイルの更新と検査ができます。
`lib`はhaskell.nixを評価せずに使えます。
更新と検査のコマンドはHaskellで書かれていて、
渡したnixpkgsの`haskellPackages`でhimariと一緒にビルドします。

flakeのinputにhimariを追加します。

```nix
inputs.himari.url = "github:ncaq/himari/v1.1.7.0";
```

[flake-parts](https://flake.parts/)の`perSystem`では、
以下のように更新のコマンドと検査を追加します。

```nix
perSystem =
  { pkgs, ... }:
  {
    apps.update-himari-config = {
      type = "app";
      program = pkgs.lib.getExe (inputs.himari.lib.mkConfigFilesUpdate pkgs);
    };
    checks.himari-config-files = inputs.himari.lib.mkConfigFilesCheck pkgs {
      ".hlint.yaml" = ./.hlint.yaml;
      "fourmolu.yaml" = ./fourmolu.yaml;
    };
  };
```

以下のコマンドで、
Gitのリポジトリのルートにある設定ファイルを、
inputでロックしているバージョンのhimariのものに上書きします。

```console
nix run .#update-himari-config
```

引数にファイルの名前を並べると、
そのファイルだけを更新します。
独自の設定をマージしたファイルは、
上書きせずに差分を見て手でマージしてください。

```console
nix run .#update-himari-config -- .hlint.yaml
```

`mkConfigFilesCheck`は、
手元の設定ファイルがinputでロックしているバージョンのhimariのものと一致することを検査します。
一致しない場合は、
差分と更新のコマンドを表示して失敗します。
himariのinputを更新した時に、
設定ファイルの更新を忘れていれば`nix flake check`で気が付けます。

内容をバイト単位で比べるので、
独自の設定をマージしたファイルは検査の対象から外してください。
フォーマッターが設定ファイルを書き換える場合も一致しなくなるので、
設定ファイルをフォーマッターの対象から外してください。
設定ファイルそのものは`inputs.himari.lib.configFiles`で参照できます。

himariのflakeの`apps`には更新のコマンドを置いていません。
`nix run`はappを探す時にhimariのflakeの`packages`も評価するので、
haskell.nixの評価が必要になってしまうためです。

### AIエージェント向けのプラグイン

himariとAIエージェントを組み合わせて開発する時には、
[ncaq/konoka: AI prompts, agents, and skills as loadable plugins.](https://github.com/ncaq/konoka)
というマーケットプレイスで開発している、
[haskell-tasukeプラグイン](https://github.com/ncaq/konoka/tree/master/plugins/haskell-tasuke)
を利用することを強く推奨します。

セットアップ方法はリポジトリにあるREADMEを参照してください。

konokaリポジトリのREADMEに従ってマーケットプレイスを追加し、
その後haskell-tasukeプラグインのREADMEに従ってインストールしてください。

一般的なHaskellの開発にも役立つプラグインにしていますが、
特にhimariを利用するのにフィットするようになっています。

現在はClaude Codeでのみ動作確認をしています。

## 注意

> [!IMPORTANT]
> himariはrioとは完全に同じように使えるわけではありません。
> ここで主な注意点を挙げます。

### 重大なランタイムの非互換性

#### ログの出力先の変更

rioは基本的に標準出力にログを出力しますが、
himariはデフォルトのセットアップ手順に従うと標準エラー出力にログを出力します。

ログは標準エラー出力に出すべきだと考えているためです。

変更したい時は出力先を`stderr`から`stdout`などに変更することで簡単に変更可能です。

### 部分関数への対処方法の違い

rioは部分関数を独自のモジュールでexportして提供していますが、
himariはそのままオリジナルのモジュールを使う方針です。

よってhimariは部分関数を除去していません。

なのでhimariはhlintのルールで警告を出すことで対処しています。
詳細は[セットアップ](#セットアップ)を参照してください。

## 互換性の方針

himariのバージョン番号は、
[PVP](https://pvp.haskell.org/)と同じ`A.B.C.D`の形式です。
しかし何を破壊的変更として扱うかはPVPと異なります。

### 破壊的変更として扱うもの

- ランタイムの動作が静かに変わる変更
- コンパイル時に検出されても、アプリケーション側が多数の設計変更を強いられる変更

型や呼び出しの構造を直す必要がある変更は後者に当たります。

### 破壊的変更として扱わないもの

- 再エクスポートの追加
- 再エクスポートの削除
- hlintのルールの追加や変更

再エクスポートを追加すると、
利用側の名前と衝突してコンパイルが通らなくなることがあります。
再エクスポートを削除すると、
その名前を使っていた利用側のコンパイルが通らなくなります。
PVPは後者をメジャーバージョンの更新が必要な変更としています。

しかしどちらもコンパイラが検出するので変更にすぐ気が付けます。
importの追加や`hiding`や修飾のような機械的な書き換えで追随できます。
そのためhimariでは破壊的変更として扱いません。

himariは依存ライブラリのモジュールを丸ごと再エクスポートしています。
依存ライブラリがシンボルを追加するだけでもhimariのexportは変わるので、
himariの側だけで厳密に管理しても利用側が得られる保証は小さいです。

hlintのルールは助言であって、
コンパイルされるAPIではありません。
ルールが変わると利用側に新しい警告が出ることがありますが、
破壊的変更として扱いません。

### バージョン番号の上げ方

- `A.B`: 破壊的変更
- `C`: 機能の追加、再エクスポートの追加と削除、新しい方針のhlintのルールの追加
- `D`: バグの修正、hlintのルールの修正、依存関係の範囲の変更

hlintのルールの追加でも、
既存のルールの意図から漏れていた警告を補うものは、
ルールの修正として`D`で扱います。

## Nix

このプロジェクトは開発環境として、
[haskell.nix](https://ican-group.github.io/haskell.nix/)
を使用しています。

あくまで開発環境として利用しているだけなので、
himariを使うのにnixを利用する必要はありません。

### nixpkgsの`haskellPackages`で使う

nixpkgsの`haskellPackages`にもhimariは入っていますが、
バージョンが古かったり、
`broken`になっていてビルドできなかったりすることがあります。

このflakeは、
nixpkgsのHaskellパッケージセットにこのリポジトリのhimariを足すoverlayを提供しています。
nixpkgsのhimariの`broken`が外れて、
利用しているnixpkgsに届くまでの間の手段です。
nixpkgsのものより新しいhimariを使いたい場合にも使えます。

flakeのinputにhimariを追加します。

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    himari.url = "github:ncaq/himari";
  };
}
```

nixpkgsに`overlays.default`を当てると、
`haskellPackages.himari`がこのリポジトリのhimariになります。
`haskell.packages.ghc912`のような他のGHCのパッケージセットにも同じように足されます。

```nix
pkgs = import nixpkgs {
  inherit system;
  overlays = [ himari.overlays.default ];
};
```

NixOSやhome-managerの設定では`nixpkgs.overlays`に追加します。

```nix
nixpkgs.overlays = [ inputs.himari.overlays.default ];
```

Haskellのパッケージセットに直接当てたい場合は`lib.haskellOverlay`を使います。
`hfinal: hprev: { himari = ...; }`の形の関数です。

```nix
haskellPackages = pkgs.haskellPackages.extend himari.lib.haskellOverlay;
```

以下の点に注意してください。

- himariのflakeのinputであるhaskell.nixなどが、
  利用側の`flake.lock`に記録されます。
  これらを`flake.lock`に入れたくない場合は、
  `flake = false`でhimariのソースだけをinputにして、
  `callCabal2nix`で組んでください
- overlayはhimariの`nixpkgs`のinputやhaskell.nixを使わず、
  overlayを当てたnixpkgsでビルドします。
  なので`inputs.himari.inputs.nixpkgs.follows`のように、
  nixpkgsを揃える必要はありません
- 依存パッケージはoverlayを当てたnixpkgsのものを使います。
  himariのCIが検証しているのは、
  このリポジトリの`flake.lock`で固定したnixpkgsだけです。
  依存パッケージのバージョンがhimariの依存関係の範囲を満たさないと、
  ビルドに失敗することがあります
- `callCabal2nix`はIFD(Import From Derivation)を使うので、
  `allow-import-from-derivation`を無効にした環境では評価できません

### `nix flake show`が失敗する場合

haskell.nixはIFD(Import From Derivation)を使用するため、
複数システムをサポートするflakeで`nix flake show`を実行すると、
異なるシステム向けのビルドを評価しようとして失敗することがあります。

これはhaskell.nixの既知の制限であり、
現在のところ完全な回避策はありません。
