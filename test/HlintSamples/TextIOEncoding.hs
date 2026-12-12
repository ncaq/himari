-- Sample file to test hlint rules for the text file IO functions,
-- whose encoding depends on the locale.
-- `Data.Text` and the IO modules share an alias as usual,
-- so the rules have to tell the modules apart by the alias.
module HlintSamples.TextIOEncoding where

import Data.Text qualified as T
import Data.Text.IO qualified as T
import Data.Text.IO.Utf8 qualified as Utf8
import Data.Text.Lazy.IO qualified as TL
import Himari

-- Data.Text.IO file functions (should warn)
useReadFile :: IO Text
useReadFile = T.readFile "foo.txt"

useWriteFile :: Text -> IO ()
useWriteFile = T.writeFile "foo.txt"

useAppendFile :: Text -> IO ()
useAppendFile = T.appendFile "foo.txt"

-- Data.Text.Lazy.IO file functions (should warn)
useLazyReadFile :: IO LazyText
useLazyReadFile = TL.readFile "foo.txt"

useLazyWriteFile :: LazyText -> IO ()
useLazyWriteFile = TL.writeFile "foo.txt"

useLazyAppendFile :: LazyText -> IO ()
useLazyAppendFile = TL.appendFile "foo.txt"

-- Data.Text.IO standard IO and handle functions follow the locale on purpose (should NOT warn)
useHGetContents :: Handle -> IO Text
useHGetContents = T.hGetContents

useHGetLine :: Handle -> IO Text
useHGetLine = T.hGetLine

useHPutStr :: Handle -> Text -> IO ()
useHPutStr = T.hPutStr

useHPutStrLn :: Handle -> Text -> IO ()
useHPutStrLn = T.hPutStrLn

useInteract :: IO ()
useInteract = T.interact T.toUpper

useGetContents :: IO Text
useGetContents = T.getContents

useGetLine :: IO Text
useGetLine = T.getLine

usePutStr :: Text -> IO ()
usePutStr = T.putStr

usePutStrLn :: Text -> IO ()
usePutStrLn = T.putStrLn

-- Data.Text.Lazy.IO standard IO and handle functions (should NOT warn)
useLazyHPutStr :: Handle -> LazyText -> IO ()
useLazyHPutStr = TL.hPutStr

useLazyPutStr :: LazyText -> IO ()
useLazyPutStr = TL.putStr

useLazyPutStrLn :: LazyText -> IO ()
useLazyPutStrLn = TL.putStrLn

-- Data.Text.IO.Utf8 functions do not depend on the locale (should NOT warn)
useUtf8ReadFile :: IO Text
useUtf8ReadFile = Utf8.readFile "foo.txt"

useUtf8WriteFile :: Text -> IO ()
useUtf8WriteFile = Utf8.writeFile "foo.txt"

useUtf8AppendFile :: Text -> IO ()
useUtf8AppendFile = Utf8.appendFile "foo.txt"
