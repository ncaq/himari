module Spec.HlintTextSpec (tests) where

import Himari
import HlintRunner
import Test.Sandwich

tests :: TopSpec
tests = do
  describe "hlint text library rules" . withSample "TextShow.hs" $ do
    describe "pack of show suggests show of text" $ do
      it "Data.Text.pack (show x) should suggest Data.Text.show" $
        shouldSuggestIn "usePackShow" "Use Data.Text.show"

      it "Data.Text.pack $ show x should suggest Data.Text.show" $
        shouldSuggestIn "usePackDollarShow" "Use Data.Text.show"

      it "Data.Text.pack . show should suggest Data.Text.show" $
        shouldSuggestIn "usePackComposeShow" "Use Data.Text.show"

      it "Data.Text.Lazy.pack (show x) should suggest Data.Text.Lazy.show" $
        shouldSuggestIn "useLazyPackShow" "Use Data.Text.Lazy.show"

    describe "Other conversions should not suggest show of text" $ do
      it "Data.Text.pack of showFFloat should NOT suggest Data.Text.show" $
        shouldNotSuggestIn "usePackShowFFloat" "Use Data.Text.show"

      it "convert (show x) should NOT suggest Data.Text.show" $
        shouldNotSuggestIn "useConvertShow" "Use Data.Text.show"
