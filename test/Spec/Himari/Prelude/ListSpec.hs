-- | Tests for list-related re-exports in Himari.Prelude.
module Spec.Himari.Prelude.ListSpec (tests) where

import Himari
import Test.Sandwich

tests :: TopSpec
tests = describe "List" $ do
  describe "Data.List" $ do
    it "sort is available" $
      sort [3, 1, 2 :: Int] `shouldBe` [1, 2, 3]

    it "sortOn is available" $
      sortOn negate [3, 1, 2 :: Int] `shouldBe` [3, 2, 1]

    it "isPrefixOf is available" $
      ("ab" `isPrefixOf` ("abc" :: String)) `shouldBe` True

    it "intercalate is available" $
      intercalate ", " ["a", "b", "c" :: String] `shouldBe` "a, b, c"

  describe "Control.Lens takes priority over Data.List" $ do
    it "uncons is the general one of Control.Lens" $
      uncons ("abc" :: Text) `shouldBe` Just ('a', "bc")

    it "unsnoc is the general one of Control.Lens" $
      unsnoc ("abc" :: Text) `shouldBe` Just ("ab", 'c')

  describe "Data.Containers.ListUtils" $ do
    it "nubOrd is available" $
      nubOrd [3, 1, 3, 2, 1 :: Int] `shouldBe` [3, 1, 2]

    it "nubOrdOn is available" $
      nubOrdOn abs [3, -3, 1, -1, 2 :: Int] `shouldBe` [3, 1, 2]
