-- Sample file to test hlint rules for the String IO functions of System.IO.
-- Himari exports Text versions of some of them under the same names,
-- so the rules for those are qualified only with System.IO
-- and have to match the functions imported from System.IO.
module HlintSamples.StringIO where

import Himari
import System.IO qualified as IO

-- String IO functions that Himari replaces with Text versions (should warn)
useReadFile :: IO String
useReadFile = IO.readFile "foo.txt"

useWriteFile :: IO ()
useWriteFile = IO.writeFile "foo.txt" "a"

useAppendFile :: IO ()
useAppendFile = IO.appendFile "foo.txt" "a"

useGetLine :: IO String
useGetLine = IO.getLine

useGetContents :: IO String
useGetContents = IO.getContents

useInteract :: IO ()
useInteract = IO.interact id

usePutStr :: IO ()
usePutStr = IO.putStr "a"

usePutStrLn :: IO ()
usePutStrLn = IO.putStrLn "a"

-- String IO functions that Himari still exports (should warn)
useGetChar :: IO Char
useGetChar = IO.getChar

useReadIO :: IO Int
useReadIO = IO.readIO "1"

useReadLn :: IO Int
useReadLn = IO.readLn

usePutChar :: IO ()
usePutChar = IO.putChar 'a'

usePrint :: IO ()
usePrint = IO.print (1 :: Int)
