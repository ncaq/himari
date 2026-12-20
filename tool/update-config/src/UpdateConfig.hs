-- | 利用側の手元にある設定ファイルのコピーをhimariのもので上書きします。
--
-- flakeの`mkConfigFilesUpdate`がこのコマンドを利用側のnixpkgsでビルドして、
-- himariの設定ファイルを集めたディレクトリを`--source-dir`で渡します。
-- 書き出す先はGitのリポジトリのルートなので、
-- どのディレクトリから実行しても同じ場所を更新します。
--
-- 書き出した後に整形はしません。
-- 利用側のフォーマッターで整形すると、
-- `mkConfigFilesCheck`の検査で一致しなくなるためです。
-- コミットもしません。
-- 差分を確かめてから人がコミットの単位を決めるためです。
module UpdateConfig
  ( Options (..)
  , UpdateConfigException (..)
  , run
  , configNames
  , findRepositoryRoot
  , updateConfigFiles
  ) where

import Data.ByteString.Lazy qualified as BL
import Data.List qualified as L
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.IO.Utf8 qualified as TO
import Himari
import System.Posix.Files (setFileMode)
import System.Posix.IO
  ( OpenFileFlags (..)
  , OpenMode (WriteOnly)
  , closeFd
  , defaultFileFlags
  , openFd
  )

-- | コマンドラインから受け取る設定。
data Options = Options
  { sourceDir :: FilePath
  -- ^ himariの設定ファイルを集めたディレクトリ。
  -- ディレクトリの中のファイルの名前が、更新できる設定ファイルの名前になります。
  , names :: [FilePath]
  -- ^ 更新する設定ファイルの名前。
  -- 空の場合は全ての設定ファイルを更新します。
  }
  deriving stock (Eq, Generic, Show)

-- | このコマンドが原因を説明できる失敗。
data UpdateConfigException
  = -- | 知らない設定ファイルの名前が指定された。
    -- 知らない名前と、指定できる名前を持ちます。
    UnknownConfigFiles (NonEmpty FilePath) [FilePath]
  | -- | gitを起動できなかった。
    GitNotStarted Text
  | -- | Gitのリポジトリの中で実行されていなかった。
    -- 実行したディレクトリとgitの標準エラー出力を持ちます。
    NotInGitRepository FilePath Text
  deriving stock (Eq, Generic, Show)

instance Exception UpdateConfigException where
  displayException = \case
    UnknownConfigFiles unknown known ->
      "Unknown config file: "
        <> L.unwords (toList unknown)
        <> "\nAvailable config files: "
        <> L.unwords known
    GitNotStarted reason ->
      "Failed to start git. Make sure git is in PATH.\n" <> T.unpack reason
    NotInGitRepository dir reason ->
      "Not in a Git repository: " <> dir <> "\n" <> T.unpack reason

-- | カレントディレクトリを含むGitのリポジトリのルートに、設定ファイルを書き出します。
-- 書き出したファイルのパスを標準出力に1行ずつ書きます。
run :: (MonadThrow m, MonadUnliftIO m) => Options -> m ()
run options = do
  root <- findRepositoryRoot =<< getCurrentDirectory
  updated <- updateConfigFiles options.sourceDir root options.names
  for_ updated \path -> liftIO . TO.putStrLn $ "Updated: " <> T.pack path

-- | 更新できる設定ファイルの名前を、名前の順に返します。
configNames :: (MonadIO m) => FilePath -> m [FilePath]
configNames sourceDir = L.sort <$> listDirectory sourceDir

-- | 指定したディレクトリを含むGitのリポジトリのルートを返します。
findRepositoryRoot :: (MonadThrow m, MonadUnliftIO m) => FilePath -> m FilePath
findRepositoryRoot dir = do
  let config = setWorkingDir dir $ proc "git" ["rev-parse", "--show-toplevel"]
  (exitCode, out, err) <-
    readProcess config `catchIO` (throwM . GitNotStarted . T.pack . displayException)
  case exitCode of
    ExitSuccess -> pure . T.unpack . T.strip . TE.decodeUtf8Lenient $ BL.toStrict out
    ExitFailure _ -> throwM . NotInGitRepository dir . TE.decodeUtf8Lenient $ BL.toStrict err

-- | 設定ファイルを`sourceDir`から`root`へ書き出して、書き出したパスを返します。
-- 名前の一覧が空の場合は全ての設定ファイルを書き出します。
--
-- 1つでも知らない名前があれば、どのファイルも書き換えずに`UnknownConfigFiles`を送出します。
-- 一部だけが更新された状態で止まると、どこまで更新したかを人が確かめる必要が出るためです。
updateConfigFiles
  :: (MonadThrow m, MonadUnliftIO m) => FilePath -> FilePath -> [FilePath] -> m [FilePath]
updateConfigFiles sourceDir root names = do
  known <- configNames sourceDir
  for_ (NE.nonEmpty $ filter (`notElem` known) names) \unknown ->
    throwM $ UnknownConfigFiles unknown known
  -- 同じ名前が重ねて指定されても1回だけ書き出すように、`known`から選びます。
  let targets = if null names then known else filter (`elem` names) known
  for targets \name -> do
    let path = root </> name
    content <- liftIO $ TO.readFile (sourceDir </> name)
    created <- createEmptyFile path
    -- 書き出しが途中で失敗しても壊れたファイルが残らないように、アトミックに置き換えます。
    -- 失敗した時は、自分で作った空のファイルも残さないように消します。
    writeBinaryFileDurableAtomic path (TE.encodeUtf8 content)
      `onException` when created (removeFile path)
    -- ストアのファイルは読み取り専用なので、利用側で編集できる権限にします。
    -- 既存のコピーの権限や、umaskで狭まった権限に関わらず`0644`にします。
    liftIO $ setFileMode path 0o644
    pure path

-- | 書き出す先に何も無い時だけ、`0644`の空のファイルを作ります。
-- 作った場合は`True`を返します。
--
-- unliftioのアトミックな書き出しは、書き出す先が無いと、
-- 一時ファイルに`0666`を付けてから置き換えるので、
-- `setFileMode`までの間だけ誰でも書き込めるファイルが見えてしまいます。
-- 既存のファイルがあればその権限を一時ファイルに引き継ぐので、
-- 先に空のファイルを作っておきます。
-- umaskが効くので`0644`より緩くはなりません。
--
-- `O_EXCL`と`O_NOFOLLOW`で開くので、
-- シンボリックリンクを辿らず、既存のファイルの中身も消しません。
-- 何かが既にある場合は、作らずに`False`を返します。
createEmptyFile :: (MonadThrow m, MonadUnliftIO m) => FilePath -> m Bool
createEmptyFile path =
  liftIO (True <$ bracket (openFd path WriteOnly flags) closeFd (const $ pure ()))
    `catchIO` \exception ->
      if isAlreadyExistsError exception then pure False else throwM exception
 where
  flags = defaultFileFlags{creat = Just 0o644, exclusive = True, nofollow = True}
