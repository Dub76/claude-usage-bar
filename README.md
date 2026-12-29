<div align="center">

<img src="docs/icon.png" width="128" alt="">

# Claude Usage Bar

**Claude-Limits und Tokenverbrauch immer im Blick, direkt in der Menüleiste von macOS.**

[![Release](https://img.shields.io/github/v/release/Dub76/claude-usage-bar?color=22ad5c)](https://github.com/Dub76/claude-usage-bar/releases/latest)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-22ad5c)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-22ad5c)
[![Lizenz: MIT](https://img.shields.io/badge/Lizenz-MIT-22ad5c)](LICENSE)

[**Neueste Version laden**](https://github.com/Dub76/claude-usage-bar/releases/latest)

<img src="docs/panel-light.png" width="300" alt="Fenster im hellen Modus: 5-Stunden-Limit bei 24 Prozent, 7-Tage-Limit bei 41 Prozent, beide grün">
&nbsp;&nbsp;
<img src="docs/panel-dark.png" width="300" alt="Fenster im dunklen Modus: 5-Stunden-Limit bei 72 Prozent in Orange, 7-Tage-Limit bei 100 Prozent in Rot">

<sub>Ausschnitte mit Beispieldaten</sub>

</div>

## Was die App zeigt

- **Menüleiste:** Ring mit dem Limit, das am nächsten am Ende ist. Grün unter 60 %, orange unter 85 %, darüber rot. Ohne Limit-Werte stehen dort die Ausgabe-Tokens von heute.
- **Fenster:** beide Limits (5 Stunden, 7 Tage), Tokens von heute, Verlauf über 7 Tage und die drei Projekte mit den meisten Ausgabe-Tokens. Unten lässt sich der Start bei der Anmeldung einschalten.

## Installieren

Läuft auf Macs mit Apple Silicon ab macOS 14. Die Limits brauchen `/usr/bin/jq`, das macOS ab Version 15 mitbringt.

1. DMG aus dem [neuesten Release](https://github.com/Dub76/claude-usage-bar/releases/latest) laden und die App in den Ordner „Programme“ ziehen.
2. App öffnen. Sie ist nicht von Apple notarisiert, deshalb blockiert macOS den ersten Start. Freigeben: Systemeinstellungen → Datenschutz & Sicherheit → „Trotzdem öffnen“.
3. Für die Limits in `~/.claude/settings.json` ergänzen:

   ```json
   "statusLine": {
     "type": "command",
     "command": "'/Applications/Claude Usage Bar.app/Contents/Resources/statusline.sh'"
   }
   ```

   Wer schon eine eigene Statuszeile hat, ersetzt sie damit.

Die Limits gibt Claude Code nur bei Pro, Max und Ultra weiter. Die Token-Anzeige funktioniert auch ohne Schritt 3.

## Woher die Zahlen kommen

- **Tokens:** Protokolle von Claude Code in `~/.claude/projects`. Chats im Browser, in der Claude-App und auf dem iPhone fehlen darin.
- **Limits:** `statusline.sh` ist in `~/.claude/settings.json` als `statusLine` eingetragen und speichert die Werte in `~/Library/Application Support/ClaudeUsageBar/limits.json`. Sie erneuern sich nur, solange Claude Code läuft. Wird die App oder das Skript verschoben, muss der Pfad in `settings.json` angepasst werden.

> [!NOTE]
> Die App liest nur lokale Dateien und sendet nichts.

## Selbst bauen

```bash
./build.sh     # bauen, nach ~/Applications installieren, starten
./build.sh --dmg   # nur das DMG für ein Release nach dist schreiben
swift test     # Tests
USAGE_SNAPSHOT=<Ordner> .build/release/ClaudeUsageBar   # Fenster als Bilder mit Beispieldaten
```

Lizenz: [MIT](LICENSE). Inoffizielles Projekt, keine Verbindung zu Anthropic.
