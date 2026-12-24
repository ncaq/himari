-- | Tests for the Text IO functions that "Himari" exports
-- in place of the String IO functions of "Prelude".
module Spec.Himari.Prelude.TextIOSpec (tests) where

import Data.ByteString qualified as B
import Data.Text.Encoding qualified as TE
import GHC.IO.Encoding (getLocaleEncoding, setLocaleEncoding)
import Himari
import Himari.StdioChild (StdioAction (..), runStdioChild)
import System.IO (hSetEncoding, latin1)
import Test.Sandwich

tests :: TopSpec
tests = describe "Text IO" $ do
  describe "file functions read and write UTF-8 regardless of the locale" $ do
    it "readFile decodes UTF-8" . withTempFilePath $ \path -> do
      writeBinaryFile path $ TE.encodeUtf8 nonLatin1Text
      content <- liftIO . withLatin1Locale $ readFile path
      content `shouldBe` nonLatin1Text

    it "writeFile encodes UTF-8" . withTempFilePath $ \path -> do
      liftIO . withLatin1Locale $ writeFile path nonLatin1Text
      written <- liftIO $ B.readFile path
      written `shouldBe` TE.encodeUtf8 nonLatin1Text

    it "appendFile encodes UTF-8" . withTempFilePath $ \path -> do
      writeBinaryFile path "a"
      liftIO . withLatin1Locale $ appendFile path nonLatin1Text
      written <- liftIO $ B.readFile path
      written `shouldBe` ("a" <> TE.encodeUtf8 nonLatin1Text)

  describe "handle functions follow the encoding of the handle" $ do
    it "hGetContents decodes with the encoding of the handle" . withTempFilePath $ \path -> do
      writeBinaryFile path "\xe9"
      content <- withFile path ReadMode $ \h -> liftIO do
        hSetEncoding h latin1
        hGetContents h
      content `shouldBe` "\xe9"

    it "hPutStr encodes with the encoding of the handle" . withTempFilePath $ \path -> do
      withFile path WriteMode $ \h -> liftIO do
        hSetEncoding h latin1
        hPutStr h "\xe9"
      written <- liftIO $ B.readFile path
      written `shouldBe` "\xe9"

  describe "standard IO functions follow the encoding of the standard handles" $ do
    it "putStr encodes with the encoding of stdout" $ do
      output <- runStdioChild PutStr ""
      output `shouldBe` "\xe9"

    it "putStrLn encodes with the encoding of stdout" $ do
      output <- runStdioChild PutStrLn ""
      output `shouldBe` "\xe9\n"

    it "interact decodes and encodes with the encoding of stdin and stdout" $ do
      output <- runStdioChild Interact "\xe9\n"
      output `shouldBe` "\xe9\n"

    it "getLine decodes with the encoding of stdin" $ do
      output <- runStdioChild GetLine "\xe9\n"
      output `shouldBe` "\xe9"

    it "getContents decodes with the encoding of stdin" $ do
      output <- runStdioChild GetContents "\xe9\n"
      output `shouldBe` "\xe9\n"

-- | Text that Latin-1 cannot encode.
nonLatin1Text :: Text
nonLatin1Text = "ひまり"

-- | Run the action with the path of a file in a temporary directory.
-- The file does not exist until the action creates it.
withTempFilePath :: (MonadUnliftIO m) => (FilePath -> m a) -> m a
withTempFilePath action =
  withSystemTempDirectory "himari-text-io" $ \dir -> action (dir </> "file.txt")

-- | Run the action with Latin-1 as the encoding of the locale.
-- Handles opened by the action use Latin-1 unless their encoding is changed,
-- so a function that follows the locale cannot read or write 'nonLatin1Text' correctly.
-- The encoding of the locale is shared by the whole process, so it is restored after the action.
withLatin1Locale :: (MonadUnliftIO m) => m a -> m a
withLatin1Locale action =
  bracket
    (liftIO $ getLocaleEncoding <* setLocaleEncoding latin1)
    (liftIO . setLocaleEncoding)
    (const action)
