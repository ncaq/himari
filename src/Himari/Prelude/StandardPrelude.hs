{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | "Prelude" re-exports, hiding the 'String' IO functions
-- that "Himari.Prelude.TextIO" provides as @Text@ functions under the same names.
module Himari.Prelude.StandardPrelude
  ( module Export
  ) where

-- 'print', 'getChar', 'putChar', 'readIO', and 'readLn' have no @Text@ counterpart,
-- so they are still exported, and hlint warns them.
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
