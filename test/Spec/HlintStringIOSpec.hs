module Spec.HlintStringIOSpec (tests) where

import Himari
import HlintRunner
import Test.Sandwich

tests :: TopSpec
tests = do
  describe "hlint rules for String IO functions of System.IO" . withSample "StringIO.hs" $ do
    describe "functions that Himari replaces with Text versions should warn" $ do
      forM_ replacedFunctions $ \(declName, function, fragment) ->
        it (convert function <> " should warn") $
          shouldWarnFunction declName function fragment

    describe "functions that Himari still exports should warn" $ do
      forM_ exportedFunctions $ \(declName, function, fragment) ->
        it (convert function <> " should warn") $
          shouldWarnFunction declName function fragment

-- | Declarations of the sample paired with the function of "System.IO" they use
-- and a fragment of the message of its rule.
-- "Himari" exports Text versions of these functions under the same names,
-- so their rules in @.hlint.yaml@ are qualified only with @System.IO@.
replacedFunctions :: [(Text, Text, Text)]
replacedFunctions =
  [ ("useReadFile", "IO.readFile", "Use readFile of Himari (Data.Text.IO.Utf8)")
  , ("useWriteFile", "IO.writeFile", "Use writeFile of Himari (Data.Text.IO.Utf8)")
  , ("useAppendFile", "IO.appendFile", "Use appendFile of Himari (Data.Text.IO.Utf8)")
  , ("useGetLine", "IO.getLine", "Use getLine of Himari (Data.Text.IO)")
  , ("useGetContents", "IO.getContents", "Use getContents of Himari (strict Data.Text.IO)")
  , ("useInteract", "IO.interact", "Use interact of Himari (strict Data.Text.IO)")
  , ("usePutStr", "IO.putStr", "Use putStr of Himari (Data.Text.IO)")
  , ("usePutStrLn", "IO.putStrLn", "Use putStrLn of Himari (Data.Text.IO)")
  ]

-- | Declarations of the sample paired with the function of "System.IO" they use
-- and a fragment of the message of its rule.
-- "Himari" exports these functions as they are, since they have no Text counterpart.
exportedFunctions :: [(Text, Text, Text)]
exportedFunctions =
  [ ("useGetChar", "IO.getChar", "String IO. Use Text or ByteString.")
  , ("useReadIO", "IO.readIO", "partial (uses read)")
  , ("useReadLn", "IO.readLn", "partial (uses read)")
  , ("usePutChar", "IO.putChar", "String IO. Use Text or ByteString.")
  , ("usePrint", "IO.print", "String IO. Use Text or ByteString.")
  ]
