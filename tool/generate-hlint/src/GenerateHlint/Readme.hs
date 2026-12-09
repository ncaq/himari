-- | READMEの中で、himari.cabalやDhallソースから書き写す部分の書き換え。
--
-- READMEは手書きのファイルなので、全体は生成せずに以下の部分だけを書き換えます。
--
-- * リリースのタグを指すURLなどの参照のタグ
-- * 推奨する言語拡張の一覧
module GenerateHlint.Readme
  ( extensionsBeginMarker
  , extensionsEndMarker
  , languageExtensions
  , renderExtensions
  , stampReleaseRefs
  , stampReadme
  ) where

import Data.Char qualified as C
import Data.List qualified as L
import Data.Text qualified as T
import GenerateHlint.Exception
import Himari

-- | READMEの中で言語拡張の一覧を書き込む場所の始まりを示す目印。
extensionsBeginMarker :: Text
extensionsBeginMarker = "<!-- generate-hlint: language-extensions begin -->"

-- | READMEの中で言語拡張の一覧を書き込む場所の終わりを示す目印。
extensionsEndMarker :: Text
extensionsEndMarker = "<!-- generate-hlint: language-extensions end -->"

-- | hlintの設定のうち、hlintのコマンドライン引数を指定するルール。
newtype ArgumentsRule = ArgumentsRule
  { arguments :: [Text]
  }
  deriving stock (Eq, Generic, Show)

instance FromJSON ArgumentsRule

-- | 言語拡張ではなく言語の版として扱う名前。
languageEditions :: [Text]
languageEditions = ["Haskell98", "Haskell2010", "GHC2021", "GHC2024"]

-- | Dhallの評価結果から、`arguments`のルールで`-X`を付けて指定した言語の版と言語拡張を取り出します。
--
-- hlintがコードを解析する時に有効にする言語拡張は、
-- himariが利用側に推奨する言語拡張と同じものにしています。
-- 推奨する一覧を別に持つとずれるので、ここから取り出してREADMEに書き写します。
languageExtensions :: (MonadThrow m) => Value -> m (Maybe Text, [Text])
languageExtensions rules = do
  let names =
        [ name
        | Array items <- [rules]
        , item <- toList items
        , Success (rule :: ArgumentsRule) <- [fromJSON item]
        , flag <- rule.arguments
        , Just name <- [T.stripPrefix "-X" flag]
        ]
      (editions, extensions) = L.partition (`elem` languageEditions) names
  when (null extensions) $ throwM LanguageExtensionsNotFound
  pure (listToMaybe editions, extensions)

-- | 言語の版と言語拡張を、cabalファイルに書くフィールドの形にします。
-- 目印の間に書き込む内容なので、前後に空行を入れたMarkdownのコードブロックにします。
renderExtensions :: Maybe Text -> [Text] -> Text
renderExtensions edition extensions =
  "\n\n" <> T.unlines block <> "\n"
 where
  block =
    ["```cabal"]
      <> foldMap (\name -> ["default-language: " <> name]) edition
      <> ["default-extensions:"]
      <> fmap ("  " <>) extensions
      <> ["```"]

-- | READMEの中でリリースのタグを指す参照の前置き。
-- この直後にタグが続く参照を書き換えます。
releaseRefPrefixes :: [Text]
releaseRefPrefixes =
  [ "https://raw.githubusercontent.com/ncaq/himari/"
  , "github:ncaq/himari/"
  ]

-- | READMEの中で、リリースのタグを指す参照を全て指定したバージョンのタグにします。
-- 最初の引数はhimariのバージョンです。
--
-- `v`に数字が続くものをリリースのタグとして扱います。
-- `master`のようなタグではない参照は書き換えません。
stampReleaseRefs :: Text -> Text -> Text
stampReleaseRefs version readme = foldl' (flip replaceAfter) readme releaseRefPrefixes
 where
  tag = "v" <> version
  replaceAfter prefix text = case T.splitOn prefix text of
    [] -> text
    first : rest -> T.intercalate prefix (first : fmap replaceTag rest)
  replaceTag chunk = fromMaybe chunk do
    afterV <- T.stripPrefix "v" chunk
    let (number, remaining) = T.span (\c -> C.isDigit c || c == '.') afterV
        -- 文の終わりのピリオドをタグに含めないように、末尾のドットは外します。
        trimmed = T.dropWhileEnd (== '.') number
    (firstChar, _) <- T.uncons trimmed
    guard $ C.isDigit firstChar
    pure $ tag <> T.drop (T.length trimmed) number <> remaining

-- | READMEの内容を書き換えます。
-- 引数はREADMEのパス、himariのバージョン、Dhallの評価結果、READMEの内容です。
-- パスは目印が見つからなかった時の説明に使います。
stampReadme :: (MonadThrow m) => FilePath -> Text -> Value -> Text -> m Text
stampReadme path version rules content = do
  (edition, extensions) <- languageExtensions rules
  let (before, fromBegin) = T.breakOn extensionsBeginMarker content
  when (T.null fromBegin) . throwM $ ReadmeMarkerNotFound path extensionsBeginMarker
  let afterBegin = T.drop (T.length extensionsBeginMarker) fromBegin
      (_, fromEnd) = T.breakOn extensionsEndMarker afterBegin
  when (T.null fromEnd) . throwM $ ReadmeMarkerNotFound path extensionsEndMarker
  pure . stampReleaseRefs version $
    before <> extensionsBeginMarker <> renderExtensions edition extensions <> fromEnd
