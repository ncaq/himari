module Spec.HlintTextIOSpec (tests) where

import Himari
import HlintRunner
import Test.Sandwich

tests :: TopSpec
tests = do
  describe "hlint rules for text IO depending on the locale" . withSample "TextIOEncoding.hs" $ do
    describe "Data.Text.IO functions should warn" $ do
      forM_ textIOFunctions $ \(declName, function, fragment) ->
        it (convert function <> " should warn") $
          shouldWarnFunction declName function fragment

    describe "Data.Text.Lazy.IO functions should warn" $ do
      forM_ lazyTextIOFunctions $ \(declName, function, fragment) ->
        it (convert function <> " should warn") $
          shouldWarnFunction declName function fragment

    describe "Data.Text.IO.Utf8 functions should NOT warn" $ do
      forM_ utf8Declarations $ \declName ->
        it (convert declName <> " should NOT warn") $
          shouldNotWarnFunctionIn declName

-- | Declarations of the sample paired with the function of "Data.Text.IO" they use
-- and a fragment of the message of its rule.
textIOFunctions :: [(Text, Text, Text)]
textIOFunctions =
  [ ("useReadFile", "T.readFile", "Data.Text.IO.Utf8.readFile")
  , ("useWriteFile", "T.writeFile", "Data.Text.IO.Utf8.writeFile")
  , ("useAppendFile", "T.appendFile", "Data.Text.IO.Utf8.appendFile")
  , ("useHGetContents", "T.hGetContents", "Data.Text.IO.Utf8.hGetContents")
  , ("useHGetChunk", "T.hGetChunk", "Data.ByteString.hGetSome")
  , ("useHGetLine", "T.hGetLine", "Data.Text.IO.Utf8.hGetLine")
  , ("useHPutStr", "T.hPutStr", "Data.Text.IO.Utf8.hPutStr")
  , ("useHPutStrLn", "T.hPutStrLn", "Data.Text.IO.Utf8.hPutStrLn")
  , ("useInteract", "T.interact", "Data.Text.IO.Utf8.interact")
  , ("useGetContents", "T.getContents", "Data.Text.IO.Utf8.getContents")
  , ("useGetLine", "T.getLine", "Data.Text.IO.Utf8.getLine")
  , ("usePutStr", "T.putStr", "Data.Text.IO.Utf8.putStr")
  , ("usePutStrLn", "T.putStrLn", "Data.Text.IO.Utf8.putStrLn")
  ]

-- | Declarations of the sample paired with the function of "Data.Text.Lazy.IO" they use
-- and a fragment of the message of its rule.
lazyTextIOFunctions :: [(Text, Text, Text)]
lazyTextIOFunctions =
  [ ("useLazyReadFile", "TL.readFile", "Lazy IO")
  , ("useLazyWriteFile", "TL.writeFile", "Data.ByteString.Lazy.writeFile")
  , ("useLazyAppendFile", "TL.appendFile", "Data.ByteString.Lazy.appendFile")
  , ("useLazyHGetContents", "TL.hGetContents", "Lazy IO")
  , ("useLazyHGetLine", "TL.hGetLine", "Data.Text.IO.Utf8.hGetLine")
  , ("useLazyHPutStr", "TL.hPutStr", "Data.ByteString.Lazy.hPutStr")
  , ("useLazyHPutStrLn", "TL.hPutStrLn", "Data.ByteString.Lazy.Char8.hPutStrLn")
  , ("useLazyInteract", "TL.interact", "Lazy IO")
  , ("useLazyGetContents", "TL.getContents", "Lazy IO")
  , ("useLazyGetLine", "TL.getLine", "Data.Text.IO.Utf8.getLine")
  , ("useLazyPutStr", "TL.putStr", "Data.ByteString.Lazy.putStr")
  , ("useLazyPutStrLn", "TL.putStrLn", "Data.ByteString.Lazy.Char8.putStrLn")
  ]

-- | Declarations of the sample that use a function of "Data.Text.IO.Utf8".
utf8Declarations :: [Text]
utf8Declarations =
  [ "useUtf8ReadFile"
  , "useUtf8WriteFile"
  , "useUtf8AppendFile"
  , "useUtf8HGetContents"
  , "useUtf8HGetLine"
  , "useUtf8HPutStr"
  , "useUtf8HPutStrLn"
  , "useUtf8Interact"
  , "useUtf8GetContents"
  , "useUtf8GetLine"
  , "useUtf8PutStr"
  , "useUtf8PutStrLn"
  ]
