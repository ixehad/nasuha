# English Tafsir Ibn Kathir

The app's own copy of [tafsir-ibn-kathir-english-json](https://github.com/ixehad/tafsir-ibn-kathir-english-json), version 0.9.1. The build reads this copy and never loads anything from GitHub.

**AI translated the English from the Arabic. No scholar has checked it yet.** Beside every passage the app says that AI translated it, and asks the reader to go to a mufti or alim with anything unclear.

- `NNN.json`: one file for each surah. They hold places in Saheeh International, such as `{2:275:0-48}`; the build puts in the words from `quranenc/english_saheeh.json`.
- `translation.json`: the version of Saheeh International the places were made for, with a checksum for each surah. The build stops if the text differs.
- `held-back.txt`: ayahs whose passage is not shown until a scholar has read it.
- `SHA256SUMS`: the build stops if a file does not match it. After a reviewed change, write it again: `cd content-src/ibn-kathir-en && shasum -a 256 *.json > SHA256SUMS`

To update, take the files of a new release, read the difference, then write `SHA256SUMS` again.

The English is under CC BY 4.0 and starts from "Tafsir Ibn Kathir, English by Yvette Z" (SafhaJournal, CC BY 4.0). The Arabic is from Quranpedia.net, dump version 2026-12-22. See `CREDITS.md`.
