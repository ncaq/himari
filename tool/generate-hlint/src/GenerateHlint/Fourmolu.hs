-- | `fourmolu.yaml`の先頭のバージョンの行の書き換え。
module GenerateHlint.Fourmolu
  ( stampVersion
  ) where

import Data.Text qualified as T
import GenerateHlint.Yaml
import Himari

-- | `fourmolu.yaml`の内容の先頭の行を、指定したバージョンを示す行にします。
-- 最初の引数はhimariのバージョンです。
--
-- `fourmolu.yaml`は手書きのファイルなので、全体は生成せずに先頭の行だけを扱います。
-- 先頭の行が既にバージョンを示す行ならば置き換えて、そうでなければ先頭に追加します。
-- 2行目以降は手書きの内容をそのまま残します。
stampVersion :: Text -> Text -> Text
stampVersion version content = versionComment version tool <> "\n" <> body
 where
  tool = "fourmolu"
  (firstLine, rest) = T.breakOn "\n" content
  body
    | isVersionComment tool firstLine = T.drop 1 rest
    | otherwise = content
