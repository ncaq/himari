-- | Dhallソース以外の、生成の元にするファイルの読み込み。
module GenerateHlint.Source
  ( readSourceText
  , readVersion
  ) where

import Data.ByteString qualified as B
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Distribution.Package (packageVersion)
import Distribution.PackageDescription.Parsec (parseGenericPackageDescriptionMaybe)
import Distribution.Pretty (prettyShow)
import GenerateHlint.Exception
import Himari

-- | ファイルの内容をバイト列として読みます。
readSourceBytes :: (MonadIO m, MonadThrow m) => FilePath -> m ByteString
readSourceBytes path = do
  exists <- doesFileExist path
  unless exists . throwM $ SourceFileNotFound path
  liftIO $ B.readFile path

-- | UTF-8のファイルの内容を読みます。
-- ロケールの文字コードに左右されないように、バイト列として読んでからUTF-8として解釈します。
readSourceText :: (MonadIO m, MonadThrow m) => FilePath -> m Text
readSourceText path = do
  bytes <- readSourceBytes path
  either (throwM . SourceFileNotUtf8 path . T.pack . displayException) pure $ TE.decodeUtf8' bytes

-- | cabalファイルからパッケージのバージョンを読みます。
--
-- 生成するファイルにバージョンを書くために使います。
-- バージョンを手で書き写すとリリースの時に更新を忘れるので、
-- cabalファイルを唯一の情報源にします。
-- 行を素朴に探すとフィールド名の大文字小文字やレイアウトの違いを見落とすので、
-- Cabalのパーサーで解析します。
readVersion :: (MonadIO m, MonadThrow m) => FilePath -> m Text
readVersion path = do
  bytes <- readSourceBytes path
  case parseGenericPackageDescriptionMaybe bytes of
    Nothing -> throwM $ CabalFileUnreadable path
    Just description -> pure . T.pack . prettyShow $ packageVersion description
