# Maintainer notes

## Out of office (holidays)

While the office is closed, every page shows a "Le cabinet est fermé du … au …"
strip at the top, and the online booking buttons are greyed out with
"La prise de rendez-vous en ligne est à nouveau possible à partir du …".

**Set the dates**

1. GitHub → this repository → **Settings → Secrets and variables → Actions → Variables**
2. Variable **`OUT_OF_OFFICE`** → edit ✏️ (or **New repository variable** the first time)
3. One period per line, first and last closed day (both included, French time):

   ```
   2026-12-24 2027-01-04
   2027-08-02 2027-08-20
   ```

Past periods can stay or be dropped. Empty or deleted variable = nothing shown.

**When it takes effect**

The site rebuilds every night just after midnight (French time), so the strip
appears on the first closed day and disappears on the reopening day.

Changed the dates for **today**, or forgot to set them? Rebuild now:
**Actions → Build and deploy site → Run workflow → Run workflow**.
The site updates within a few minutes.

**If the nightly rebuild stops**

GitHub pauses scheduled runs after 60 days without any change to the repository,
and sends an e-mail first. To restart it: **Actions → Build and deploy site →
Enable workflow**.
