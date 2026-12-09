-- | 生成するファイルの内容の生成。
module GenerateHlint.Generate
  ( Generated (..)
  , generate
  ) where

import Data.Text.Encoding qualified as TE
import GenerateHlint.Dhall
import GenerateHlint.Formatter
import GenerateHlint.Fourmolu
import GenerateHlint.Path
import GenerateHlint.Readme
import GenerateHlint.Source
import GenerateHlint.Yaml
import Himari

-- | 生成したファイルの内容。
data Generated = Generated
  { path :: FilePath
  -- ^ プロジェクトルートから見た書き出し先。
  , content :: ByteString
  }
  deriving stock (Eq, Generic, Show)

-- | プロジェクトルートのソースから、生成するファイルの内容を全て作ります。
-- ファイルには書き込みません。
--
-- 2番目の引数はDhallのimportのキャッシュとして使うディレクトリです。
--
-- 生成するのは以下のファイルです。
-- どれもhimari.cabalのバージョンを書くので、バージョンを上げたら再生成が必要です。
--
-- * `.hlint.yaml`: Dhallソースから全体を生成します。
--   整形した後の内容も読み直して、Dhallの評価結果と一致することを確かめます。
-- * `fourmolu.yaml`: 手書きの内容の先頭のバージョンの行だけを書き換えます。
-- * `README.md`: 手書きの内容のうち、
--   リリースのタグを指す参照と、Dhallソースから書き写す言語拡張の一覧だけを書き換えます。
generate
  :: (MonadThrow m, MonadUnliftIO m) => Formatter m -> Maybe FilePath -> FilePath -> m [Generated]
generate formatter dhallCache root = do
  rules <- evaluateRules dhallCache (root </> dhallSourcePath)
  version <- readVersion (root </> cabalFilePath)
  rendered <- render version rules
  formatted <- formatter (root </> hlintYamlPath) rendered
  hlintYaml <- verify rules formatted
  fourmoluYaml <- stampVersion version <$> readSourceText (root </> fourmoluYamlPath)
  readme <- stampReadme (root </> readmePath) version rules =<< readSourceText (root </> readmePath)
  pure
    [ Generated{path = hlintYamlPath, content = hlintYaml}
    , Generated{path = fourmoluYamlPath, content = TE.encodeUtf8 fourmoluYaml}
    , Generated{path = readmePath, content = TE.encodeUtf8 readme}
    ]
