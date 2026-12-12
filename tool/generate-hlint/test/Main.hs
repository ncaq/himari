module Main (main) where

import Data.ByteString qualified as B
import Data.ByteString.Lazy qualified as BL
import Data.Text qualified as T
import Data.Text.Encoding qualified as TE
import Data.Text.IO.Utf8 qualified as TO
import Data.Yaml qualified as Yaml
import Dhall.Binary qualified
import Dhall.Core qualified
import Dhall.Import qualified
import Dhall.Parser qualified
import GenerateHlint
import GenerateHlint.Check
import GenerateHlint.Exception
import GenerateHlint.Formatter
import GenerateHlint.Fourmolu
import GenerateHlint.Generate
import GenerateHlint.Path
import GenerateHlint.Readme
import GenerateHlint.Yaml
import Himari

-- sandwichの`Formatter`と`Options`は、
-- `GenerateHlint`の同名の型と名前が衝突します。
import Test.Sandwich hiding (Formatter, Options)

-- | 生成の元にするファイルを持つ一時的なプロジェクトルートを作ってテストを実行します。
-- 引数はDhallソースです。
-- 他のファイルは`sampleCabal`などの内容で作ります。
withProject :: (MonadUnliftIO m) => Text -> (FilePath -> m a) -> m a
withProject source action =
  withSystemTempDirectory "generate-hlint-test" \root -> do
    createDirectoryIfMissing True (root </> takeDirectory dhallSourcePath)
    liftIO do
      TO.writeFile (root </> dhallSourcePath) source
      TO.writeFile (root </> cabalFilePath) sampleCabal
      TO.writeFile (root </> fourmoluYamlPath) sampleFourmolu
      TO.writeFile (root </> readmePath) sampleReadme
    action root

-- | テストのcabalファイルに書くバージョン。
sampleVersion :: Text
sampleVersion = "1.2.3.4"

sampleCabal :: Text
sampleCabal =
  T.unlines
    [ "cabal-version: 3.12"
    , "name: himari"
    , "version: " <> sampleVersion
    ]

-- | 先頭にバージョンの行を持たない手書きの`fourmolu.yaml`。
sampleFourmolu :: Text
sampleFourmolu = "# 手書きのコメント\nindentation: 2\n"

-- | 古いタグを指す参照と、言語拡張の一覧を書き込む目印を持つREADME。
sampleReadme :: Text
sampleReadme =
  T.unlines
    [ "# sample"
    , ""
    , "curl -L 'https://raw.githubusercontent.com/ncaq/himari/v0.0.0.1/.hlint.yaml'"
    , ""
    , extensionsBeginMarker
    , "old"
    , extensionsEndMarker
    ]

-- | `sampleReadme`を生成した結果として期待する内容。
expectedReadme :: Text
expectedReadme =
  T.unlines
    [ "# sample"
    , ""
    , "curl -L 'https://raw.githubusercontent.com/ncaq/himari/v1.2.3.4/.hlint.yaml'"
    , ""
    , extensionsBeginMarker
    , ""
    , "```cabal"
    , "default-language: GHC2024"
    , "default-extensions:"
    , "  BlockArguments"
    , "  NoImplicitPrelude"
    , "```"
    , ""
    , extensionsEndMarker
    ]

-- | リモートのimportを含まない小さなルール。
-- 言語拡張を指定する`arguments`のルールと、
-- `None`のフィールドとYAMLでクォートが必要な文字列を含むルールを持ちます。
-- Dhallのリストは要素の型が揃っている必要があるので、実際のルールと同じく共用体にします。
sampleSource :: Text
sampleSource =
  T.unlines
    [ "let Rule ="
    , "      < Arguments : { arguments : List Text }"
    , "      | Hint : { hint : { lhs : Text, rhs : Text, note : Optional Text } }"
    , "      >"
    , "in  [ Rule.Arguments"
    , "        { arguments ="
    , "          [ \"-XGHC2024\", \"-XBlockArguments\", \"--cpp-simple\", \"-XNoImplicitPrelude\" ]"
    , "        }"
    , "    , Rule.Hint { hint = { lhs = \"foo x\", rhs = \"bar x\", note = None Text } }"
    , "    , Rule.Hint { hint = { lhs = \"a: b\", rhs = \"'quoted'\", note = Some \"- note\" } }"
    , "    ]"
    ]

sampleRules :: Value
sampleRules =
  [aesonQQ|
    [ { "arguments": ["-XGHC2024", "-XBlockArguments", "--cpp-simple", "-XNoImplicitPrelude"] }
    , { "hint": { "lhs": "foo x", "rhs": "bar x" } }
    , { "hint": { "lhs": "a: b", "rhs": "'quoted'", "note": "- note" } }
    ]
  |]

-- | キャッシュに存在しないリモートのimport。
remoteSource :: Text
remoteSource =
  "https://example.invalid/package.dhall\n  sha256:" <> T.replicate 64 "0" <> "\n"

-- | 何も整形しないフォーマッター。
-- テストの実行環境にはtreefmtが無いので、整形以外の流れをこれで検査します。
-- treefmtを使った生成は`nix flake check`の`generated-files-up-to-date`が検査します。
unformatted :: (Applicative m) => Formatter m
unformatted _ = pure

-- | 生成結果から指定したファイルの内容を取り出します。
contentOf :: (HasCallStack, MonadIO m) => FilePath -> [Generated] -> m ByteString
contentOf path generated = case find (\file -> file.path == path) generated of
  Just file -> pure file.content
  Nothing -> expectationFailure $ path <> " is not generated"

-- | 生成結果をプロジェクトルートに書き出します。
writeGenerated :: (MonadIO m) => FilePath -> [Generated] -> m ()
writeGenerated root generated =
  for_ generated \file -> liftIO $ B.writeFile (root </> file.path) file.content

-- | 指定したパスを読み取り専用にして処理を実行します。
-- 一時ディレクトリを削除できるように、処理が終わったら書き込めるように戻します。
withReadOnly :: (MonadUnliftIO m) => [FilePath] -> m a -> m a
withReadOnly paths = bracket_ (setWritable False) (setWritable True)
 where
  setWritable writable =
    for_ paths \path -> getPermissions path >>= setPermissions path . setOwnerWritable writable

xdgCacheHome :: String
xdgCacheHome = "XDG_CACHE_HOME"

-- | `XDG_CACHE_HOME`を指定した状態にして処理を実行します。
-- `Nothing`は未設定を表します。
-- テストの結果が実行環境の値に左右されないようにするためのもので、
-- 処理が終わったら実行環境の値に戻します。
withCacheHomeEnv :: (MonadUnliftIO m) => Maybe String -> m a -> m a
withCacheHomeEnv value = bracket (lookupEnv xdgCacheHome <* put value) put . const
 where
  put = maybe (unsetEnv xdgCacheHome) (setEnv xdgCacheHome)

-- | テストする`XDG_CACHE_HOME`の状態と、テスト名に使う説明。
cacheHomeCases :: [(String, Maybe String)]
cacheHomeCases = [("a set", Just "/generate-hlint-test-cache-home"), ("an unset", Nothing)]

isRemoteImportNotCached :: GenerateHlintException -> Bool
isRemoteImportNotCached = \case
  RemoteImportNotCached url -> "example.invalid" `T.isInfixOf` url
  _ -> False

-- | 生成結果と一致しないファイルのパスの一覧。
outOfDatePaths :: GenerateHlintException -> [FilePath]
outOfDatePaths = \case
  GeneratedFilesOutOfDate differences -> fst <$> toList differences
  _ -> []

isOutOfDate :: GenerateHlintException -> Bool
isOutOfDate = \case
  GeneratedFilesOutOfDate differences -> any (T.isInfixOf "stale" . snd) differences
  _ -> False

-- | オフラインのimportのテストがプロセスの環境変数を一時的に書き換えるので、
-- 全てのテストを直列に実行する必要があります。
-- sandwichは`parallel`で囲まない限りテストを直列に実行します。
main :: IO ()
main = runSandwichWithCommandLineArgs defaultOptions $ do
  describe "generate" $ do
    it "starts .hlint.yaml with the header comment" $ withProject sampleSource \root -> do
      let expected = TE.encodeUtf8 $ header sampleVersion
      generated <- contentOf hlintYamlPath =<< generate unformatted Nothing root
      B.take (B.length expected) generated `shouldBe` expected

    it "writes the version of himari.cabal to the first line of .hlint.yaml" $
      withProject sampleSource \root -> do
        generated <- contentOf hlintYamlPath =<< generate unformatted Nothing root
        take 1 (T.lines $ TE.decodeUtf8Lenient generated)
          `shouldBe` ["# himari 1.2.3.4 hlint configuration"]

    it "writes YAML equivalent to the Dhall rules without None fields" $
      withProject sampleSource \root -> do
        generated <- contentOf hlintYamlPath =<< generate unformatted Nothing root
        case Yaml.decodeEither' generated of
          Right (decoded :: Value) -> decoded `shouldBe` sampleRules
          Left err -> expectationFailure $ Yaml.prettyPrintParseException err

    it "generates .hlint.yaml, fourmolu.yaml, and README.md" $
      withProject sampleSource \root -> do
        generated <- generate unformatted Nothing root
        fmap (.path) generated `shouldBe` [hlintYamlPath, fourmoluYamlPath, readmePath]

    it "rejects rules that are not a list" $ withProject "{ group = True }" \root ->
      generate unformatted Nothing root `shouldThrow` (== RulesNotList)

    it "reports a missing Dhall source" $
      withSystemTempDirectory "generate-hlint-test" \root ->
        generate unformatted Nothing root
          `shouldThrow` (== DhallSourceNotFound (root </> dhallSourcePath))

    it "reports a missing cabal file" $ withProject sampleSource \root -> do
      removeFile (root </> cabalFilePath)
      generate unformatted Nothing root
        `shouldThrow` (== SourceFileNotFound (root </> cabalFilePath))

    it "reports a cabal file that cannot be parsed" $ withProject sampleSource \root -> do
      liftIO . TO.writeFile (root </> cabalFilePath) $
        T.unlines ["cabal-version: 3.12", "name: himari", "version: not-a-version"]
      generate unformatted Nothing root
        `shouldThrow` (== CabalFileUnreadable (root </> cabalFilePath))

    it "passes the output path and the rendered YAML to the formatter" $
      withProject sampleSource \root -> do
        let expectedPath = root </> hlintYamlPath
            suffix = "# formatted\n"
            formatter path content = do
              path `shouldBe` expectedPath
              pure $ content <> suffix
        generated <- contentOf hlintYamlPath =<< generate formatter Nothing root
        B.takeEnd (B.length suffix) generated `shouldBe` suffix

    it "rejects a formatter that changes the meaning of the YAML" $
      withProject sampleSource \root ->
        generate (\_ _ -> pure "[]\n") Nothing root `shouldThrow` (== GeneratedYamlChanged)

    it "rejects a formatter that breaks the YAML" $
      withProject sampleSource \root ->
        generate (\_ _ -> pure "[") Nothing root `shouldThrow` \case
          GeneratedYamlUnreadable _ -> True
          _ -> False

    it "reports a Dhall source that is not UTF-8" $
      withProject sampleSource \root -> do
        liftIO $ B.writeFile (root </> dhallSourcePath) "\xff\xfe"
        generate unformatted Nothing root `shouldThrow` \case
          DhallSourceNotUtf8 path _ -> path == root </> dhallSourcePath
          _ -> False

  describe "fourmolu.yaml" $ do
    it "adds the version line when the first line is not a version line" $
      stampVersion "1.2.3.4" "indentation: 2\n"
        `shouldBe` "# himari 1.2.3.4 fourmolu configuration\nindentation: 2\n"

    it "replaces the version line and keeps the rest" $
      stampVersion "1.2.3.4" "# himari 0.0.0.1 fourmolu configuration\n#\nindentation: 2\n"
        `shouldBe` "# himari 1.2.3.4 fourmolu configuration\n#\nindentation: 2\n"

    it "does not replace a version line of another tool" $
      stampVersion "1.2.3.4" "# himari 0.0.0.1 hlint configuration\n"
        `shouldBe` "# himari 1.2.3.4 fourmolu configuration\n# himari 0.0.0.1 hlint configuration\n"

    it "is idempotent" $ do
      let once = stampVersion "1.2.3.4" "indentation: 2\n"
      stampVersion "1.2.3.4" once `shouldBe` once

    it "is generated from the hand-written file" $ withProject sampleSource \root -> do
      generated <- contentOf fourmoluYamlPath =<< generate unformatted Nothing root
      generated
        `shouldBe` TE.encodeUtf8 ("# himari 1.2.3.4 fourmolu configuration\n" <> sampleFourmolu)

    it "reports a missing file" $ withProject sampleSource \root -> do
      removeFile (root </> fourmoluYamlPath)
      generate unformatted Nothing root
        `shouldThrow` (== SourceFileNotFound (root </> fourmoluYamlPath))

    it "reports a file that is not UTF-8" $ withProject sampleSource \root -> do
      liftIO $ B.writeFile (root </> fourmoluYamlPath) "\xff\xfe"
      generate unformatted Nothing root `shouldThrow` \case
        SourceFileNotUtf8 path _ -> path == root </> fourmoluYamlPath
        _ -> False

  describe "README.md" $ do
    it "replaces the tags of the raw file URLs and the flake references" $
      stampReleaseRefs
        "1.2.3.4"
        ( T.unlines
            [ "https://raw.githubusercontent.com/ncaq/himari/v0.0.0.1/.hlint.yaml"
            , "github:ncaq/himari/v0.0.0.1#update-config"
            ]
        )
        `shouldBe` T.unlines
          [ "https://raw.githubusercontent.com/ncaq/himari/v1.2.3.4/.hlint.yaml"
          , "github:ncaq/himari/v1.2.3.4#update-config"
          ]

    it "keeps references that are not release tags" $ do
      let readme =
            T.unlines
              [ "https://raw.githubusercontent.com/ncaq/himari/master/.hlint.yaml"
              , "github:ncaq/himari/vendor"
              , "github:ncaq/himari/v.1"
              , "https://github.com/ncaq/himari/v0.0.0.1"
              ]
      stampReleaseRefs "1.2.3.4" readme `shouldBe` readme

    it "keeps the period at the end of a sentence" $
      stampReleaseRefs "1.2.3.4" "github:ncaq/himari/v0.0.0.1."
        `shouldBe` "github:ncaq/himari/v1.2.3.4."

    it "extracts the language edition and the extensions from the arguments" $ do
      extensions <- languageExtensions sampleRules
      extensions `shouldBe` (Just "GHC2024", ["BlockArguments", "NoImplicitPrelude"])

    it "rejects rules without language extensions" $
      languageExtensions [aesonQQ|[{ "arguments": ["-XGHC2024", "--cpp-simple"] }]|]
        `shouldThrow` (== LanguageExtensionsNotFound)

    it "writes the language extensions between the markers and the release tags" $
      withProject sampleSource \root -> do
        generated <- contentOf readmePath =<< generate unformatted Nothing root
        generated `shouldBe` TE.encodeUtf8 expectedReadme

    it "is idempotent" $ do
      stamped <- stampReadme readmePath sampleVersion sampleRules expectedReadme
      stamped `shouldBe` expectedReadme

    for_ [("begin", extensionsBeginMarker), ("end", extensionsEndMarker)] \(position, marker) ->
      it ("reports a missing " <> position <> " marker") $ withProject sampleSource \root -> do
        liftIO . TO.writeFile (root </> readmePath) $ T.replace marker "" sampleReadme
        generate unformatted Nothing root
          `shouldThrow` (== ReadmeMarkerNotFound (root </> readmePath) marker)

  describe "treefmtWith" $ do
    it "reports a command that cannot be started" $
      withSystemTempDirectory "generate-hlint-test" \root ->
        treefmtWith "generate-hlint-test-missing-command" (root </> hlintYamlPath) "[]\n"
          `shouldThrow` \case
            FormatterNotStarted _ -> True
            _ -> False

    it "reports the exit code of a failed command" $
      withSystemTempDirectory "generate-hlint-test" \root ->
        treefmtWith "false" (root </> hlintYamlPath) "[]\n"
          `shouldThrow` \case
            FormatterFailed code _ -> code == 1
            _ -> False

  describe "offline import" $ do
    it "resolves a cached remote import from a read-only cache without the network" $ do
      parsed <- either throwM pure $ Dhall.Parser.exprFromText "(sample)" sampleSource
      resolved <- Dhall.Import.assertNoImports parsed
      let expression :: Dhall.Core.Expr Void Void
          expression = Dhall.Core.alphaNormalize $ Dhall.Core.normalize resolved
          digest = show $ Dhall.Import.hashExpression expression
          source = "https://example.invalid/package.dhall\n  sha256:" <> T.pack digest <> "\n"
      withProject source \root ->
        withSystemTempDirectory "generate-hlint-test-cache" \cache -> do
          -- Dhallのキャッシュのファイル名は`1220`にsha256のハッシュを続けたものです。
          let cacheFile = cache </> ("1220" <> digest)
          liftIO . B.writeFile cacheFile . BL.toStrict $ Dhall.Binary.encodeExpression expression
          -- ファイルではないものは読み飛ばされることも確かめます。
          createDirectory (cache </> "subdirectory")
          generated <-
            withReadOnly [cacheFile, cache] $
              contentOf hlintYamlPath =<< generate unformatted (Just cache) root
          case Yaml.decodeEither' generated of
            Right (decoded :: Value) -> decoded `shouldBe` sampleRules
            Left err -> expectationFailure $ Yaml.prettyPrintParseException err

    it "fails with the URL instead of accessing the network on a cache miss" $
      withProject remoteSource \root ->
        withSystemTempDirectory "generate-hlint-test-cache" \cache ->
          generate unformatted (Just cache) root `shouldThrow` isRemoteImportNotCached

    -- 元の値が設定されている場合と未設定の場合では元に戻す処理が違うので、両方を確かめます。
    for_ cacheHomeCases \(label, original) -> do
      it ("restores " <> label <> " XDG_CACHE_HOME after a successful generation") $
        withProject sampleSource \root ->
          withSystemTempDirectory "generate-hlint-test-cache" \cache ->
            withCacheHomeEnv original do
              _ <- generate unformatted (Just cache) root
              restored <- lookupEnv xdgCacheHome
              restored `shouldBe` original

      it ("restores " <> label <> " XDG_CACHE_HOME after a failed generation") $
        withProject remoteSource \root ->
          withSystemTempDirectory "generate-hlint-test-cache" \cache ->
            withCacheHomeEnv original do
              generate unformatted (Just cache) root `shouldThrow` isRemoteImportNotCached
              restored <- lookupEnv xdgCacheHome
              restored `shouldBe` original

    it "reports a missing cache directory" $ withProject sampleSource \root ->
      generate unformatted (Just (root </> "missing")) root
        `shouldThrow` (== DhallCacheNotFound (root </> "missing"))

  describe "check" $ do
    it "accepts the generated files" $ withProject sampleSource \root -> do
      writeGenerated root =<< generate unformatted Nothing root
      check unformatted Nothing root

    it "rejects a stale .hlint.yaml with the difference" $ withProject sampleSource \root -> do
      writeGenerated root =<< generate unformatted Nothing root
      liftIO $ B.writeFile (root </> hlintYamlPath) "- stale: true\n"
      check unformatted Nothing root `shouldThrow` isOutOfDate

    it "rejects a fourmolu.yaml with an old version line" $ withProject sampleSource \root -> do
      writeGenerated root =<< generate unformatted Nothing root
      liftIO . TO.writeFile (root </> fourmoluYamlPath) $
        "# himari 0.0.0.1 fourmolu configuration\n" <> sampleFourmolu
      check unformatted Nothing root
        `shouldThrow` (\e -> outOfDatePaths e == [root </> fourmoluYamlPath])

    it "reports all the files that differ at once" $ withProject sampleSource \root -> do
      liftIO $ B.writeFile (root </> hlintYamlPath) "- stale: true\n"
      let expected = (root </>) <$> [hlintYamlPath, fourmoluYamlPath, readmePath]
      check unformatted Nothing root `shouldThrow` ((== expected) . outOfDatePaths)

    it "reports a missing .hlint.yaml" $ withProject sampleSource \root ->
      check unformatted Nothing root
        `shouldThrow` (== GeneratedFileNotFound (root </> hlintYamlPath))

  describe "runWith" $ do
    it "writes the generated files" $ withProject sampleSource \root -> do
      runWith unformatted Options{projectRoot = Just root, dhallCache = Nothing, checkOnly = False}
      generated <- generate unformatted Nothing root
      for_ generated \file -> do
        written <- liftIO $ B.readFile (root </> file.path)
        written `shouldBe` file.content

    it "does not write in check mode" $ withProject sampleSource \root -> do
      let stale = "- stale: true\n"
      liftIO $ B.writeFile (root </> hlintYamlPath) stale
      runWith unformatted Options{projectRoot = Just root, dhallCache = Nothing, checkOnly = True}
        `shouldThrow` isOutOfDate
      written <- liftIO $ B.readFile (root </> hlintYamlPath)
      written `shouldBe` stale
      fourmolu <- liftIO $ TO.readFile (root </> fourmoluYamlPath)
      fourmolu `shouldBe` sampleFourmolu

    it "passes an absolute path to the formatter for a relative project root" $
      withProject sampleSource \root -> do
        formattedPath <- newIORef Nothing
        let formatter path content = do
              writeIORef formattedPath (Just path)
              pure content
        withCurrentDirectory (takeDirectory root) $
          runWith
            formatter
            Options{projectRoot = Just (takeFileName root), dhallCache = Nothing, checkOnly = False}
        formatted <- readIORef formattedPath
        formatted `shouldBe` Just (root </> hlintYamlPath)

  describe "findProjectRoot" $ do
    it "finds the root from a nested directory" $ withProject sampleSource \root -> do
      let nested = root </> "a" </> "b"
      createDirectoryIfMissing True nested
      found <- findProjectRoot nested
      found `shouldBe` root

    it "fails when no ancestor has the Dhall source" $
      withSystemTempDirectory "generate-hlint-test" \dir ->
        findProjectRoot dir `shouldThrow` (== ProjectRootNotFound dir)
