{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE DeriveGeneric #-}

-- The web server. Everything to do with HTTP and JSON lives here, so that
-- src/Rotation.hs stays plain Haskell with no libraries.
--
-- The test suite imports `app` and `faults` from this module, which is why
-- they are exported next to `main`.
module Main (main, app, faults, faultMessage, zoneFromText, zoneToText) where

import Data.Aeson (FromJSON, eitherDecode, object, (.=))
import Data.Maybe (fromMaybe)
import GHC.Generics (Generic)
import Network.HTTP.Types.Status (status400)
import System.Environment (lookupEnv)
import Web.Scotty

import Rotation


-- ZONES AS TEXT

-- Zones travel over the wire as the strings "Z1" to "Z6".
zoneFromText :: String -> Either String Zone
zoneFromText "Z1" = Right Z1
zoneFromText "Z2" = Right Z2
zoneFromText "Z3" = Right Z3
zoneFromText "Z4" = Right Z4
zoneFromText "Z5" = Right Z5
zoneFromText "Z6" = Right Z6
zoneFromText other = Left ("unknown zone " ++ show other ++ " (expected Z1 to Z6)")

zoneToText :: Zone -> String
zoneToText z = show z

allZones :: [Zone]
allZones = [Z1, Z2, Z3, Z4, Z5, Z6]


-- REQUEST BODIES

-- { "players": [["S","Z1"], ...], "times": 1 }
data RotateRequest = RotateRequest
  { players :: [(String, String)]
  , times   :: Maybe Int
  } deriving (Show, Generic)

instance FromJSON RotateRequest

-- { "serving": false, "spots": [{"zone":"Z1","across":7.5,"fromNet":6.2}, ...] }
data CheckRequest = CheckRequest
  { serving :: Bool
  , spots   :: [SpotRequest]
  } deriving (Show, Generic)

instance FromJSON CheckRequest

data SpotRequest = SpotRequest
  { zone    :: String
  , across  :: Double
  , fromNet :: Double
  } deriving (Show, Generic)

instance FromJSON SpotRequest


-- TURNING JSON INTO ROTATION TYPES

readPlayer :: (String, String) -> Either String Player
readPlayer (name, zoneText) =
  case zoneFromText zoneText of
    Left err -> Left err
    Right z  -> Right (name, z)

readSpot :: SpotRequest -> Either String (Zone, Spot)
readSpot s =
  case zoneFromText (zone s) of
    Left err -> Left err
    Right z  -> Right (z, (across s, fromNet s))

-- Every zone must appear exactly once, otherwise spotOf would quietly
-- fall back to (0, 0) for a missing zone.
checkAllZones :: [(Zone, Spot)] -> Either String [(Zone, Spot)]
checkAllZones zoneSpots
  | length zoneSpots == 6 && all appearsOnce allZones = Right zoneSpots
  | otherwise = Left "spots must list each zone Z1 to Z6 exactly once"
  where
    appearsOnce z = length (filter (\(z2, _) -> z2 == z) zoneSpots) == 1


-- STRUCTURED FAULTS

-- The same pairs, in the same order, as `problems` in Rotation.hs, but kept
-- as (kind, a, b) so the page knows which players and lines to draw in red.
-- A test checks that the messages here match `problems` exactly.
faults :: Bool -> [(Zone, Spot)] -> [(String, Zone, Zone)]
faults isServing zoneSpots = concatMap checkPair pairs
  where
    pairs =
      [ ("front", Z4, Z5), ("front", Z3, Z6), ("front", Z2, Z1)
      , ("left", Z4, Z3), ("left", Z3, Z2), ("left", Z5, Z6), ("left", Z6, Z1) ]

    checkPair (kind, a, b)
      | isServing && (a == Z1 || b == Z1) = []
      | kind == "front" && closerToNet (spotOf a zoneSpots) (spotOf b zoneSpots) = []
      | kind == "left" && leftOf (spotOf a zoneSpots) (spotOf b zoneSpots) = []
      | otherwise = [(kind, a, b)]

faultMessage :: (String, Zone, Zone) -> String
faultMessage ("front", a, b) = show a ++ " must be closer to the net than " ++ show b
faultMessage (_, a, b)       = show a ++ " must be left of " ++ show b


-- THE SERVER

badRequest :: String -> ActionM ()
badRequest msg = do
  status status400
  json (object ["error" .= msg])

-- Decode the request body, or answer 400 with aeson's message.
withBody :: FromJSON a => (a -> ActionM ()) -> ActionM ()
withBody handler = do
  bytes <- body
  case eitherDecode bytes of
    Left err  -> badRequest ("bad JSON: " ++ err)
    Right req -> handler req

app :: ScottyM ()
app = do
  get "/" $ do
    setHeader "Content-Type" "text/html; charset=utf-8"
    file "static/index.html"

  -- The page shows this file, so the source panel is never out of date.
  get "/api/source" $ do
    setHeader "Content-Type" "text/plain; charset=utf-8"
    file "src/Rotation.hs"

  post "/api/rotate" $ withBody $ \req ->
    case mapM readPlayer (players req) of
      Left err -> badRequest err
      Right ps -> do
        -- `mod` 6 turns -1 into 5, so "rotate back" works too.
        let n = fromMaybe 1 (times req) `mod` 6
            rotated = rotateTimes n ps
        json (object ["players" .= [ (name, zoneToText z) | (name, z) <- rotated ]])

  post "/api/check" $ withBody $ \req ->
    case mapM readSpot (spots req) >>= checkAllZones of
      Left err -> badRequest err
      Right zoneSpots -> do
        let s = serving req
        json (object
          [ "legal"    .= isLegal s zoneSpots
          , "messages" .= problems s zoneSpots
          , "problems" .= [ object [ "kind" .= kind
                                   , "a" .= zoneToText a
                                   , "b" .= zoneToText b
                                   , "message" .= faultMessage f ]
                          | f@(kind, a, b) <- faults s zoneSpots ]
          ])

main :: IO ()
main = do
  portVar <- lookupEnv "PORT"
  let port = maybe 3000 read portVar
  putStrLn ("Volleyball rotation checker on http://localhost:" ++ show port)
  scotty port app
