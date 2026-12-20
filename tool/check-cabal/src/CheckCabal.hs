-- | パッケージごとに`cabal check`を実行します。
--
-- `cabal check`はファイルを受け取らず、カレントディレクトリのパッケージを検査します。
-- treefmtは変更されたcabalファイルを渡すので、
-- そのファイルのディレクトリに移って`cabal check`を実行します。
-- こうすることでリポジトリのルート以外にあるパッケージも検査できます。
module CheckCabal
  ( CheckCabalException (..)
  , PackageCheck (..)
  , run
  , packageDirectories
  , checkWith
  ) where

import Control.Monad (unless)
import Control.Monad.Catch (MonadThrow, throwM)
import Data.ByteString.Lazy qualified as BL
import Data.Containers.ListUtils (nubOrd)
import Data.Foldable (for_, toList)
import Data.List.NonEmpty (NonEmpty)
import Data.List.NonEmpty qualified as NE
import Data.Text (Text)
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.IO.Utf8 qualified as TO
import GHC.Generics (Generic)
import System.Exit (ExitCode (..))
import System.FilePath (takeDirectory)
import System.Process.Typed (proc, readProcess, setWorkingDir)
import UnliftIO (Exception (..), MonadUnliftIO, catchIO, liftIO, pooledForConcurrently)
import Prelude

-- | このコマンドが原因を説明できる失敗。
data CheckCabalException
  = -- | cabalを起動できなかった。コマンドの名前と理由を持ちます。
    CommandNotStarted FilePath Text
  | -- | 検査に失敗したパッケージがあった。パッケージのディレクトリを持ちます。
    CheckFailed (NonEmpty FilePath)
  deriving stock (Eq, Generic, Show)

instance Exception CheckCabalException where
  displayException = T.unpack . message

-- | 失敗の原因を人間に説明する文章。
message :: CheckCabalException -> Text
message = \case
  CommandNotStarted command reason ->
    T.pack command <> "を起動できませんでした。PATHにあるか確認してください。\n" <> reason
  CheckFailed directories ->
    "cabal checkが失敗したパッケージがあります: " <> T.unwords (T.pack <$> toList directories)

-- | 1つのパッケージを検査した結果。
data PackageCheck = PackageCheck
  { directory :: FilePath
  -- ^ パッケージのディレクトリ。
  , exitCode :: ExitCode
  , output :: Text
  -- ^ 標準出力と標準エラー出力を繋げたもの。
  }
  deriving stock (Eq, Generic, Show)

-- | 渡されたcabalファイルのパッケージを全て検査して、出力を表示します。
-- 失敗したパッケージがあれば、全てを検査した後に`CheckFailed`を送出します。
run :: (MonadThrow m, MonadUnliftIO m) => [FilePath] -> m ()
run files = do
  checks <- checkWith "cabal" $ packageDirectories files
  for_ checks \check ->
    unless (T.null check.output) . liftIO . TO.putStr $
      T.pack check.directory <> ":\n" <> check.output
  for_ (NE.nonEmpty [check.directory | check <- checks, check.exitCode /= ExitSuccess]) $
    throwM . CheckFailed

-- | cabalファイルのパスから、検査するパッケージのディレクトリを重複なく返します。
-- ファイルが渡されなかった場合はカレントディレクトリのパッケージを検査します。
packageDirectories :: [FilePath] -> [FilePath]
packageDirectories = \case
  [] -> ["."]
  files -> nubOrd $ takeDirectory <$> files

-- | 指定したコマンドをcabalとして、パッケージのディレクトリごとに並行に検査します。
-- 結果はディレクトリと同じ順に並びます。
checkWith :: (MonadThrow m, MonadUnliftIO m) => FilePath -> [FilePath] -> m [PackageCheck]
checkWith command directories = pooledForConcurrently directories \directory -> do
  (exitCode, out, err) <-
    readProcess (setWorkingDir directory $ proc command ["check"]) `catchIO` \exception ->
      throwM . CommandNotStarted command . T.pack $ displayException exception
  pure PackageCheck{output = TE.decodeUtf8Lenient . BL.toStrict $ out <> err, ..}
