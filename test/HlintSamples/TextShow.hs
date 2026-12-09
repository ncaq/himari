-- Sample file to test the hlint hints that suggest show of text
-- instead of packing the String made by show.
module HlintSamples.TextShow where

import Data.Text qualified as T
import Data.Text.Lazy qualified as TL
import Himari

-- These should suggest Data.Text.show
usePackShow :: Int -> Text
usePackShow x = T.pack (show x)

usePackDollarShow :: Int -> Text
usePackDollarShow x = T.pack $ show x

usePackComposeShow :: Int -> Text
usePackComposeShow = T.pack . show

-- This should suggest Data.Text.Lazy.show
useLazyPackShow :: Int -> TL.Text
useLazyPackShow x = TL.pack (show x)

-- These should NOT suggest show of text
-- The String is not made by show
usePackShowFFloat :: Double -> Text
usePackShowFFloat x = T.pack (showFFloat (Just 1) x "")

-- hlint does not know the result type of convert
useConvertShow :: Int -> Text
useConvertShow x = convert (show x)
