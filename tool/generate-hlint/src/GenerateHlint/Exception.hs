-- | `.hlint.yaml`の生成・検査で起きる失敗の定義。
module GenerateHlint.Exception
  ( GenerateHlintException (..)
  ) where

import Data.Text qualified as T
import Himari

-- | このツールが原因を説明できる失敗。
data GenerateHlintException
  = -- | プロジェクトルートが見つからなかった。探索を始めたディレクトリを持ちます。
    ProjectRootNotFound FilePath
  | -- | Dhallソースが見つからなかった。
    DhallSourceNotFound FilePath
  | -- | Dhallソースの文字コードがUTF-8ではなかった。
    DhallSourceNotUtf8 FilePath Text
  | -- | 指定されたDhallのキャッシュのディレクトリが存在しないか、ディレクトリではなかった。
    DhallCacheNotFound FilePath
  | -- | キャッシュに無いリモートのimportを解決しようとした。URLを持ちます。
    RemoteImportNotCached Text
  | -- | Dhallの評価結果がhlintの設定として期待するリストではなかった。
    RulesNotList
  | -- | Dhallの評価結果に言語拡張を指定する`arguments`のルールが無かった。
    LanguageExtensionsNotFound
  | -- | Dhallソース以外の、生成の元にするファイルが見つからなかった。
    SourceFileNotFound FilePath
  | -- | Dhallソース以外の、生成の元にするファイルの文字コードがUTF-8ではなかった。
    SourceFileNotUtf8 FilePath Text
  | -- | cabalファイルを解析できなかった。
    CabalFileUnreadable FilePath
  | -- | READMEに書き換える場所を示す目印が無かった。目印の文字列を持ちます。
    ReadmeMarkerNotFound FilePath Text
  | -- | 生成したYAMLを読み直せなかった。
    GeneratedYamlUnreadable Text
  | -- | 生成したYAMLを読み直した結果が元の値と一致しなかった。
    GeneratedYamlChanged
  | -- | フォーマッターを起動できなかった。
    FormatterNotStarted Text
  | -- | フォーマッターが失敗した。終了コードと標準エラー出力を持ちます。
    FormatterFailed Int Text
  | -- | 検査対象のファイルが存在しなかった。
    GeneratedFileNotFound FilePath
  | -- | 生成結果と一致しないファイルがあった。ファイルごとの差分を持ちます。
    GeneratedFilesOutOfDate (NonEmpty (FilePath, Text))
  deriving stock (Eq, Generic, Show)

instance Exception GenerateHlintException where
  displayException = T.unpack . message

-- | 失敗の原因と対処を人間に説明する文章。
message :: GenerateHlintException -> Text
message = \case
  ProjectRootNotFound start ->
    "hlint/hlint.dhallを持つプロジェクトルートが見つかりませんでした。探索開始地点: "
      <> T.pack start
      <> "\n--project-rootで明示的に指定することもできます。"
  DhallSourceNotFound path ->
    "Dhallソースが見つかりません: " <> T.pack path
  DhallSourceNotUtf8 path reason ->
    "DhallソースがUTF-8として読めません: " <> T.pack path <> "\n" <> reason
  DhallCacheNotFound path ->
    "Dhallのキャッシュとして指定されたディレクトリが存在しないか、ディレクトリではありません: "
      <> T.pack path
  RemoteImportNotCached url ->
    "リモートのimportがDhallのキャッシュにありません: "
      <> url
      <> "\nネットワークにはアクセスしない設定で実行されています。"
      <> "\nimportのバージョンとハッシュが、"
      <> "キャッシュとして渡しているパッケージ(nixpkgsのdhallPackages.Preludeなど)"
      <> "と一致しているか確認してください。"
  RulesNotList ->
    "Dhallの評価結果がリストではありません。hlintの設定はルールのリストである必要があります。"
  LanguageExtensionsNotFound ->
    "Dhallの評価結果に、-Xで言語拡張を指定するargumentsのルールがありません。"
      <> "READMEに書く言語拡張の一覧を作れません。"
  SourceFileNotFound path ->
    "生成の元にするファイルが見つかりません: " <> T.pack path
  SourceFileNotUtf8 path reason ->
    "生成の元にするファイルがUTF-8として読めません: " <> T.pack path <> "\n" <> reason
  CabalFileUnreadable path ->
    "cabalファイルを解析できません: " <> T.pack path
  ReadmeMarkerNotFound path marker ->
    T.pack path
      <> "に、言語拡張の一覧を書き込む場所を示す目印がありません: "
      <> marker
  GeneratedYamlUnreadable reason ->
    "生成したYAMLを読み直せませんでした。YAMLの出力か整形の処理に問題があります。\n" <> reason
  GeneratedYamlChanged ->
    "生成したYAMLを読み直した結果が元の値と一致しません。YAMLの出力か整形の処理に問題があります。"
  FormatterNotStarted reason ->
    "treefmtを起動できませんでした。PATHにtreefmtがあるか確認してください。\n" <> reason
  FormatterFailed code output ->
    "treefmtが終了コード" <> T.pack (show code) <> "で失敗しました。\n" <> output
  GeneratedFileNotFound path ->
    "検査対象のファイルが見つかりません: " <> T.pack path <> "\n" <> regenerateHint
  GeneratedFilesOutOfDate differences ->
    T.intercalate "\n" $
      toList (outOfDate <$> differences) <> [regenerateHint]
 where
  outOfDate (path, difference) =
    T.pack path
      <> "がDhallソースとhimari.cabalから生成したものと一致しません。"
      <> "\n差分(<が現在のファイル、>が生成結果):\n"
      <> difference

-- | 再生成の方法の案内。
regenerateHint :: Text
regenerateHint = "nix run '.#generate-hlint'を実行して再生成してください。"
