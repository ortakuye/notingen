# Gelişim Yolu

Optional skill / mastery engine inside NOTINGEN. Default off under Ben → Modüller → Gelişim Yolu / Futbol. When on, Futbol and Fitness appear in the main menu for 1-tap open (`/admin/notingen/gelisim?pack=`).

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

## Privacy
Videos are visible only to the athlete and the chosen reviewer. League shows counts and points only. Guests never become admin through this module.
