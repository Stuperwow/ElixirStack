# ElixirStack

A World of Warcraft Forever addon that tells you which flasks and elixirs stack with each other.

## Forever's stacking rules

| Rule | Status |
|---|---|
| One flask at a time (lasts through death) | Confirmed |
| Flasks **stack with elixirs**, unlike classic | Confirmed |
| No Battle/Guardian elixir slots | Confirmed |
| Elixirs for **different** stats stack | Confirmed |
| Two elixirs for the **same** stat (e.g. Mongoose + Greater Agility): only one counts | Expected (classic rule, not yet confirmed in Forever) |
| Winterfall Firewater and Distilled Firewater are the same buff | Confirmed |

## It learns from your game

ElixirStack watches your buffs. If drinking one elixir knocks another off, or two are active at once, it remembers. From then on it uses what it saw in **your** game instead of the expected rule, marked **(seen in your game)**. It also works out buff names that don't match the item name. Over time this settles the open question of whether same-stat elixirs stack.

## Usage

- **Tooltips**: hover any flask or elixir to see what it stacks with and what it doesn't. Long lists show the first 6; **hold Shift** to see them all. If it would knock off something you have active, it says so in red.
- **`/stack`** opens the planner:
  - Tick flasks and elixirs to see whether that combo works. Green means everything stacks; red lists each conflict and why.
  - **Use my buffs** fills in what you have active right now.
  - **Only my bags** shows just the ones you're carrying, with counts.
- **`/stack <item> + <item>`** checks two from chat, e.g. `/stack Elixir of the Mongoose + Elixir of Greater Agility`.

## Commands

| Command | What it does |
|---|---|
| `/stack` | Open the planner |
| `/stack <item> + <item>` | Check two items |
| `/stack learned` | List the conflicts learned from your buffs |
| `/stack forget` | Forget everything learned |
| `/stack tooltip` | Turn the tooltip lines on or off |

## Install

Copy the `ElixirStack` folder into `World of Warcraft\_forever_\Interface\AddOns\`, then fully restart the game.
