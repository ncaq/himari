{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | "Prelude" re-exports, hiding the 'String' IO functions
-- that "Data.Text.IO.Utf8" provides under the same names.
--
-- "Himari.SafePrelude" re-exports "Data.Text.IO.Utf8" instead,
-- whose functions read and write @Text@ in UTF-8 regardless of the locale.
module Himari.Prelude.Prelude
  ( module Export
  ) where

import Prelude as Export hiding
  ( appendFile
  , getContents
  , getLine
  , interact
  , putStr
  , putStrLn
  , readFile
  , writeFile
  )
