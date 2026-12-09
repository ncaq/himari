{-# OPTIONS_GHC -Wno-x-partial #-}

-- Sample file to test that hlint rules match symbols imported from Himari
-- with an explicit import list.
module HlintSamples.ReexportExplicitImport where

import Himari (IO, Int, Maybe, Text, head, headMay, print, readFile)

-- These should trigger warnings
useHead :: [Int] -> Int
useHead = head

usePrint :: IO ()
usePrint = print (1 :: Int)

-- These should NOT trigger warnings
useHeadMay :: [Int] -> Maybe Int
useHeadMay = headMay

useReadFile :: IO Text
useReadFile = readFile "foo.txt"
