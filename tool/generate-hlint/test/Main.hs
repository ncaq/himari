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
import GenerateHlint.Generate
import GenerateHlint.Path
import GenerateHlint.Yaml
import Himari
import UnliftIO.Environment qualified

-- sandwichの`Formatter`と`Options`は、
-- `GenerateHlint`の同名の型と名前が衝突します。
import Test.Sandwich hiding (Formatter, Options)

-- | Dhallソースを1つだけ持つ一時的なプロジェクトルートを作ってテストを実行します。
withProject :: (MonadUnliftIO m) => Text -> (FilePath -> m a) -> m a
withProject source action =
  withSystemTempDirectory "generate-hlint-test" \root -> do
    createDirectoryIfMissing True (root </> takeDirectory dhallSourcePath)
    liftIO $ TO.writeFile (root </> dhallSourcePath) source
    action root

-- | リモートのimportを含まない小さなルール。
-- `None`のフィールドとYAMLでクォートが必要な文字列を含みます。
sampleSource :: Text
sampleSource =
  T.unlines
    [ "[ { hint = { lhs = \"foo x\", rhs = \"bar x\", note = None Text } }"
    , ", { hint = { lhs = \"a: b\", rhs = \"'quoted'\", note = Some \"- note\" } }"
    , "]"
    ]

sampleRules :: Value
sampleRules =
  [aesonQQ|
    [ { "hint": { "lhs": "foo x", "rhs": "bar x" } }
    , { "hint": { "lhs": "a: b", "rhs": "'quoted'", "note": "- note" } }
    ]
  |]

-- | キャッシュに存在しないリモートのimport。
remoteSource :: Text
remoteSource =
  "https://example.invalid/package.dhall\n  sha256:" <> T.replicate 64 "0" <> "\n"

-- | 何も整形しないフォーマッター。
-- テストの実行環境にはtreefmtが無いので、整形以外の流れをこれで検査します。
-- treefmtを使った生成は`nix flake check`の`hlint-yaml-up-to-date`が検査します。
unformatted :: (Applicative m) => Formatter m
unformatted _ = pure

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
  put = maybe (unsetEnv xdgCacheHome) (UnliftIO.Environment.setEnv xdgCacheHome)

-- | テストする`XDG_CACHE_HOME`の状態と、テスト名に使う説明。
cacheHomeCases :: [(String, Maybe String)]
cacheHomeCases = [("a set", Just "/generate-hlint-test-cache-home"), ("an unset", Nothing)]

isRemoteImportNotCached :: GenerateHlintException -> Bool
isRemoteImportNotCached = \case
  RemoteImportNotCached url -> "example.invalid" `T.isInfixOf` url
  _ -> False

isOutOfDate :: GenerateHlintException -> Bool
isOutOfDate = \case
  HlintYamlOutOfDate _ difference -> "stale" `T.isInfixOf` difference
  _ -> False

-- | オフラインのimportのテストがプロセスの環境変数を一時的に書き換えるので、
-- 全てのテストを直列に実行する必要があります。
-- sandwichは`parallel`で囲まない限りテストを直列に実行します。
main :: IO ()
main = runSandwichWithCommandLineArgs defaultOptions $ do
  describe "generate" $ do
    it "starts with the header comment" $ withProject sampleSource \root -> do
      let expected = TE.encodeUtf8 header
      generated <- generate unformatted Nothing root
      B.take (B.length expected) generated `shouldBe` expected

    it "writes YAML equivalent to the Dhall rules without None fields" $
      withProject sampleSource \root -> do
        generated <- generate unformatted Nothing root
        case Yaml.decodeEither' generated of
          Right (decoded :: Value) -> decoded `shouldBe` sampleRules
          Left err -> expectationFailure $ Yaml.prettyPrintParseException err

    it "rejects rules that are not a list" $ withProject "{ group = True }" \root ->
      generate unformatted Nothing root `shouldThrow` (== RulesNotList)

    it "reports a missing Dhall source" $
      withSystemTempDirectory "generate-hlint-test" \root ->
        generate unformatted Nothing root
          `shouldThrow` (== DhallSourceNotFound (root </> dhallSourcePath))

    it "passes the output path and the rendered YAML to the formatter" $
      withProject sampleSource \root -> do
        let expectedPath = root </> hlintYamlPath
            suffix = "# formatted\n"
            formatter path content = do
              path `shouldBe` expectedPath
              pure $ content <> suffix
        generated <- generate formatter Nothing root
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
            withReadOnly [cacheFile, cache] $ generate unformatted (Just cache) root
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
    it "accepts the generated file" $ withProject sampleSource \root -> do
      generate unformatted Nothing root >>= liftIO . B.writeFile (root </> hlintYamlPath)
      check unformatted Nothing root

    it "rejects a stale file with the difference" $ withProject sampleSource \root -> do
      liftIO $ B.writeFile (root </> hlintYamlPath) "- stale: true\n"
      check unformatted Nothing root `shouldThrow` isOutOfDate

    it "reports a missing file" $ withProject sampleSource \root ->
      check unformatted Nothing root `shouldThrow` (== HlintYamlNotFound (root </> hlintYamlPath))

  describe "runWith" $ do
    it "writes the generated file" $ withProject sampleSource \root -> do
      runWith unformatted Options{projectRoot = Just root, dhallCache = Nothing, checkOnly = False}
      generated <- generate unformatted Nothing root
      written <- liftIO $ B.readFile (root </> hlintYamlPath)
      written `shouldBe` generated

    it "does not write in check mode" $ withProject sampleSource \root -> do
      let stale = "- stale: true\n"
      liftIO $ B.writeFile (root </> hlintYamlPath) stale
      runWith unformatted Options{projectRoot = Just root, dhallCache = Nothing, checkOnly = True}
        `shouldThrow` isOutOfDate
      written <- liftIO $ B.readFile (root </> hlintYamlPath)
      written `shouldBe` stale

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
