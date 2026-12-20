module Main (main) where

import CheckCabal
import Data.Text qualified as T
import Himari
import Test.Sandwich

isNotStarted :: CheckCabalException -> Bool
isNotStarted = \case
  CommandNotStarted{} -> True
  _ -> False

tests :: TopSpec
tests = do
  describe "packageDirectories" $ do
    it "returns the directories of the cabal files without duplicates" $
      packageDirectories ["himari.cabal", "tool/a/a.cabal", "tool/a/b.cabal"]
        `shouldBe` [".", "tool/a"]

    it "returns the current directory without files" $
      packageDirectories [] `shouldBe` ["."]

  describe "checkWith" $ do
    it "runs the command in each directory" $
      withSystemTempDirectory "check-cabal-test" \tmp -> do
        root <- canonicalizePath tmp
        let directories = [root </> "a", root </> "b"]
        for_ directories $ createDirectoryIfMissing True
        -- `realpath`は引数の`check`を作業ディレクトリからの相対パスとして解決して表示します。
        checks <- checkWith "realpath" directories
        (T.unpack . T.strip . (.output) <$> checks) `shouldBe` ((</> "check") <$> directories)
        ((.exitCode) <$> checks) `shouldBe` [ExitSuccess, ExitSuccess]

    it "keeps the exit code of a failure" $
      withSystemTempDirectory "check-cabal-test" \dir -> do
        checks <- checkWith "false" [dir]
        ((.exitCode) <$> checks) `shouldBe` [ExitFailure 1]

    it "fails when the command is missing" $
      withSystemTempDirectory "check-cabal-test" \dir ->
        checkWith "check-cabal-test-missing-command" [dir] `shouldThrow` isNotStarted

main :: IO ()
main = runSandwichWithCommandLineArgs defaultOptions tests
