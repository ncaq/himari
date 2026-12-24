module Main (main) where

import Himari
import Himari.StdioChild (lookupStdioChild, runStdioAction)
import Spec qualified
import Test.Sandwich

main :: IO ()
main =
  lookupStdioChild
    >>= maybe (runSandwichWithCommandLineArgs defaultOptions Spec.tests) runStdioAction
