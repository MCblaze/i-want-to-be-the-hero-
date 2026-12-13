# Level 1 research: what current platformers do (2026-12-13)

Method: web searches (standard mode) plus the repo's own references (`game-designer` skill, `docs/SUNLEAF-12-ROOM-CANDIDATE-PLAN.md`, `docs/PLAYTEST-2026-09-16.md`). Sources are mostly reviews, blogs and secondary summaries, not postmortems, so every rule below is a HEURISTIC to test, not a proven fact. Nothing useful was found for Prince of Persia: The Lost Crown, Pizza Tower, Blasphemous 2 or Sonic Mania: UNVERIFIED, no claims are made from them.

## Rules adopted (each tied to a source)
| # | Rule | Source (type) | How Level 1 uses it |
|---|---|---|---|
| R1 | Teach a move in a safe, low-risk spot, then practice, then ask for a small twist | Celeste lessons: https://primedpixel.github.io/posts/lessons-ive-learnt-from-celestes-level-design/ (blog); general guide https://medium.com/swlh/how-to-design-breathtaking-2d-platformer-levels-e8a261cdac93 | Every new element has a safe teach room, a practice room, then a combined room |
| R2 | Optional collectibles are where new moves get tested, in low-risk contexts | same Celeste lessons (blog, secondary) | Secret rooms use the zone's new element, with a safe floor below |
| R3 | Each death should teach one clear rule; respawn fast | same (blog) | Checkpoint before every spike in difficulty; no instant-kill surprises without a tell |
| R4 | Very long gaps between checkpoints hurt pacing; sparse checkpoints are the main complaint of Silksong reviewers, Hollow Knight is more generous | Game Informer https://www.gameinformer.com/review/hollow-knight-silksong/punishing-grandeur and TechRadar https://www.techradar.com/gaming/hollow-knight-silksong-review (reviews; reviewers disagree, Beebom says the opposite) | A checkpoint about every 2 rooms (about 60-90 s), always before a set piece and the boss |
| R5 | Design a space around a concept (a ruined tower, a lake on the left) before placing platforms | Team Cherry interview via GamesRadar https://www.gamesradar.com/games/action/team-cherry-explains-the-silksong-development-process-that-was-so-fun-devs-just-couldnt-stop-if-youre-trying-to-build-a-mario-level-you-might-take-an-empty-space-and-think-oh-should-there-be-a-few-platforms-here (interview summary) | Each zone gets a one-line concept first (see LEVEL-SPEC) |
| R6 | A softer intro area was added because the opening was too hard | GamesRadar on Silksong's first area (news) | Zone 1 is deliberately gentle |
| R7 | Safe zones can be betrayed once to great effect, but it angers players | GamesRadar / Kotaku on the Hunter's March bench trap (news) | NOT used: this level never makes a checkpoint dangerous |
| R8 | Ori: clearly defined traversal, prominent interactives, many small secrets, camera hints | secondary summary of Moon Studios talks; primary UNVERIFIED | Interactive elements get a distinct colour/glow; secrets get a visible hint |
| R9 | Depth comes from layers: 4-5 background layers, 2 foreground detail layers, background fog, a brighter path | indie devlog https://theeverdream.itch.io/the-everdream/devlog/811175/2d-with-a-little-depth-as-a-treat; layered hand-placed depth in Tails of Iron https://www.gamedeveloper.com/art/-little-puppets-the-storybook-art-of-rat-tastic-action-rpg-i-tails-of-iron-i-; Silksong layers on a real Z axis https://80.lv/articles/hollow-knight-silksong-s-game-world-isn-t-actually-2d | Renderer gets 5 parallax layers, 2 foreground layers, fog and a lit path |
| R10 | A level must be completable by a perfect player without prior knowledge, and must not become repetitive | design-principles essay https://openlab.bmcc.cuny.edu/mmp-270-spring-2026/level-design-principles/?pdf=2557 (course notes) | The reachability bot proves the first; the zone table forces a new idea per zone for the second |
| R11 | One mechanic focus per level section | general guide (see R1) | Each zone introduces at most one new element |
| R12 | Difficulty comes from the level design balanced against the move set | same essay | Gaps and hazards are sized from measured numbers (see LEVEL-SPEC), not by eye |

## Known gaps in this research
- No primary developer postmortems were read; Celeste's GDC talk and Ori talks are only referenced second-hand.
- Visual references are descriptions, not images. Art direction stays with the approved concept art in `docs/concept-art/` and the Figma concept library.
- Reviewer opinion on checkpoint spacing is split (R4); the level uses a middle value and the play-test should judge it.
