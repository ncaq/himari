module Spec.HlintExtensionSpec (tests) where

import Himari
import HlintRunner
import Test.Sandwich

tests :: TopSpec
tests = do
  describe "hlint extension restriction rules" . withSample "ExtensionDangerous.hs" $ do
    describe "Dangerous extensions" $ do
      it "AllowAmbiguousTypes should warn" $
        shouldWarnExtension "AllowAmbiguousTypes"

    describe "Discouraged extensions" $ do
      it "ImplicitParams should warn" $
        shouldWarnExtension "ImplicitParams"

      it "UndecidableInstances should warn" $
        shouldWarnExtension "UndecidableInstances"
