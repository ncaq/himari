-- | Tests for process-related re-exports in Himari.Prelude.
module Spec.Himari.Prelude.ProcessSpec (tests) where

import Himari
import Test.Sandwich

tests :: TopSpec
tests = describe "Process" $ do
  describe "System.Process.Typed" $ do
    it "setEnv sets the environment variables of a child process" $ do
      output <-
        readProcessStdout_ . setEnv [("HIMARI_TEST_SET_ENV", "child")] $
          proc "printenv" ["HIMARI_TEST_SET_ENV"]
      output `shouldBe` "child\n"
