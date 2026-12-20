module Main (main) where

import CheckConfig
import Data.ByteString qualified as B
import Data.List.NonEmpty (NonEmpty ((:|)))
import Data.Text qualified as T
import Himari
import Test.Sandwich hiding (Options)

-- | テストで使うhimariの設定ファイルの名前と内容。
sourceFiles :: [(FilePath, ByteString)]
sourceFiles =
  [ (".hlint.yaml", "- arguments: []\n")
  , ("fourmolu.yaml", "indentation: 2\n")
  ]

-- | 設定ファイルを集めたディレクトリと、手元のコピーを置くディレクトリを作ってテストを実行します。
withDirectories :: (MonadUnliftIO m) => (FilePath -> FilePath -> m a) -> m a
withDirectories action =
  withSystemTempDirectory "check-config-test" \dir -> do
    let sourceDir = dir </> "source"
        copyDir = dir </> "copy"
    createDirectoryIfMissing True sourceDir
    createDirectoryIfMissing True copyDir
    for_ sourceFiles \(name, content) -> liftIO $ B.writeFile (sourceDir </> name) content
    action sourceDir copyDir

-- | 手元のコピーを書き出して、設定ファイルの名前との組を返します。
writeCopy :: (MonadIO m) => FilePath -> FilePath -> ByteString -> m (FilePath, FilePath)
writeCopy copyDir name content = do
  let path = copyDir </> name
  liftIO $ B.writeFile path content
  pure (name, path)

tests :: TopSpec
tests = describe "checkConfigFiles" $ do
  it "accepts equal copies" $ withDirectories \sourceDir copyDir -> do
    copies <- for sourceFiles . uncurry $ writeCopy copyDir
    checkConfigFiles sourceDir copies

  it "rejects a different copy with its difference" $ withDirectories \sourceDir copyDir -> do
    copy <- writeCopy copyDir "fourmolu.yaml" "indentation: 4\n"
    result <- try $ checkConfigFiles sourceDir [copy]
    case result of
      Left (ConfigFilesDiffer ((name, difference) :| [])) -> do
        name `shouldBe` "fourmolu.yaml"
        T.isInfixOf "< indentation: 4" difference `shouldBe` True
        T.isInfixOf "> indentation: 2" difference `shouldBe` True
      other -> expectationFailure $ "Unexpected result: " <> show other

  it "explains a difference only in the trailing newline" $ withDirectories \sourceDir copyDir -> do
    copy <- writeCopy copyDir "fourmolu.yaml" "indentation: 2"
    result <- try $ checkConfigFiles sourceDir [copy]
    case result of
      Left (ConfigFilesDiffer ((_, difference) :| [])) ->
        T.null (T.strip difference) `shouldBe` False
      other -> expectationFailure $ "Unexpected result: " <> show other

  it "suggests the command to update the copies" $ withDirectories \sourceDir copyDir -> do
    copy <- writeCopy copyDir "fourmolu.yaml" "indentation: 4\n"
    result <- try $ checkConfigFiles sourceDir [copy]
    case result of
      Left exception@ConfigFilesDiffer{} ->
        T.isInfixOf
          "nix run .#update-himari-config -- fourmolu.yaml"
          (T.pack $ displayException exception)
          `shouldBe` True
      other -> expectationFailure $ "Unexpected result: " <> show other

  it "rejects an unknown name" $ withDirectories \sourceDir copyDir -> do
    copy <- writeCopy copyDir "unknown.yaml" ""
    checkConfigFiles sourceDir [copy]
      `shouldThrow` (== UnknownConfigFiles ("unknown.yaml" :| []) [".hlint.yaml", "fourmolu.yaml"])

  it "rejects no copies" $ withDirectories \sourceDir _ ->
    checkConfigFiles sourceDir [] `shouldThrow` (== NoConfigFilesGiven)

main :: IO ()
main = runSandwichWithCommandLineArgs defaultOptions tests
