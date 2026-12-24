module Spec.HlintTextIOSpec (tests) where

import Himari
import HlintRunner
import Test.Sandwich

tests :: TopSpec
tests = do
  describe "hlint rules for locale-dependent text file IO" . withSample "TextIOEncoding.hs" $ do
    describe "Data.Text.IO file functions should warn" $ do
      forM_ textFileFunctions $ \(declName, function, fragment) ->
        it (convert function <> " should warn") $
          shouldWarnFunction declName function fragment

    describe "Data.Text.Lazy.IO file functions should warn" $ do
      forM_ lazyTextFileFunctions $ \(declName, function, fragment) ->
        it (convert function <> " should warn") $
          shouldWarnFunction declName function fragment

    describe "standard IO and handle functions should NOT warn" $ do
      forM_ localeDeclarations $ \declName ->
        it (convert declName <> " should NOT warn") $
          shouldNotWarnFunctionIn declName

    describe "Data.Text.IO.Utf8 functions should NOT warn" $ do
      forM_ utf8Declarations $ \declName ->
        it (convert declName <> " should NOT warn") $
          shouldNotWarnFunctionIn declName

-- | Declarations of the sample paired with the function of "Data.Text.IO" they use
-- and a fragment of the message of its rule.
textFileFunctions :: [(Text, Text, Text)]
textFileFunctions =
  [ ("useReadFile", "T.readFile", "Use readFile of Himari (Data.Text.IO.Utf8)")
  , ("useWriteFile", "T.writeFile", "Use writeFile of Himari (Data.Text.IO.Utf8)")
  , ("useAppendFile", "T.appendFile", "Use appendFile of Himari (Data.Text.IO.Utf8)")
  ]

-- | Declarations of the sample paired with the function of "Data.Text.Lazy.IO" they use
-- and a fragment of the message of its rule.
lazyTextFileFunctions :: [(Text, Text, Text)]
lazyTextFileFunctions =
  [ ("useLazyReadFile", "TL.readFile", "Use readFile of Himari (Data.Text.IO.Utf8)")
  , ("useLazyWriteFile", "TL.writeFile", "Data.ByteString.Lazy.writeFile")
  , ("useLazyAppendFile", "TL.appendFile", "Data.ByteString.Lazy.appendFile")
  ]

-- | Declarations of the sample that use a standard IO or handle function
-- of "Data.Text.IO" or "Data.Text.Lazy.IO".
-- They follow the locale on purpose, so the rules must not warn them.
localeDeclarations :: [Text]
localeDeclarations =
  [ "useHGetContents"
  , "useHGetLine"
  , "useHPutStr"
  , "useHPutStrLn"
  , "useInteract"
  , "useGetContents"
  , "useGetLine"
  , "usePutStr"
  , "usePutStrLn"
  , "useLazyHPutStr"
  , "useLazyPutStr"
  , "useLazyPutStrLn"
  ]

-- | Declarations of the sample that use a function of "Data.Text.IO.Utf8".
utf8Declarations :: [Text]
utf8Declarations =
  [ "useUtf8ReadFile"
  , "useUtf8WriteFile"
  , "useUtf8AppendFile"
  ]
