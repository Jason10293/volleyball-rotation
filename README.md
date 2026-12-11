# Volleyball rotation checker

Drag six players around a court in your browser and see, live, whether the
formation is legal at the moment of serve. The rules live in one small,
beginner-style Haskell module (`src/Rotation.hs`). A Scotty server runs that
module for every rotate and every check, and the page only draws the results.

```
volleyball-rotation/
  volleyball-rotation.cabal
  src/Rotation.hs        -- the rules: zones, rotation, overlap
  app/Main.hs            -- Scotty server + JSON conversion
  static/index.html      -- the court (vanilla HTML/CSS/JS, no build step)
  test/Spec.hs           -- hspec + hspec-wai tests
```

## Install

You need GHC 9.6 or newer and cabal. The easiest way to get them is
[ghcup](https://www.haskell.org/ghcup/):

```sh
curl --proto '=https' --tlsv1.2 -sSf https://get-ghcup.haskell.org | sh
# open a new terminal (or: source ~/.ghcup/env), then check:
ghc --version
cabal --version
```

Then fetch the package list once:

```sh
cabal update
```

## Run

From the project root (the server reads `static/index.html` and
`src/Rotation.hs` relative to the current folder):

```sh
cabal run
```

Open <http://localhost:3000>. Set `PORT=8080 cabal run` to use a different port.
The first build downloads and compiles Scotty and aeson, which takes a few
minutes. Later builds take seconds.

## Test

```sh
cabal test
```

This covers the rules (rotation, the default spots, the "Illegal stack"
preset, the server exemption and ties) and the HTTP API (via hspec-wai).

## API

Zones are the strings `"Z1"` to `"Z6"`. Bad JSON, an unknown zone, or a
`spots` list that doesn't have each zone exactly once returns
`400 {"error": "..."}`.

| Route | Body | Answer |
|---|---|---|
| `POST /api/rotate` | `{"players":[["S","Z1"],...],"times":1}` | `{"players":[["S","Z6"],...]}`. `times` can be negative (it uses `times mod 6`) and defaults to 1. |
| `POST /api/check` | `{"serving":false,"spots":[{"zone":"Z1","across":7.5,"fromNet":6.2},...]}` | `{"legal":true,"messages":[],"problems":[]}`. `messages` is exactly what `problems` returns. Each entry in `problems` is `{"kind":"front"\|"left","a":"Z4","b":"Z3","message":"..."}`. |
| `GET /api/source` | | the text of `src/Rotation.hs` |
| `GET /` | | the page |

Try it with curl:

```sh
curl -s localhost:3000/api/rotate -d '{"players":[["S","Z1"],["OH1","Z2"]],"times":1}'
curl -s localhost:3000/api/rotate -d '{"players":[["S","Z9"]]}'   # 400
```

## A tour of `Rotation.hs` (for Haskell beginners)

The module starts by defining a new type, `Zone`, with exactly six values,
`Z1` to `Z6`. `deriving (Show, Eq)` lets us print zones and compare them with
`==`. A `Player` is just a pair, `(String, Zone)`, and a lineup is a list of
those pairs. Rotation is spelled out one zone at a time in `nextZone` (one
equation per zone, picked by pattern matching). `rotatePlayer` applies it to
one player, `rotate` applies it to every player with `map`, and `rotateTimes`
calls itself with `n - 1` until it reaches the `0` case, which is plain
recursion. For overlap, a `Spot` is a pair of numbers (metres across, metres
from the net). `spotOf` uses `lookup` to find a zone's spot, and
`closerToNet` / `leftOf` compare one coordinate each. `problems` checks the
seven pairs that matter and joins the results with `++`. Each helper in its
`where` block uses guards (`| condition = result`) to return either `[]`
(fine) or a one-message list (a fault). It skips any pair that includes Z1
when we're serving. Because `<` is strict, a tie counts as a fault.
`isLegal` is then just "is that list empty?" (`null`).

## Not covered

Libero substitutions, the serve-order fault, real foot-position judging,
multiple teams, persistence and auth.
