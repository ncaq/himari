-- | Gitで管理している全てのcabalファイルをcabal-gildで整形します。
--
-- cabal-gildはモジュールの自動発見の指示を書いたcabalファイルの、
-- `exposed-modules`などをHaskellのソースファイルから書き換えます。
-- そのためHaskellのソースファイルが変わっただけでもcabalファイルを整形し直す必要があります。
-- treefmtは変更されたファイルだけを渡しますが、
-- 変更されたHaskellのソースファイルがどのcabalファイルに属するかを調べるのは手間なので、
-- 渡されたファイルに関わらず全てのcabalファイルを整形します。
-- treefmt-nixの上流では、
-- 変更されたファイルだけを修正したいと言われてマージされていませんが、
-- ローカルで使う分には問題ありません。
-- <https://github.com/numtide/treefmt-nix/pull/384>
module FormatCabal
  ( FormatCabalException (..)
  , run
  , trackedCabalFiles
  , formatWith
  ) where

import Control.Monad.Catch (MonadThrow, throwM)
import Data.ByteString qualified as B
import Data.ByteString.Lazy qualified as BL
import Data.Foldable (for_, toList)
import Data.List.NonEmpty (NonEmpty)
import Data.List.NonEmpty qualified as NE
import Data.Maybe (catMaybes)
import Data.Text (Text)
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import GHC.Generics (Generic)
import System.Exit (ExitCode (..))
import System.FilePath (takeDirectory, (</>))
import System.Process.Typed (proc, readProcess, setWorkingDir)
import UnliftIO (Exception (..), MonadUnliftIO, catchIO, pooledForConcurrently)
import UnliftIO.Directory (getCurrentDirectory)
import Prelude

-- | このコマンドが原因を説明できる失敗。
data FormatCabalException
  = -- | 外部のコマンドを起動できなかった。コマンドの名前と理由を持ちます。
    CommandNotStarted FilePath Text
  | -- | Gitで管理しているファイルの一覧を取れなかった。gitの標準エラー出力を持ちます。
    ListFilesFailed Text
  | -- | 整形に失敗したcabalファイルがあった。
    -- ファイルごとに終了コードと標準エラー出力を持ちます。
    FormatFailed (NonEmpty (FilePath, Int, Text))
  deriving stock (Eq, Generic, Show)

instance Exception FormatCabalException where
  displayException = T.unpack . message

-- | 失敗の原因を人間に説明する文章。
message :: FormatCabalException -> Text
message = \case
  CommandNotStarted command reason ->
    T.pack command <> "を起動できませんでした。PATHにあるか確認してください。\n" <> reason
  ListFilesFailed reason ->
    "Gitで管理しているcabalファイルの一覧を取れませんでした。\n" <> reason
  FormatFailed failures -> T.intercalate "\n" $ failed <$> toList failures
 where
  failed (path, code, output) =
    T.pack path <> "の整形が終了コード" <> T.show code <> "で失敗しました。\n" <> output

-- | カレントディレクトリの下でGitで管理している全てのcabalファイルを整形します。
run :: (MonadThrow m, MonadUnliftIO m) => m ()
run = formatWith "cabal-gild" =<< trackedCabalFiles =<< getCurrentDirectory

-- | 指定したディレクトリの下でGitで管理しているcabalファイルのパスを返します。
trackedCabalFiles :: (MonadThrow m, MonadUnliftIO m) => FilePath -> m [FilePath]
trackedCabalFiles dir = do
  -- ファイルの名前に改行などが含まれても分けられるように、NUL文字で区切らせます。
  (exitCode, out, err) <- readCommand dir "git" ["ls-files", "-z", "--", "*.cabal"]
  case exitCode of
    ExitSuccess ->
      pure
        . fmap ((dir </>) . T.unpack . TE.decodeUtf8Lenient)
        . filter (not . B.null)
        . B.split 0
        $ BL.toStrict out
    ExitFailure _ -> throwM . ListFilesFailed $ decodeOutput err

-- | 指定したコマンドをcabal-gildとして、cabalファイルを並行に整形します。
-- 失敗したファイルがあっても他のファイルの整形は続けて、
-- 最後に失敗を全てまとめて`FormatFailed`として送出します。
formatWith :: (MonadThrow m, MonadUnliftIO m) => FilePath -> [FilePath] -> m ()
formatWith command files = do
  results <- pooledForConcurrently files \path -> do
    (exitCode, _, err) <- readCommand (takeDirectory path) command ["--io", path]
    pure case exitCode of
      ExitSuccess -> Nothing
      ExitFailure code -> Just (path, code, decodeOutput err)
  for_ (NE.nonEmpty $ catMaybes results) $ throwM . FormatFailed

-- | 作業ディレクトリでコマンドを実行して、終了コードと標準出力と標準エラー出力を返します。
-- 起動できなかった場合は`CommandNotStarted`を送出します。
readCommand
  :: (MonadThrow m, MonadUnliftIO m)
  => FilePath
  -> FilePath
  -> [String]
  -> m (ExitCode, BL.ByteString, BL.ByteString)
readCommand dir command arguments =
  readProcess (setWorkingDir dir $ proc command arguments) `catchIO` \exception ->
    throwM . CommandNotStarted command . T.pack $ displayException exception

decodeOutput :: BL.ByteString -> Text
decodeOutput = TE.decodeUtf8Lenient . BL.toStrict
