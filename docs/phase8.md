# Phase 8 — Language support

## For players

Prop Hunt uses the language you select in Garry's Mod. You can play in French while a friend uses German on the same server. No translation service or extra account is involved.

| Language | GMod code |
| --- | --- |
| English | `en` |
| Spanish (Spain) | `es-es` |
| German | `de` |
| French | `fr` |
| Russian | `ru` |
| Portuguese (Brazil) | `pt-br` |

If an open menu still uses the previous language, finish any edits and reopen it. The HUD and scoreboard refresh after a language change. An unavailable phrase falls back to English.

The translated interface includes F1 and its admin pages, F2, the scoreboard, round HUD, spectating, map voting, the Prop Selector, taunt and spray menus, the Points Shop and Roll the Dice. All 413 built-in model descriptions and 39 shared fallback lines have translations. The selector compares the original text before replacing it so server-written descriptions survive.

Player names, chat tags, server rules written by the host, custom content and recorded audio keep their original wording. The admin lists retain catalog identifiers, filenames and source names so hosts can match them to configuration files. Console commands, ConVars and developer diagnostics stay in English.

## For hosts and contributors

Install the full add-on, including [resource/localization](../addons/prophunt_original/resource/localization). A loose server registers the phrase files for download. A client with no local catalog and downloads disabled uses the English copy sent with the Lua files. Keep server and client code together when updating. The new gameplay notice channel carries keys and values to the recipient.

1. Add a phrase to the appropriate English `prophunt_*.properties` file and its five counterparts. Keep the first line empty. Use UTF-8 without a byte order mark and escape colons as `\:` and line breaks as `\n`.
2. Use the same numbered fields in each language. You may change their order. The client substitutes each argument once so a name containing `%` or `{2}` stays literal.
3. Regenerate [cl_english.lua](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/cl_english.lua) from English after changing the source text. Track any new catalogs in Git so the Workshop builder can include them.
4. Run the checks from the repository root with Python 3.10 or later and Lua 5.4.

```powershell
py -3 -B tools/localization.py --write
py -3 -B tools/localization.py
lua tests/localization.lua
py -3 -B -m unittest discover -s tests -p "test_*.py"
```

For a new language, add its GMod code to `LANGUAGES` in [the checker](../tools/localization.py) and to the resource list in [the server entry point](../addons/prophunt_original/gamemodes/prop_hunt/gamemode/init.lua). Review search case folding and menu widths for the new script.

## In-game checks

The Phase 8 package passed an extraction and byte comparison of 237 files, including 84 language files. It uses 19 installed game sounds and contains no audio recordings. On a loopback dedicated server, fresh client sessions for all six languages matched all 1,505 phrases per language. The checks covered team selection, nine F1 tabs, the content editor, scoreboard and gameplay notices. A Russian client opened the Taunt Menu and a 195-entry Prop Selector during a round with a bot. A German client without language resources used the English fallback.

For a repeatable read-only check, copy [localization_server.lua](../tests/localization_server.lua) to `garrysmod/lua/autorun` on a disposable dedicated server named `PH-Languages` at `127.0.0.3:27247`. Start Prop Hunt on `gm_construct` with downloads enabled. Join with a clean client for each language. In the client console, look for `[PH8] Verified native phrases` followed by the language code and the count from `tools/localization.py` (currently `1506`). Use a clean client without the add-on or cached files and disable resource downloads to check the fallback separately.

These checks compare text and exercise the UI. Native speakers still need to review short labels, plurals and jokes in context. In a mixed-language session, compare the same round result, a map vote and a shop or dice notice on both players' screens.
