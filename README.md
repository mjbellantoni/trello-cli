# Trello CLI

A command-line interface for managing Trello cards, labels, checklists, comments, and attachments.

## Installation

Add to your Gemfile:

```ruby
gem "trello-cli", path: "../trello-cli"
```

Then run:

```bash
bundle install
bundle binstubs trello-cli
```

## Configuration

Configuration is loaded from environment variables, with optional file-based defaults. Environment variables always take precedence.

```bash
export TRELLO_API_KEY="your_api_key"
export TRELLO_TOKEN="your_token"
export TRELLO_DEFAULT_BOARD_ID="your_board_id"
export TRELLO_DEFAULT_LIST="Inbox"
```

Alternatively, create a `.trello.yml` file in your project directory or home directory (`~/.trello.yml`). The local file takes precedence over the home file. Keys in the file are ENV var names:

```yaml
TRELLO_DEFAULT_BOARD_ID: "YOUR_BOARD_ID"
TRELLO_DEFAULT_LIST: "Inbox"
TRELLO_API_KEY: "your_api_key"
TRELLO_TOKEN: "your_token"
```

`TRELLO_API_ROOT_URL` points the client at another server, such as a local
fake of the Trello API. It defaults to `https://api.trello.com/1`. An `http://`
root sends every request over plain HTTP.

```bash
export TRELLO_API_ROOT_URL="http://localhost:4010/1"
```

## Usage

### Cards

```bash
trello card new "Task title" -d "Description" -l "List Name" -L label1 label2
trello card show #123
trello card move #123 "Done"
trello card move #123 "Done" -p top   # place at top (top, bottom, or a number)
trello card move #123 "Done" -a #456  # place directly after card #456
trello card update #123 -d "New description"
trello card update #123 -t "New title"
```

`card show` reports the card's current list and assigned members, so a
`card move` or `card assign` can be verified without going to the API.

`card show REF --json` prints the card as one JSON object, the same object
`list cards --json` prints for it. The object carries the card's `number`,
which the text leaves out. It reads an archived card too, which no
`list cards` read includes. Comments are left out of the JSON.

### Placing a card after another

`--after` (`-a`) puts the card directly below a card already in the target
list, so a card can land mid-list in one call. It takes any card reference,
and it works on `card new`, `card move`, and the `bug` / `feature` / `chore`
commands:

```bash
trello card new "Ship the export fix" -l "By Aug 30" --after #456
trello card move #123 "By Aug 30" --after https://trello.com/c/abc123
trello bug new "Export times out" --after #456 \
  --steps "Open Reports" --expected "A CSV downloads" --actual "It 504s" \
  --realized-harm "Four exports in November, 20 minutes lost each time"
```

The CLI reads the target list, puts the card halfway between the named card
and the one below it, and reports where it landed — `Placed after #456`. When
the named card is last in the list, the new card goes to the bottom.

`--after` and `--position` are mutually exclusive. The command exits non-zero
and changes nothing when both are given, when the named card is in a different
list, or when it names the card being moved.

### Due dates

`card new`, `card update` and the `bug` / `feature` / `chore` commands all take
`--due` (`-D`):

```bash
trello card new "Ship the release" --due 2026-09-15
trello card new "Ship the release" --due 2026-09-15T17:00
trello card new "Ship the release" --due tomorrow
trello card update #123 --due +3d
trello card update #123 --due none            # clear the due date
trello card update #123 --due-complete        # check it off
trello card update #123 --no-due-complete     # uncheck it
```

Accepted forms are `YYYY-MM-DD`, `YYYY-MM-DDTHH:MM` (with optional seconds and
an optional `Z` or `±HH:MM` offset), `today`, `tomorrow`, `+Nd`, `+Nw`, and
`none`. A form without a time lands at noon local time, which is where Trello's
own date picker puts it. Anything else is rejected before the card is touched.

`card show` prints the due date in local time, marked `(overdue)` when it has
passed and `(complete)` once it is checked off.

### Assigning members

```bash
trello card assign #123 collinstewart12   # username
trello card assign #123 "Collin Stewart"  # full name
trello card assign #123 CS                # initials
trello card assign #123 collin            # unambiguous prefix
trello card unassign #123 collin
```

A member is matched case-insensitively by username, then full name, then
initials. Username wins because Trello guarantees it is unique. Every exact
match is tried before any prefix match, so someone whose whole name is another
member's prefix is never shadowed.

If nothing matches, the error lists the board's members. If a prefix names two
people, the command refuses and lists the candidates rather than picking one.

Both commands are idempotent — assigning someone already on the card, or
unassigning someone who is not, succeeds rather than failing.

### Filing cards by kind

Each command applies its label, assembles the standard headings, and puts the
card at the top of your default list — or wherever `--position` or `--after`
says. Required fields are required: the command
exits non-zero and creates nothing if one is missing or if the description is
over the word cap.

```bash
trello bug new "Export times out on large ranges" \
  --steps "Open Reports" "Pick a 90-day range" "Click Export" \
  --expected "A CSV downloads" \
  --actual "The spinner hangs and returns a 504" \
  --realized-harm "Four exports in November, 20 minutes lost each time"

trello feature new "Let reviewers filter the queue by assignee" \
  --what "A filter control on the review queue" \
  --why "Reviewers cannot find their own work on a shared board" \
  --done-when "Given a shared queue" "When I filter by my name" "Then only my cards remain"

trello chore new "Drop the unused legacy_sessions table" \
  --what "Remove the table and its model" \
  --why-now "It blocks the session-store migration next sprint" \
  --done-when "The table is gone and no code references it"
```

List-valued flags — `--steps`, `--done-when`, `--label` — accept either form:
several values after one flag, or the flag repeated. Both build the same list.

```bash
trello chore new "Drop the unused legacy_sessions table" \
  --what "Remove the table and its model" \
  --why-now "It blocks the session-store migration next sprint" \
  --done-when "The table is gone" --done-when "No code references it"
```

Word caps are 275 words for a bug and 150 for a feature or chore, counted across
the whole assembled description including headings. Over the cap, the card is
either more than one card — split it — or the detail belongs in an attachment.

There is no `--force`. To change a limit, set it in `.trello.yml`:

```yaml
TRELLO_BUG_WORD_CAP: 120
TRELLO_FEATURE_WORD_CAP: 90
TRELLO_CHORE_WORD_CAP: 90
TRELLO_BUG_LABEL: "bug"
```

### Labels

```bash
trello label list
trello label new "bug" --color red
trello label rename "bug" "defect"
trello label delete "defect"
```

Deleting a label that is still on cards is refused. Set
`TRELLO_ALLOW_LABEL_DELETE_IN_USE=true` to permit it.

### Lists

```bash
trello list all                           # one list name per line
trello list all --count                   # append each list's open card count
trello list all --format id-name          # id, name, or id-name
trello list all --format id-name --count

trello list cards "Doing"
trello list cards "Doing" --format id
trello list cards "Doing" --format name
trello list cards "Doing" --format id-name
trello list cards "Doing" --with-label "Bug"
trello list cards "Doing" --without-label "Bug"
trello list cards "Doing" --with-label "Bug" --format id
trello list cards --all                   # every card on the board, list by list
```

#### Reading many cards at once

`--json` prints each card's details as one JSON array, so a script can read a
whole list, or with `--all` the whole board, in two requests rather than one
`card show` per card:

```bash
trello list cards "Doing" --json
trello list cards --all --json
trello list cards --all --json --with-label "Bug"
trello list cards --all --json | jq -r '.[] | select(.due != null) | "#\(.number) \(.due)"'
```

Every card has every key, with `null`, `false`, `""` or `[]` when it has no
value:

```json
[{"number": 42, "name": "Fix login", "list": "Doing",
  "url": "https://trello.com/c/abc123",
  "due": "2026-11-10T17:00:00.000Z", "due_complete": false,
  "labels": ["Bug"], "members": ["Matthew B"],
  "description": "Steps to reproduce…",
  "checklists": [{"name": "Steps", "items": [{"name": "Reproduce", "complete": true}]}],
  "attachments": [{"name": "log.txt", "url": "https://…"}]}]
```

Cards come in board order: lists left to right, then top to bottom. Archived
cards are not included. `due` is UTC. Comments are left out, because Trello cannot include them in a many-card
read. Use `card show REF` for a card's comments. `--json` cannot be combined
with `--format`.

### Attachments

```bash
trello attach list #123
trello attach upload #123 ./file.pdf
trello attach get #123 file.pdf -o ./downloads/
trello attach remove #123 file.pdf
```

`get` and `remove` take an attachment's name or the ID that `attach list`
shows. Removing an attachment deletes it from Trello permanently. When a card
holds more than one attachment with the same name, `get` and `remove` refuse to
guess and list the matching IDs — pass one of those instead of the name.

### Comments

```bash
trello comment list #123
trello comment add #123 "Comment text"
```

### Checklists

```bash
trello checklist add #123 "My Checklist"
trello checklist remove #123 "My Checklist"
trello checklist rename #123 "Old Name" "New Name"

trello checklist item-add #123 "My Checklist" "Task item"
trello checklist item-check #123 "My Checklist" 1
trello checklist item-uncheck #123 "My Checklist" 1
trello checklist item-edit #123 "My Checklist" 1 "Updated text"
trello checklist item-remove #123 "My Checklist" 1
```

## Card References

Cards can be referenced by:
- Card number: `#123` or `123`
- Short link: `abc123`
- Full URL: `https://trello.com/c/abc123/card-name`

## License

MIT
