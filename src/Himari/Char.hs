{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- hlint asks to import "Data.Char" with the alias C,
-- but this module imports it with the alias Export to re-export it.
{- HLINT ignore "Avoid restricted alias" -}

-- | "Data.Char" re-exports, with safe alternatives to its partial functions.
--
-- The partial functions "Data.Char".'digitToInt', "Data.Char".'intToDigit',
-- and "Data.Char".'chr' are hidden.
-- Use 'digitToIntMay', 'intToDigitMay', and 'chrMay' instead.
--
-- The constructors of 'GeneralCategory' are hidden,
-- since names such as @Space@, @Control@, and @Format@ are too generic and likely to conflict.
-- The type itself and 'generalCategory' are still exported.
-- Import "Data.Char" qualified as @C@ to use the hidden names.
module Himari.Char
  ( digitToIntMay
  , intToDigitMay
  , chrMay
  , module Export
  ) where

import Data.Char as Export hiding
  ( ClosePunctuation
  , ConnectorPunctuation
  , Control
  , CurrencySymbol
  , DashPunctuation
  , DecimalNumber
  , EnclosingMark
  , FinalQuote
  , Format
  , InitialQuote
  , LetterNumber
  , LineSeparator
  , LowercaseLetter
  , MathSymbol
  , ModifierLetter
  , ModifierSymbol
  , NonSpacingMark
  , NotAssigned
  , OpenPunctuation
  , OtherLetter
  , OtherNumber
  , OtherPunctuation
  , OtherSymbol
  , ParagraphSeparator
  , PrivateUse
  , Space
  , SpacingCombiningMark
  , Surrogate
  , TitlecaseLetter
  , UppercaseLetter
  , chr
  , digitToInt
  , intToDigit
  )
import Data.Char qualified as C
import Himari.SafePrelude

-- | Safe version of "Data.Char".'digitToInt'.
--
-- Converts a hexadecimal digit character to the corresponding 'Int' value.
-- Accepts decimal digits (@\'0\'@-@\'9\'@), lowercase hex digits (@\'a\'@-@\'f\'@),
-- and uppercase hex digits (@\'A\'@-@\'F\'@).
--
-- Returns 'Nothing' for characters outside the valid range,
-- instead of throwing an exception like "Data.Char".'digitToInt'.
--
-- >>> digitToIntMay '0'
-- Just 0
-- >>> digitToIntMay '9'
-- Just 9
-- >>> digitToIntMay 'a'
-- Just 10
-- >>> digitToIntMay 'F'
-- Just 15
-- >>> digitToIntMay 'g'
-- Nothing
-- >>> digitToIntMay ' '
-- Nothing
digitToIntMay :: C.Char -> Maybe Int
digitToIntMay c
  | C.isHexDigit c = Just (C.digitToInt c {- HLINT ignore "Avoid restricted function" -})
  | otherwise = Nothing

-- | Safe version of "Data.Char".'intToDigit'.
--
-- Converts an 'Int' in the range 0..15 to the corresponding
-- single hexadecimal digit 'Char' (using lowercase @\'a\'@-@\'f\'@ for 10-15).
--
-- Returns 'Nothing' for values outside the valid range,
-- instead of throwing an exception like "Data.Char".'intToDigit'.
--
-- >>> intToDigitMay 0
-- Just '0'
-- >>> intToDigitMay 10
-- Just 'a'
-- >>> intToDigitMay 15
-- Just 'f'
-- >>> intToDigitMay (-1)
-- Nothing
-- >>> intToDigitMay 16
-- Nothing
intToDigitMay :: Int -> Maybe C.Char
intToDigitMay n
  | 0 <= n, n <= 15 = Just (C.intToDigit n {- HLINT ignore "Avoid restricted function" -})
  | otherwise = Nothing

-- | Safe version of "Data.Char".'chr'.
--
-- Converts an 'Int' to a Unicode 'Char'.
-- Valid code points are 0 to 0x10FFFF, excluding the surrogate range
-- 0xD800 to 0xDFFF.
--
-- Returns 'Nothing' for invalid code points,
-- instead of throwing an exception like "Data.Char".'chr'.
--
-- >>> chrMay 65
-- Just 'A'
-- >>> chrMay 0x3042
-- Just '\12354'
-- >>> chrMay 0x10FFFF
-- Just '\1114111'
-- >>> chrMay (-1)
-- Nothing
-- >>> chrMay 0x110000
-- Nothing
-- >>> chrMay 0xD800
-- Nothing
-- >>> chrMay 0xDFFF
-- Nothing
chrMay :: Int -> Maybe C.Char
chrMay n
  | n < 0 = Nothing
  | 0x10FFFF < n = Nothing
  | 0xD800 <= n, n <= 0xDFFF = Nothing -- surrogate range
  | otherwise = Just (C.chr n {- HLINT ignore "Avoid restricted function" -})
