{-# LANGUAGE TemplateHaskell #-}
{-# OPTIONS_GHC -F -pgmF sandwich-discover #-}
{-# OPTIONS_GHC -Wno-type-defaults #-}

-- | `test/Spec`以下のモジュールを、
-- sandwich-discoverで自動的に集めてテストツリーにします。
-- `test/Spec`以下の全てのモジュールは、
-- `tests`という名前でテストをexportする必要があります。
-- テストではない補助のモジュールは`test/Spec`の外に置いてください。
module Spec (tests) where

import Test.Sandwich

#insert_test_imports

tests :: TopSpec
tests = $(getSpecFromFolder defaultGetSpecFromFolderOptions)
