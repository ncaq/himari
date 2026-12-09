-- | 評価結果のYAMLへの書き出し。
module GenerateHlint.Yaml
  ( versionComment
  , isVersionComment
  , header
  , render
  , verify
  ) where

import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Yaml qualified as Yaml
import GenerateHlint.Exception
import Himari

-- | 利用側にコピーされる設定ファイルの先頭に書く、コピー元のhimariのバージョンを示す行。
-- 改行は含みません。
--
-- 最初の引数はhimariのバージョン、次の引数は設定ファイルを読むツールの名前です。
-- 利用側でコピーが古くなっていることに気付けるように、
-- どの設定ファイルでも同じ形の行にして、先頭の行を見ればバージョンが分かるようにします。
versionComment :: Text -> Text -> Text
versionComment version tool = "# himari " <> version <> " " <> tool <> " configuration"

-- | 行が`versionComment`で作ったバージョンを示す行かどうか。
-- バージョンは問わず、最初の引数のツールの行かどうかだけを判定します。
isVersionComment :: Text -> Text -> Bool
isVersionComment tool line =
  "# himari " `T.isPrefixOf` line && (" " <> tool <> " configuration") `T.isSuffixOf` line

-- | 生成するファイルの先頭に付けるコメント。
-- 引数はhimariのバージョンです。
header :: Text -> Text
header version =
  T.unlines
    [ versionComment version "hlint"
    , "#"
    , "# このファイルはDhallによって自動生成されています。"
    , "# 直接編集しないでください。"
    , "#"
    , "# himariが推奨するスタイルを機械的にチェックするためのhlint設定ファイルです。"
    , "# 部分関数や危険な関数の使用を警告したり、"
    , "# より可読性の高いパターンを提案します。"
    , "#"
    , "# 使い方:"
    , "#   * このファイルをプロジェクトルートに .hlint.yaml としてコピー"
    , "#   * または .hlint.yaml から参照: - arguments: [--hint=path/to/this/.hlint.yaml]"
    , "#"
    , "# 導入と更新の方法はREADMEを参照してください。"
    , "# https://github.com/ncaq/himari#セットアップ"
    ]

-- | 評価結果をコメント付きのYAMLにします。
-- 最初の引数はヘッダーに書くhimariのバージョンです。
--
-- YAMLの書き出しにはlibyamlを使います。
-- `dhall-to-yaml`が使っている`aeson-yaml`は`a: b`のような文字列をクォートせず、
-- 壊れたYAMLを書き出すことがあるためです。
-- 長いメッセージが途中で折り返されないように行の幅は無制限にします。
--
-- 出力したYAMLは`verify`で確かめてから返します。
-- 見た目は後段のフォーマッターが整えます。
render :: (MonadThrow m) => Text -> Value -> m ByteString
render version rules = do
  case rules of
    Array _ -> pure ()
    _ -> throwM RulesNotList
  let format = Yaml.setWidth Nothing Yaml.defaultFormatOptions
      encodeOptions = Yaml.setFormat format Yaml.defaultEncodeOptions
  verify rules $ TE.encodeUtf8 (header version) <> Yaml.encodeWith encodeOptions rules

-- | YAMLを読み直して、元の値と一致する場合だけそのまま返します。
-- クォートの漏れや整形の不具合で意味の変わったYAMLを書き出してしまうことを防ぎます。
verify :: (MonadThrow m) => Value -> ByteString -> m ByteString
verify rules output = case Yaml.decodeEither' output of
  Left err -> throwM . GeneratedYamlUnreadable . T.pack $ Yaml.prettyPrintParseException err
  Right reread
    | reread == rules -> pure output
    | otherwise -> throwM GeneratedYamlChanged
