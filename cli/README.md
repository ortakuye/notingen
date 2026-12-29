# NOTINGEN portable CLI

Python 3 stdlib client for hub notes. Use this when a terminal agent cannot build the Rust binary.

```bash
export NOTINGEN_URL=https://notingen.com
export NOTINGEN_TOKEN=YOUR_NOTINGEN_TOKEN

python3 cli/notingen status
python3 cli/notingen notes list
python3 cli/notingen notes search Fikri
python3 cli/notingen notes read 123
python3 cli/notingen notes add --title "Fikir" --body "Ilk taslak #Fikri"
python3 cli/notingen notes tag 123 "Fikri,SAP"
python3 cli/notingen hashtags
python3 cli/notingen nutrition --activity futbol
python3 cli/notingen nutrition check water --activity futbol
python3 cli/notingen nutrition note --note "Suyumu ictim" --activity futbol
python3 cli/notingen coach roster
python3 cli/notingen coach members
python3 cli/notingen coach add --name "Ali" --jersey 10
python3 cli/notingen coach homework --title "Gunde 5 dk sol ayak duvar pasi"
python3 cli/notingen coach progress
python3 cli/notingen submissions list --activity futbol
python3 cli/notingen submissions review 12 --decision approved --stars 3 --role ai --feedback "Hareket tamam"
```

Rust CLI: `docs/CLI.md`. Skill: `skills/notingen/SKILL.md`.
