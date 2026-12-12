-- | 既存のファイルの検査。
module GenerateHlint.Check
  ( check
  ) where

import Data.Algorithm.Diff (getGroupedDiff)
import Data.Algorithm.DiffOutput (ppDiff)
import Data.ByteString qualified as B
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import GenerateHlint.Exception
import GenerateHlint.Formatter
import GenerateHlint.Generate
import Himari

-- | プロジェクトルートの生成するファイルが全て生成結果と一致することを検査します。
-- 存在しないファイルがある場合は`GeneratedFileNotFound`を送出します。
-- 一致しないファイルがある場合は、
-- 一致しないファイルの差分を全て持った`GeneratedFilesOutOfDate`を送出します。
check :: (MonadThrow m, MonadUnliftIO m) => Formatter m -> Maybe FilePath -> FilePath -> m ()
check formatter dhallCache root = do
  generated <- generate formatter dhallCache root
  differences <- for generated \file -> do
    let path = root </> file.path
    exists <- doesFileExist path
    unless exists . throwM $ GeneratedFileNotFound path
    committed <- liftIO $ B.readFile path
    pure $
      if committed == file.content
        then Nothing
        else Just (path, diffText committed file.content)
  for_ (NE.nonEmpty $ catMaybes differences) $ throwM . GeneratedFilesOutOfDate

-- | 行単位の差分を人間が読める形にします。
diffText :: ByteString -> ByteString -> Text
diffText old new = T.pack . ppDiff $ getGroupedDiff (toLines old) (toLines new)
 where
  toLines = fmap T.unpack . T.lines . TE.decodeUtf8Lenient
