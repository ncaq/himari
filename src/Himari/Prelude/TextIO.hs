{-# LANGUAGE Safe #-}
{-# LANGUAGE NoGeneralizedNewtypeDeriving #-}

-- | @Text@ IO functions under the names of the 'String' IO functions of "Prelude".
--
-- 'readFile', 'writeFile', and 'appendFile' are those of "Data.Text.IO.Utf8".
-- They read and write files in UTF-8 regardless of the locale,
-- since the encoding of the content of a file has nothing to do with the locale.
-- They do not convert line endings either.
--
-- The functions for the standard input and output and for handles are those of "Data.Text.IO".
-- They follow the encoding of the handle,
-- which is the encoding of the locale unless it is changed,
-- since the locale declares the encoding of the terminal.
-- With the encoding of the locale,
-- they throw an exception for a character that cannot be encoded or decoded
-- instead of garbling it.
--
-- Unlike the lazy 'String' IO of "Prelude",
-- 'readFile', 'getContents', and 'interact' read the whole input strictly.
module Himari.Prelude.TextIO
  ( module Export
  ) where

import Data.Text.IO as Export hiding (appendFile, readFile, writeFile)
import Data.Text.IO.Utf8 as Export (appendFile, readFile, writeFile)
