module Main (main) where

import Data.ByteString qualified as B
import Data.List qualified as L
import FormatCabal
import Himari
import Test.Sandwich

-- | Gitのリポジトリを一時ディレクトリに作ってテストを実行します。
withRepository :: (MonadUnliftIO m) => (FilePath -> m a) -> m a
withRepository action =
  withSystemTempDirectory "format-cabal-test" \tmp -> do
    root <- canonicalizePath tmp
    runProcess_ . setWorkingDir root $ proc "git" ["init", "--quiet"]
    action root

-- | 空のファイルを作ります。
touchFile :: (MonadIO m) => FilePath -> m ()
touchFile path = do
  createDirectoryIfMissing True (takeDirectory path)
  liftIO $ B.writeFile path ""

isNotStarted :: FormatCabalException -> Bool
isNotStarted = \case
  CommandNotStarted{} -> True
  _ -> False

tests :: TopSpec
tests = do
  describe "trackedCabalFiles" $ do
    it "lists only the cabal files tracked by Git" $ withRepository \root -> do
      for_ ["a.cabal", "sub/b.cabal", "c.hs", "untracked.cabal"] $ touchFile . (root </>)
      runProcess_ . setWorkingDir root $ proc "git" ["add", "a.cabal", "sub/b.cabal", "c.hs"]
      files <- trackedCabalFiles root
      L.sort files `shouldBe` [root </> "a.cabal", root </> "sub" </> "b.cabal"]

  describe "formatWith" $ do
    it "succeeds when the formatter succeeds" $ withRepository \root -> do
      let path = root </> "a.cabal"
      touchFile path
      formatWith "true" [path]

    it "reports every failed file" $ withRepository \root -> do
      let paths = [root </> "a.cabal", root </> "b.cabal"]
      for_ paths touchFile
      result <- try $ formatWith "false" paths
      case result of
        Left (FormatFailed failures) ->
          L.sort ((\(path, _, _) -> path) <$> toList failures) `shouldBe` paths
        other -> expectationFailure $ "Unexpected result: " <> show other

    it "fails when the formatter is missing" $ withRepository \root -> do
      let path = root </> "a.cabal"
      touchFile path
      formatWith "format-cabal-test-missing-command" [path] `shouldThrow` isNotStarted

main :: IO ()
main = runSandwichWithCommandLineArgs defaultOptions tests
