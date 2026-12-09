-- Sample file to test hlint rules for the text IO functions whose encoding depends on the locale.
-- `Data.Text` and the IO modules share an alias as usual,
-- so the rules have to tell the modules apart by the alias.
module HlintSamples.TextIOEncoding where

import Data.Text qualified as T
import Data.Text.IO qualified as T
import Data.Text.IO.Utf8 qualified as Utf8
import Data.Text.Lazy qualified as TL
import Data.Text.Lazy.IO qualified as TL
import Himari

-- Data.Text.IO functions (should warn)
useReadFile :: IO Text
useReadFile = T.readFile "foo.txt"

useWriteFile :: Text -> IO ()
useWriteFile = T.writeFile "foo.txt"

useAppendFile :: Text -> IO ()
useAppendFile = T.appendFile "foo.txt"

useHGetContents :: Handle -> IO Text
useHGetContents = T.hGetContents

useHGetChunk :: Handle -> IO Text
useHGetChunk = T.hGetChunk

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

-- Data.Text.Lazy.IO functions (should warn)
useLazyReadFile :: IO LazyText
useLazyReadFile = TL.readFile "foo.txt"

useLazyWriteFile :: LazyText -> IO ()
useLazyWriteFile = TL.writeFile "foo.txt"

useLazyAppendFile :: LazyText -> IO ()
useLazyAppendFile = TL.appendFile "foo.txt"

useLazyHGetContents :: Handle -> IO LazyText
useLazyHGetContents = TL.hGetContents

useLazyHGetLine :: Handle -> IO LazyText
useLazyHGetLine = TL.hGetLine

useLazyHPutStr :: Handle -> LazyText -> IO ()
useLazyHPutStr = TL.hPutStr

useLazyHPutStrLn :: Handle -> LazyText -> IO ()
useLazyHPutStrLn = TL.hPutStrLn

useLazyInteract :: IO ()
useLazyInteract = TL.interact TL.toUpper

useLazyGetContents :: IO LazyText
useLazyGetContents = TL.getContents

useLazyGetLine :: IO LazyText
useLazyGetLine = TL.getLine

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

useUtf8HGetContents :: Handle -> IO Text
useUtf8HGetContents = Utf8.hGetContents

useUtf8HGetLine :: Handle -> IO Text
useUtf8HGetLine = Utf8.hGetLine

useUtf8HPutStr :: Handle -> Text -> IO ()
useUtf8HPutStr = Utf8.hPutStr

useUtf8HPutStrLn :: Handle -> Text -> IO ()
useUtf8HPutStrLn = Utf8.hPutStrLn

useUtf8Interact :: IO ()
useUtf8Interact = Utf8.interact T.toUpper

useUtf8GetContents :: IO Text
useUtf8GetContents = Utf8.getContents

useUtf8GetLine :: IO Text
useUtf8GetLine = Utf8.getLine

useUtf8PutStr :: Text -> IO ()
useUtf8PutStr = Utf8.putStr

useUtf8PutStrLn :: Text -> IO ()
useUtf8PutStrLn = Utf8.putStrLn
