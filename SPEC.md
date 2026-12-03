# Kinder Poker — v1 specification

Kinder Poker is an offline, single-human trick-taking game for Godot. It shares no betting, chips, or hand rankings with poker. All game text is in English. This spec records the rules and proposed v1 presentation.

## Match setup and round schedule

- Use a fresh shuffle of one standard 52-card deck (no jokers) each round. The human chooses 2–4 opponents from a roster of eight, for 3–5 players total.
- Pick the first dealer uniformly at random. Rotate to the player on the dealer's left each subsequent round. Deal one card at a time around the table, starting left of the dealer.
- There are 28 rounds. Misère rounds are excluded.

| Rounds | Mode | Cards per player | Scoring factor on ±10 only |
| --- | --- | --- | --- |
| 1–9 | Regular | 1 through 9 | ×1 |
| 10–11 | Regular | 9 | ×1 |
| 12–19 | Regular | 8 down to 1 | ×1 |
| 20–22 | Dark | 9 | ×2 |
| 23–25 | No Trump | 9 | ×2 |
| 26–28 | Gold | 9 | ×5 |

- After dealing, turn up the next card and display it face-up, partly under the unused stock. Its suit is trump unless it is 7♠, in which case there is no trump. The stock and indicator are not played. In rounds 23–25, no card is turned up and there is no trump.
- Bidding starts left of the dealer and ends with the dealer. Each bid is an integer from zero to the hand size. Only the dealer is barred from bidding a value that would make the sum of all bids exactly equal the number of tricks in the round.
- In a Dark round, nobody can see their own hand before all bids are locked, including bots. Everyone can see the trump indicator during bidding. After bidding, each player sees only their own hand.

## Trick play

- The player left of the dealer leads the first trick. One card per player, proceeding around the table. The trick winner collects the cards face down and leads the next trick.
- Ordinary legal play: follow the led suit if possible; otherwise play a trump if possible; otherwise play any card. The ordinary rules do not require beating a card already played. A normal trick goes to the highest trump played, or otherwise the highest card of the led suit. Ordinary ranks are 2 < 3 < 4 < 5 < 6 < 7 < 8 < 9 < 10 < J < Q < K < A.
- **7♠ legality:** Before selecting a mode, determine whether 7♠ is legal under the ordinary card-selection rules as a printed spade. It cannot bypass the obligation to follow or trump. If it is legal, the player may choose either **Win** or **Discard**. For example, when spades are led and a player holds 7♠ and 9♠, both modes are available for 7♠.
- **Win:** 7♠ always takes the trick, including without trump. When it leads, each following player must play their highest available trump, or any card if they have no trump or the round has no trump. When 7♠ is played after the lead, it does not change the obligations of subsequent players.
- **Discard:** Treat it as a spade ranked below the real 2♠. It can never take the trick. If it leads, the ordinary play obligations use spades as the led suit. For winner selection, if no opponent plays a spade and no trump settles the trick, use the suit of the first card played after 7♠ and choose the highest card of that suit. This fallback does not change which cards players are allowed to play. If spades are trump, the discarded 7♠ still cannot win.

## Round and match scoring

Let `bid` be the player's bid, `won` their tricks taken, and `factor` the round's scoring factor.

| Condition | Round points | Regular example |
| --- | --- | --- |
| `won < bid` | `−10 × (bid − won) × factor`; no credit for tricks won | Bid 3, won 2 → −10 |
| `won = bid > 0` | `+10 × won × factor` | Bid 3, won 3 → +30 |
| `won = bid = 0` | `+5`, never multiplied | Bid 0, won 0 → +5 |
| `won > bid` | `+1 per trick actually won`, not per excess trick; never multiplied | Bid 3, won 5 → +5; bid 0, won 2 → +2 |

- Match score is the sum of all round scores. Highest match score wins. Default: tied leaders share the win.
- Persistent Stats accumulate points by stable player identity across completed matches only. Recording the same completion twice must not double-count it.

## Table and presentation

- Launch full-screen by default. Keep the table legible with five seats and nine cards in the human's hand.
- Card-room direction: deep teal felt, warm ivory, brass accents. No casino presentation. Show the current round, the dealer, the turn, the revealed trump when applicable, and tricks won against each player's bid. Show which human cards are legal without revealing other hands.
- Live **Scorecard**: one row per round, with **Bid** and **Points** grouped under each player and a running **Total**. Visually distinguish the round modes. The supplied table illustrates layout, not numerical scoring.
- **Stats** is separate from the current match and shows cumulative points, matches played, and wins (including shared first places). **Continue Game** resumes the same deal at the beginning of the saved round. Autosave at match start and after each finished round. Starting a new match asks before replacing an active checkpoint; replacing or abandoning a match does not affect Stats.
- Original card back: **Twin Spades**, width:height **5:7**. Two outward-facing ivory spades reflected around a brass diamond on a midnight-teal field, with a double border and rotated corner ornaments. It must look identical when rotated 180° and have no lettering. Prefer a vector master.

## Opponents

Give each persona a stable identity and a distinct legal decision policy, without access to hidden cards:

| Persona | Behaviour |
| --- | --- |
| The Expert | Tracks public cards and adjusts play to land on the bid. |
| The Gambler | Bids high on uncertain winners and commits early to contested tricks. |
| The Conservative | Bids only on likely winners and avoids marginal takes. |
| The Trickster | Steers surplus tricks toward opponents who have already met their bids. |
| The Collector | Takes control early and tries to secure the bid before the endgame. |
| The Closer | Preserves strong cards to control late tricks. |
| The Improviser | Reassesses its plan as suits and other players' intentions become clearer. |
| The Tipsy Ace | Usually plays strongly but occasionally wastes a strong card on a legal move. |

## Verification gates

1. **Rules engine:** deterministic tests for all five scoring examples and multiplier exemptions, the full schedule, bidding order and dealer restriction, turn order, trump reveal (including a turned 7♠), Dark-round visibility, ordinary trick resolution, both 7♠ modes and their led-trick cases. Run complete seeded matches for every supported table size and assert all 52 cards are conserved, every trick has exactly one winner, and the match ends at round 28.
2. **Playable table:** verify full-screen launch and layout at different aspect ratios, opponent selection, bids, disabled illegal cards, both 7♠ actions, and live Scorecard updates. Render and inspect the card back both at full size and as part of a hand.
3. **Bots and persistence:** check persona differences in repeatable scenarios, that unseen card changes cannot affect an otherwise identical bot decision, and that saving, resuming, replaying completion, and abandoning a match handle cumulative statistics correctly.
