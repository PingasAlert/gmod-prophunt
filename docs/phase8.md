# Phase 8 — Language support

## For players

Open **F1** and use the language dropdown next to the server name. You can also select a language on the welcome screen before joining a team. **Follow GMod** uses the game's current language. Selecting a language affects only Prop Hunt on this computer. Your friends can use different languages on the same server.

Prop Hunt includes all 32 Garry's Mod languages plus Arabic and Hindi. Each of the 34 catalogs contains 1,506 phrases in 14 files. You can also use `ph_language ar`, `ph_language hi` or any code below in the client console. Use `ph_language auto` to follow GMod again.

| Language | Code | Language | Code |
| --- | --- | --- | --- |
| Arabic | `ar` | Hindi | `hi` |
| Bulgarian | `bg` | Japanese | `ja` |
| Chinese (Simplified) | `zh-cn` | Korean | `ko` |
| Chinese (Traditional) | `zh-tw` | Lithuanian | `lt` |
| Croatian | `hr` | Norwegian | `no` |
| Czech | `cs` | Pirate English | `en-pt` |
| Danish | `da` | Polish | `pl` |
| Dutch | `nl` | Portuguese (Brazil) | `pt-br` |
| English | `en` | Portuguese (Portugal) | `pt-pt` |
| Estonian | `et` | Russian | `ru` |
| Finnish | `fi` | Slovak | `sk` |
| French | `fr` | Spanish (Spain) | `es-es` |
| German | `de` | Swedish | `sv-se` |
| Greek | `el` | Thai | `th` |
| Hebrew | `he` | Turkish | `tr` |
| Hungarian | `hu` | Ukrainian | `uk` |
| Italian | `it` | Vietnamese | `vi` |

The welcome screen, F1, HUD and scoreboard follow the last selection. F1 returns to the guide from public tabs. Open admin forms keep pending requests and unsaved edits. Finish those edits and reopen F1 to refresh the form labels. Reopen other standalone windows if they were already open. An unavailable phrase falls back to English.

The translated interface includes F1 and its admin pages, F2, the scoreboard, round HUD, spectating, map voting, the Prop Selector, taunt and spray menus, the Points Shop and Roll the Dice. All 413 built-in model descriptions and 39 shared fallback lines have translations. The selector compares the original text before replacing it so server-written descriptions survive.

Player names, chat tags, server rules written by the host, custom content and recorded audio keep their original wording. The admin lists retain catalog identifiers, filenames and source names so hosts can match them to configuration files. Console commands, ConVars and developer diagnostics stay in English.

## For hosts and contributors

The expansion added 26 catalogs in four batches.

| Batch | GMod codes |
| --- | --- |
| 1 | `pl`, `it`, `nl`, `tr`, `uk` |
| 2 | `en-pt`, `pt-pt`, `cs`, `sk`, `hu`, `hr` |
| 3 | `da`, `sv-se`, `no`, `fi`, `et`, `lt`, `bg` |
| 4 | `ja`, `ko`, `zh-cn`, `zh-tw`, `th`, `vi`, `el`, `he` |

Write Arabic, Hebrew and Hindi in normal reading order. The client joins Arabic letters, arranges right-to-left lines and positions Hindi's short i vowel sign for Derma. It keeps the original spelling for search. The Arabic display omits optional vowel marks because Source draws them separately. Leave numbered fields in the sentence where the substituted values belong.

The Hindi menus and HUD use the installed Nirmala UI font. Source draws some consonant clusters with visible viramas. Systems without this font may show missing glyphs. In Hindi, Prop Hunt displays its own messages and spray confirmations as timed HUD notices because the game's chat and notification fonts lack Hindi glyphs. These notices do not go into chat history. Player chat is unchanged.

Install the full add-on, including [resource/localization](../addons/prophunt_original/resource/localization). A loose server registers the phrase files for download. A client with no local catalog and downloads disabled uses the English copy sent with the Lua files. Keep server and client code together when updating. The new gameplay notice channel carries keys and values to the recipient.

1. Add a phrase to the appropriate English `prophunt_*.properties` file and its counterpart in every other language. Keep the first line empty. Use UTF-8 without a byte order mark and escape colons as `\:` and line breaks as `\n`.
2. Keep commands, default key bindings, paths and line breaks intact. Use the same numbered fields in each language. You may change their order. The client substitutes each argument once so a name containing `%` or `{2}` stays literal.
3. Regenerate [cl_english.lua](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_english.lua) from English after changing the source text. Track any new catalogs in Git so the Workshop builder can include them.
4. Run the checks from the repository root with Python 3.10 or later and Lua 5.4.

```powershell
py -3 -B tools/localization.py --write
py -3 -B tools/localization.py
lua tests/localization.lua
lua tests/language_picker.lua
lua tests/language_fonts.lua
py -3 -B -m unittest discover -s tests -p "test_*.py"
```

For a new language, register its code in `LANGUAGES` in [the checker](../tools/localization.py), the resource list in [the server entry point](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/init.lua) and the [language picker](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_language_picker.lua). Review search case folding and menu widths for the new script.

## In-game checks

The 34-language test package contained 631 files. All 476 localization files matched the source after extraction.

On a local dedicated server, one GMod client switched through all 34 options in F1 at 1280 × 720 and all 32 native options with **Follow GMod** selected. For each language, the client checked all 1,506 phrases, the translated guide and the width of the nine admin tabs. The widest tab row used 938 of 944 pixels.

Rapid switching could leave F1 showing the previous language. The client now reads the final selection on its next Think and rebuilds the menu when the new phrases are ready. The native switch test checked the guide and tabs on the next rendered frame. A separate stress test made 26 choices together and verified one refresh into Hindi, followed by a return to the game language.

The original six-language build passed an extraction and byte comparison of 237 files, including 84 language files. Its loopback checks covered team selection, nine F1 tabs, the content editor, scoreboard and gameplay notices. A Russian client opened the Taunt Menu and a 195-entry Prop Selector during a round with a bot. A German client without language resources used the English fallback.

For a repeatable read-only check, copy [localization_server.lua](../tests/localization_server.lua) to `garrysmod/lua/autorun` on a disposable dedicated server named `PH-Languages` at `127.0.0.3:27247`. Start Prop Hunt on `gm_construct` with downloads enabled. Join with a clean client for each language. In the client console, look for `[PH8] Verified native phrases` followed by the language code and the count from `tools/localization.py` (currently `1506`). Use a clean client without the add-on or cached files and disable resource downloads to check the fallback separately.

These checks compare text and exercise the UI. Native speakers still need to review short labels, plurals and jokes in context. In a mixed-language session, compare the same round result, a map vote and a shop or dice notice on both players' screens.
