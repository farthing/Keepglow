# Publishing on CurseForge

Keepnet's and Keepbag's `PUBLISHING.md` (https://github.com/farthing/Keepnet, https://github.com/farthing/Keepbag)
have the site's quirks and how its forms are filled in. Only what is Keepglow's own is written here.

## Comments switched on (2027-01-03)

The owner, after a comment of their own on another addon's page got that addon's fault found: "maybe turn on comments in
curseforge for all addons", and "go ahead please" once told that it reverses the GitHub-only rule.

- **"Allow Comments" is ticked** (General tab) on all four projects: Keepnet, Keepbag, KeepBug and Keepglow. Read back
  after a reload; "Unlisted project" is unticked on each.
- **Description:** one paragraph added under "Found a problem? Got an idea?": "Comments are open on this page as well, for questions and feedback. Bugs are better as a GitHub issue, so they don't get lost." Typed into the editor
  by hand (a click at the end of the paragraph, End, Enter, then the text): Save was enabled at once, "Changes saved
  successfully", read back after a reload. `media/curseforge-description.html` has the same line.
- Bugs still go to GitHub issues. A new comment shows under the bell in the authors console. The public pages stood behind
  Cloudflare's "verify you are human" check that day, which the automated browser can't pass: the owner does that.
- **Learned about the site:** the browser window changed size between two rounds of clicks, and clicks by position then
  landed on "Unlisted project" instead of "Allow Comments". Nothing was saved (the Save click missed as well). Click a
  tick box from a fresh picture or by its ref, and look at the form before Save.

## 0.5.1 (2026-12-30)

The owner: "push it all up please". GitHub (main, tag v0.5.1) and CurseForge: "Keepglow 0.5.1", release, 1.60.1 only, published
automatically once approved. 0.5.0 had been approved by then. **Next: `release.py --notes --since 0.5.1`.**

- **Bartender4 as a required dependency was NOT on 0.5.0** when looked at, whatever is written below, so the form had nothing to copy.
  Added to 0.5.1 on its edit page after the upload, saved, and read back after a reload. **Check the relations before every submit.**

## 0.5.0, the first version (2026-12-26)

The owner: "push keepglow as a standalone to curse. keepui needs more work", then "yes make the git public, issues go
to the same place as all others".

- **Checked first:** every tracked file and all commits for the email, home network addresses, Windows paths and
  character, realm and guild names: nothing found. Commits carry the no-reply identity.
- **GitHub:** https://github.com/farthing/Keepglow, PUBLIC, with its whole history (8 commits then) and tags.
- **CurseForge project 1904463**, slug `keepglow` (https://www.curseforge.com/wow/addons/keepglow, not visible to
  others until a moderator approves it): logo `media/logo.png`, main category Action Bars plus Buffs & Debuffs,
  comments OFF (on since 2027-01-03), MIT, distribution to third-party apps allowed (as Keepnet).
- **Summary:** "Lights up your Bartender4 buttons when an ability is ready, a proc is up or your stacks are full, with
  timer rings around them."
- **Description** from `media/curseforge-description.html`: the editor's text matched the file's by checksum (3196
  characters without tags and spaces). The wording is mine, not read by the owner before it went up.
- **First file "Keepglow 0.5.0"** (`dist/Keepglow-0.5.0.zip`, 15 files, 60 KB): release, WoW Forever 1.60.1,
  published automatically once approved, **Bartender4 (13501) as a required dependency**, changelog from
  `media/curseforge-changelog.html`. "File uploaded successfully", one copy in the list.
  **Next: `release.py --notes --since 0.5.0`.**
- **Source tab:** GitHub, `farthing/Keepglow`, saved.
- **Issues:** external, https://github.com/farthing/Keepglow/issues, NOT SET YET. The legacy page
  (`legacy.curseforge.com/wow/addons/keepglow/settings/issues`) answered "Forbidden" three times in the first minutes, while
  Keepbag's opened; the new site's Issues tab can't be used before approval. The project is approved (the public page opens, 2027-01-01) but has no Issues tab yet: still to be set, by the owner. The description links the issues page meanwhile.
- `## X-Curse-Project-ID: 1904463` went into the TOC after 0.5.0 was built, so the first zip lacks it.
- **Not tried in the game when it went up:** every other class's procs (the description and changelog say so). (0.5.0 on Bartender4's own buttons was seen the same
  day, on a mage: the test button lit them all and they went dark again.)
- **Gallery** (2026-12-26, the owner lit the bars "for the screenshot"): `media/screens` 01 to 03, all featured: the glow close
  up (a crop at three times the size), the options, all the bars. Cut from captures of the game's own window with nothing but
  the buttons and Keepglow's window in them (no names, chat or version numbers). "Test on my bars" starts with a white flash:
  take the picture two seconds or more after pressing it.

- **2026-12-27: "Also by me"** on the CurseForge page and in the README also names KeepBug now. Read back after a reload.

### New about the site

- Text left in the game version box's filter (after ticking 1.60.1) and then Add File: nothing was uploaded and no
  message was seen. With the filter cleared (Backspace) it went up at once. Look for the green message, then the list.
- The site also lists 1.60.2 for Forever; the TOC says 1.60.1 (16001), so only that was ticked.
