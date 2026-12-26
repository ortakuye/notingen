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
- Nutrition catalogs are keyed by `activity_slug`. Futbol is the first pack; fitness and satranc catalogs use the same engine
- 1-tap `Beslenme` chip, youth-safe tip cards, path hint, daily checks, short tagged note
- Agents read the same tips and daily check via MCP `skill_path_nutrition`, REST `/api/skill_path/nutrition?activity=futbol`, and `cli/notingen nutrition --activity futbol`
- Phone upload or YouTube link on every drill card, then review
- Same submission flow for Fitness and later packs (`activity_slug`)
- Reviewer role is one tap: Antrenör, Veli, Öğretmen, Kaptan, Arkadaş, AI
- Approval badge examples: Antrenör Onaylı, Veli Onaylı, AI Onaylı

## Nutrition safety
Advice uses real food, water, sleep, growth, and energy. No calorie counts, diet language, supplements, or body judgment.

## Group notebook
When Gelişim Yolu is on, the Futbol screen has a one-tap **Antrenör** notebook. The same tables serve any `activity_slug` (`futbol` default, also `fitness`, `yoga`, `satranc`). Actions stay note-simple: one-line member add, paste a list, give homework to the group, tap Tamamladı / Bekliyor / Zorlandı.

Roles are labels, not a heavy permission system: `antrenor`, `veli`, `ogretmen`, `kaptan`, `arkadas`, `oyuncu`. A short invite code opens `/c/:code` and joins with a name plus role, using the existing guest session.

Owner files: `lib/e_any_panel/coach.ex`, UI `/admin/notingen/gelisim/antrenor`.

## Submissions and review
Table: `activity_submissions`. Public keys: `activity_slug`, `track_slug`, `drill_id`.
Statuses: `pending`, `ai_requested`, `approved`, `retry_needed`.
Media: `upload_video`, `upload_photo`, `youtube_url`.
REST: `/api/activity/submissions`. MCP: `activity_submission_list`, `activity_submission_review`.
AI does not need a paid API key. The app marks `ai_requested`; an external agent reviews.

## Privacy
Videos are visible only to the athlete and the chosen reviewer. League shows counts and points only. Guests never become admin through this module. Group member names stay in the owner's workspace.
