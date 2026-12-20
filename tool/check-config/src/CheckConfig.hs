-- | 利用側の手元にある設定ファイルのコピーが、himariのものと一致することを検査します。
--
-- flakeの`mkConfigFilesCheck`がこのコマンドを利用側のnixpkgsでビルドして、
-- himariの設定ファイルを集めたディレクトリを`--source-dir`で渡します。
--
-- 内容をバイト単位で比べるので、
-- 独自の設定をマージしたファイルや、
-- 利用側のフォーマッターで整形したファイルは一致しません。
module CheckConfig
  ( Options (..)
  , CheckConfigException (..)
  , run
  , checkConfigFiles
  ) where

import Data.Algorithm.Diff (PolyDiff (Both), getGroupedDiff)
import Data.Algorithm.DiffOutput (ppDiff)
import Data.List qualified as L
import Data.List.NonEmpty qualified as NE
import Data.Text qualified as T
import Data.Text.IO.Utf8 qualified as TO
import Himari

-- | コマンドラインから受け取る設定。
data Options = Options
  { sourceDir :: FilePath
  -- ^ himariの設定ファイルを集めたディレクトリ。
  -- ディレクトリの中のファイルの名前が、検査できる設定ファイルの名前になります。
  , copies :: [(FilePath, FilePath)]
  -- ^ 設定ファイルの名前と、それに対応する手元のコピーのパスの組。
  }
  deriving stock (Eq, Generic, Show)

-- | このコマンドが原因を説明できる失敗。
data CheckConfigException
  = -- | 検査する設定ファイルが1つも指定されなかった。
    NoConfigFilesGiven
  | -- | 知らない設定ファイルの名前が指定された。
    -- 知らない名前と、指定できる名前を持ちます。
    UnknownConfigFiles (NonEmpty FilePath) [FilePath]
  | -- | himariのものと一致しないコピーがあった。
    -- 設定ファイルの名前と差分の組を持ちます。
    ConfigFilesDiffer (NonEmpty (FilePath, Text))
  deriving stock (Eq, Generic, Show)

instance Exception CheckConfigException where
  displayException = T.unpack . message

-- | 失敗の原因と対処を人間に説明する文章。
message :: CheckConfigException -> Text
message = \case
  NoConfigFilesGiven ->
    "検査する設定ファイルを1つ以上指定してください。"
  UnknownConfigFiles unknown known ->
    "未知の設定ファイルです: "
      <> T.pack (L.unwords $ toList unknown)
      <> "\n指定できるのは次のファイルです: "
      <> T.pack (L.unwords known)
  ConfigFilesDiffer differences ->
    let names = T.pack . L.unwords . toList $ fst <$> differences
     in T.intercalate "\n" $
          (differ <$> toList differences)
            <> [ "himariの設定ファイルと一致しません: " <> names
               , "mkConfigFilesUpdateで作ったコマンドで更新してください。"
               , "READMEの例の通りにappを追加している場合は、以下のコマンドで更新できます。"
               , "nix run .#update-himari-config -- " <> names
               ]
 where
  differ (name, difference) =
    T.pack name
      <> "がhimariのものと一致しません。"
      <> "\n差分(<が手元のコピー、>がhimariのもの):\n"
      <> difference

-- | 設定に従って検査します。
run :: (MonadThrow m, MonadUnliftIO m) => Options -> m ()
run options = checkConfigFiles options.sourceDir options.copies

-- | 手元のコピーが全て`sourceDir`の同じ名前のファイルと一致することを検査します。
-- 一致しないものがあれば、全ての差分を持った`ConfigFilesDiffer`を送出します。
checkConfigFiles :: (MonadThrow m, MonadUnliftIO m) => FilePath -> [(FilePath, FilePath)] -> m ()
checkConfigFiles sourceDir copies = do
  when (null copies) $ throwM NoConfigFilesGiven
  known <- L.sort <$> listDirectory sourceDir
  for_ (NE.nonEmpty . filter (`notElem` known) $ fst <$> copies) \unknown ->
    throwM $ UnknownConfigFiles unknown known
  differences <- for copies \(name, copy) -> do
    copied <- liftIO $ TO.readFile copy
    original <- liftIO $ TO.readFile (sourceDir </> name)
    pure $
      if copied == original
        then Nothing
        else Just (name, diffText copied original)
  for_ (NE.nonEmpty $ catMaybes differences) $ throwM . ConfigFilesDiffer

-- | 行単位の差分を人間が読める形にします。
--
-- `T.lines`は末尾の改行の有無を区別しないので、
-- 違いが末尾の改行だけの場合は行単位の差分が空になります。
-- その場合は、末尾の改行の有無が異なることを説明します。
diffText :: Text -> Text -> Text
diffText old new =
  case filter isChanged groupedDiff of
    [] -> "末尾の改行の有無が異なります。\n"
    _ -> T.pack $ ppDiff groupedDiff
 where
  groupedDiff = getGroupedDiff (toLines old) (toLines new)
  toLines = fmap T.unpack . T.lines
  isChanged = \case
    Both{} -> False
    _ -> True
