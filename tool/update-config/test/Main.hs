module Main (main) where

import Data.Bits ((.&.))
import Data.Text.IO.Utf8 qualified as TO
import Himari
import System.Posix.Files (accessModes, fileMode, getFileStatus)
import Test.Sandwich hiding (Options)
import UpdateConfig

-- | テストで使うhimariの設定ファイルの名前と内容。
sourceFiles :: [(FilePath, Text)]
sourceFiles =
  [ (".hlint.yaml", "- arguments: []\n")
  , ("fourmolu.yaml", "indentation: 2\n")
  ]

-- | 古くなった手元のコピーの内容。
stale :: Text
stale = "stale\n"

-- | 設定ファイルを集めたディレクトリと、サブディレクトリを持つGitのリポジトリを作ってテストを実行します。
-- 引数の関数には設定ファイルのディレクトリとリポジトリのルートを渡します。
--
-- 一時ディレクトリがシンボリックリンクを含む環境でも、
-- gitが返すルートと比べられるように実際のパスに直します。
withRepository :: (MonadUnliftIO m) => (FilePath -> FilePath -> m a) -> m a
withRepository action =
  withSystemTempDirectory "update-config-test" \tmp -> do
    dir <- canonicalizePath tmp
    let sourceDir = dir </> "source"
        root = dir </> "project"
    createDirectoryIfMissing True sourceDir
    createDirectoryIfMissing True (root </> "sub")
    for_ sourceFiles \(name, content) -> liftIO $ TO.writeFile (sourceDir </> name) content
    runProcess_ . setWorkingDir root $ proc "git" ["init", "--quiet"]
    action sourceDir root

-- | テストで使うhimariの設定ファイルの内容。
sourceContent :: FilePath -> Text
sourceContent name = fromMaybe "" $ lookup name sourceFiles

isUnknown :: UpdateConfigException -> Bool
isUnknown = \case
  UnknownConfigFiles{} -> True
  _ -> False

isNotInRepository :: UpdateConfigException -> Bool
isNotInRepository = \case
  NotInGitRepository{} -> True
  _ -> False

tests :: TopSpec
tests = do
  describe "configNames" $ do
    it "lists the config files in order of name" $ withRepository \sourceDir _ -> do
      names <- configNames sourceDir
      names `shouldBe` [".hlint.yaml", "fourmolu.yaml"]

  describe "findRepositoryRoot" $ do
    it "finds the root from a subdirectory" $ withRepository \_ root -> do
      found <- findRepositoryRoot (root </> "sub")
      found `shouldBe` root

    it "fails outside of a Git repository" $
      withSystemTempDirectory "update-config-test" \dir ->
        findRepositoryRoot dir `shouldThrow` isNotInRepository

  describe "updateConfigFiles" $ do
    it "updates only the given file" $ withRepository \sourceDir root -> do
      liftIO $ TO.writeFile (root </> ".hlint.yaml") stale
      updated <- updateConfigFiles sourceDir root ["fourmolu.yaml"]
      updated `shouldBe` [root </> "fourmolu.yaml"]
      fourmolu <- liftIO $ TO.readFile (root </> "fourmolu.yaml")
      fourmolu `shouldBe` sourceContent "fourmolu.yaml"
      hlint <- liftIO $ TO.readFile (root </> ".hlint.yaml")
      hlint `shouldBe` stale

    it "updates all of the files without names" $ withRepository \sourceDir root -> do
      updated <- updateConfigFiles sourceDir root []
      updated `shouldBe` [root </> ".hlint.yaml", root </> "fourmolu.yaml"]
      for_ sourceFiles \(name, content) -> do
        written <- liftIO $ TO.readFile (root </> name)
        written `shouldBe` content

    it "makes a read-only copy writable" $ withRepository \sourceDir root -> do
      let path = root </> ".hlint.yaml"
      liftIO $ TO.writeFile path stale
      permissions <- getPermissions path
      setPermissions path $ setOwnerWritable False permissions
      void $ updateConfigFiles sourceDir root [".hlint.yaml"]
      written <- liftIO $ TO.readFile path
      written `shouldBe` sourceContent ".hlint.yaml"
      updatedPermissions <- getPermissions path
      writable updatedPermissions `shouldBe` True

    it "creates a file with the mode 0644" $ withRepository \sourceDir root -> do
      let path = root </> "fourmolu.yaml"
      void $ updateConfigFiles sourceDir root ["fourmolu.yaml"]
      status <- liftIO $ getFileStatus path
      (fileMode status .&. accessModes) `shouldBe` 0o644

    it "replaces a dangling symbolic link without creating its target" $
      withRepository \sourceDir root -> do
        let path = root </> "fourmolu.yaml"
            target = takeDirectory root </> "outside.yaml"
        createFileLink target path
        void $ updateConfigFiles sourceDir root ["fourmolu.yaml"]
        targetExists <- doesFileExist target
        targetExists `shouldBe` False
        isLink <- pathIsSymbolicLink path
        isLink `shouldBe` False
        written <- liftIO $ TO.readFile path
        written `shouldBe` sourceContent "fourmolu.yaml"

    it "writes nothing when any name is unknown" $ withRepository \sourceDir root -> do
      let path = root </> ".hlint.yaml"
      liftIO $ TO.writeFile path stale
      updateConfigFiles sourceDir root [".hlint.yaml", "unknown.yaml"]
        `shouldThrow` isUnknown
      written <- liftIO $ TO.readFile path
      written `shouldBe` stale

main :: IO ()
main = runSandwichWithCommandLineArgs defaultOptions tests
