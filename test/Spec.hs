{-# LANGUAGE OverloadedStrings #-}

-- Compiled with -main-is Spec (see the .cabal file) so it can import the
-- server's Main module and test the real routes.
module Spec (main) where

import Control.Monad.IO.Class (liftIO)
import Data.Aeson (Value, decode, object, (.=))
import Network.Wai.Test (simpleBody)
import Test.Hspec
import Test.Hspec.Wai (with, post, get, shouldRespondWith)
import Web.Scotty (scottyApp)

import qualified Main as Server
import Rotation

-- The prototype's default SPOT table
defaultSpots :: [(Zone, Spot)]
defaultSpots =
  [ (Z1, (7.5, 6.2)), (Z2, (7.5, 1.6)), (Z3, (4.5, 1.6))
  , (Z4, (1.5, 1.6)), (Z5, (1.5, 6.2)), (Z6, (4.5, 6.2)) ]

-- The prototype's default spots with the server back behind the end line
servingSpots :: [(Zone, Spot)]
servingSpots = replaceSpot Z1 (7.6, 9.9) defaultSpots

-- The prototype's "Illegal stack" preset
illegalStack :: [(Zone, Spot)]
illegalStack =
  [ (Z4, (5.2, 1.2)), (Z3, (4.0, 1.0)), (Z2, (7.2, 6.6))
  , (Z1, (8.4, 6.0)), (Z5, (1.6, 6.0)), (Z6, (4.6, 5.8)) ]

replaceSpot :: Zone -> Spot -> [(Zone, Spot)] -> [(Zone, Spot)]
replaceSpot z new = map (\(z2, s) -> if z2 == z then (z2, new) else (z2, s))

main :: IO ()
main = hspec $ do
  describe "rotateTimes" $ do
    it "comes back to the start after 6 rotations" $
      rotateTimes 6 lineup `shouldBe` lineup

    it "rotate moves S to Z6 and OH1 to Z1" $ do
      lookup "S" (rotate lineup) `shouldBe` Just Z6
      lookup "OH1" (rotate lineup) `shouldBe` Just Z1

  describe "problems" $ do
    it "default spots are legal when receiving" $
      problems False defaultSpots `shouldBe` []

    it "default spots are legal when serving" $ do
      problems True defaultSpots `shouldBe` []
      isLegal True servingSpots `shouldBe` True

    it "Illegal stack preset gives exactly two problems, in order" $
      problems False illegalStack `shouldBe`
        ["Z2 must be closer to the net than Z1", "Z4 must be left of Z3"]

    it "ignores Z1 when serving" $ do
      -- Z1 right at the net on the left: breaks Z2/Z1 and Z6/Z1
      let spots = replaceSpot Z1 (2.0, 0.5) defaultSpots
      problems False spots `shouldBe`
        ["Z2 must be closer to the net than Z1", "Z6 must be left of Z1"]
      problems True spots `shouldBe` []
      isLegal True spots `shouldBe` True

    it "counts a tie as a fault" $ do
      let spots = replaceSpot Z3 (4.5, 6.2) defaultSpots
      problems False spots `shouldBe` ["Z3 must be closer to the net than Z6"]

  describe "faults (structured, in Main)" $
    it "gives the same messages as problems" $
      let cases = [ (sv, sp) | sv <- [False, True]
                             , sp <- [defaultSpots, illegalStack
                                     , replaceSpot Z1 (2.0, 0.5) defaultSpots
                                     , replaceSpot Z3 (4.5, 6.2) defaultSpots] ]
      in mapM_ (\(sv, sp) -> map Server.faultMessage (Server.faults sv sp)
                               `shouldBe` problems sv sp) cases

  describe "zone text" $
    it "round-trips every zone" $
      mapM_ (\z -> Server.zoneFromText (Server.zoneToText z) `shouldBe` Right z)
            [Z1, Z2, Z3, Z4, Z5, Z6]

  with (scottyApp Server.app) $ describe "API" $ do
    it "POST /api/rotate rotates the lineup" $ do
      resp <- post "/api/rotate"
        "{\"players\":[[\"S\",\"Z1\"],[\"OH1\",\"Z2\"],[\"MB1\",\"Z3\"],[\"OPP\",\"Z4\"],[\"OH2\",\"Z5\"],[\"MB2\",\"Z6\"]],\"times\":1}"
      liftIO $ decode (simpleBody resp) `shouldBe` Just (object
        [ "players" .= [ ("S", "Z6"), ("OH1", "Z1"), ("MB1", "Z2")
                       , ("OPP", "Z3"), ("OH2", "Z4"), ("MB2", "Z5") :: (String, String) ] ])

    it "POST /api/rotate accepts negative times" $ do
      resp <- post "/api/rotate" "{\"players\":[[\"S\",\"Z6\"]],\"times\":-1}"
      liftIO $ decode (simpleBody resp) `shouldBe`
        Just (object ["players" .= [("S", "Z1") :: (String, String)]])

    it "POST /api/check reports the illegal stack" $ do
      resp <- post "/api/check"
        "{\"serving\":false,\"spots\":[\
        \{\"zone\":\"Z4\",\"across\":5.2,\"fromNet\":1.2},\
        \{\"zone\":\"Z3\",\"across\":4.0,\"fromNet\":1.0},\
        \{\"zone\":\"Z2\",\"across\":7.2,\"fromNet\":6.6},\
        \{\"zone\":\"Z1\",\"across\":8.4,\"fromNet\":6.0},\
        \{\"zone\":\"Z5\",\"across\":1.6,\"fromNet\":6.0},\
        \{\"zone\":\"Z6\",\"across\":4.6,\"fromNet\":5.8}]}"
      let msg1 = "Z2 must be closer to the net than Z1" :: String
          msg2 = "Z4 must be left of Z3" :: String
      liftIO $ (decode (simpleBody resp) :: Maybe Value) `shouldBe` Just (object
        [ "legal" .= False
        , "messages" .= [msg1, msg2]
        , "problems" .=
            [ object ["kind" .= ("front" :: String), "a" .= ("Z2" :: String), "b" .= ("Z1" :: String), "message" .= msg1]
            , object ["kind" .= ("left" :: String), "a" .= ("Z4" :: String), "b" .= ("Z3" :: String), "message" .= msg2] ]
        ])

    it "POST /api/rotate rejects a bad zone with 400" $
      post "/api/rotate" "{\"players\":[[\"S\",\"Z7\"]],\"times\":1}"
        `shouldRespondWith` 400

    it "POST /api/check rejects a missing zone with 400" $
      post "/api/check" "{\"serving\":false,\"spots\":[{\"zone\":\"Z1\",\"across\":1,\"fromNet\":1}]}"
        `shouldRespondWith` 400

    it "GET /api/source serves Rotation.hs" $
      get "/api/source" `shouldRespondWith` 200
