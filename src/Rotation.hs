module Rotation where

-- The six zones on our side of the court
data Zone = Z1 | Z2 | Z3 | Z4 | Z5 | Z6
  deriving (Show, Eq)

-- A player is a name and the zone they start the rally in
type Player = (String, Zone)

lineup :: [Player]
lineup = [("S", Z1), ("OH1", Z2), ("MB1", Z3), ("OPP", Z4), ("OH2", Z5), ("MB2", Z6)]


-- ROTATING

-- Where each zone moves after a side-out (clockwise)
nextZone :: Zone -> Zone
nextZone Z1 = Z6
nextZone Z2 = Z1
nextZone Z3 = Z2
nextZone Z4 = Z3
nextZone Z5 = Z4
nextZone Z6 = Z5

rotatePlayer :: Player -> Player
rotatePlayer (name, zone) = (name, nextZone zone)

rotate :: [Player] -> [Player]
rotate players = map rotatePlayer players

-- Rotate n times
rotateTimes :: Int -> [Player] -> [Player]
rotateTimes 0 players = players
rotateTimes n players = rotateTimes (n - 1) (rotate players)


-- OVERLAP

-- Where someone is standing: (metres from left sideline, metres from net)
type Spot = (Double, Double)

-- Find the spot for a zone in a list like [(Z1, (7.5, 6.2)), ...]
spotOf :: Zone -> [(Zone, Spot)] -> Spot
spotOf zone spots =
  case lookup zone spots of
    Just spot -> spot
    Nothing   -> (0, 0)

closerToNet :: Spot -> Spot -> Bool
closerToNet (_, netA) (_, netB) = netA < netB

leftOf :: Spot -> Spot -> Bool
leftOf (sideA, _) (sideB, _) = sideA < sideB

-- Every rule that is broken, as a message. An empty list means legal.
-- When we are serving, the server (Z1) doesn't count.
problems :: Bool -> [(Zone, Spot)] -> [String]
problems serving spots =
  checkFront Z4 Z5 ++ checkFront Z3 Z6 ++ checkFront Z2 Z1 ++
  checkLeft Z4 Z3 ++ checkLeft Z3 Z2 ++ checkLeft Z5 Z6 ++ checkLeft Z6 Z1
  where
    skip a b = serving && (a == Z1 || b == Z1)

    checkFront a b
      | skip a b = []
      | closerToNet (spotOf a spots) (spotOf b spots) = []
      | otherwise = [show a ++ " must be closer to the net than " ++ show b]

    checkLeft a b
      | skip a b = []
      | leftOf (spotOf a spots) (spotOf b spots) = []
      | otherwise = [show a ++ " must be left of " ++ show b]

isLegal :: Bool -> [(Zone, Spot)] -> Bool
isLegal serving spots = null (problems serving spots)

-- Try it: rotateTimes 6 lineup == lineup   gives True
