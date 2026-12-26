# Gelişim Yolu

Optional skill / mastery engine inside NOTINGEN. Default off under Ben → Modüller → Gelişim Yolu / Futbol.

## Why packs
Core logic does not know football. A pack supplies profile fields, history fields, environments, skill axes, idols, lesson cards and units. Chess can later use ELO and Masa başı without rewriting the engine.

## Note simplicity
Every action should feel like taking a note:
- one-line training note
- photo or short video attach
- tap a saved move note for diagram and YouTube

Master data and logs are private hub notes tagged `gelisim`. The Notes home list hides them so the default chrome stays clean.

## Football MVP
- Profile with timestamped height / weight / weekly hours
- Idol cards and anonymous Idol League
- Environment + duration session generator
- 28 move cards with local illustrated diagrams, steps, YouTube preview and fallback
- 5 unit hero covers and a path progress bar, served from `priv/static/images/gelisim/futbol/`
- Duolingo-like path: 5 units, Bronz / Gümüş / Altın
- Parent / coach review of private attempt videos
- Nutrition catalogs are keyed by `activity_slug`. Futbol is the first pack; fitness and satranc catalogs use the same engine
- 1-tap `Beslenme` chip, youth-safe tip cards, path hint, daily checks, short tagged note
- Agents read the same tips and daily check via MCP `skill_path_nutrition`, REST `/api/skill_path/nutrition?activity=futbol`, and `cli/notingen nutrition --activity futbol`

## Nutrition safety
Advice uses real food, water, sleep, growth, and energy. No calorie counts, diet language, supplements, or body judgment.

## Privacy
Videos are visible only to the athlete and the chosen reviewer. League shows counts and points only. Guests never become admin through this module.
