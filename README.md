# Claude Usage Bar

Kleine App für die Menüleiste von macOS (ab 14). Sie zeigt, wie viel vom Claude-Abo verbraucht ist und wie viele Tokens Claude Code auf diesem Mac verwendet.

- **Menüleiste:** Ring mit dem Limit, das am nächsten am Ende ist. Grün unter 60 %, orange unter 85 %, darüber rot. Ohne Limit-Werte stehen dort die Ausgabe-Tokens von heute.
- **Fenster:** beide Limits (5 Stunden, 7 Tage), Tokens von heute, Verlauf über 7 Tage und die drei Projekte mit den meisten Ausgabe-Tokens. Unten lässt sich der Start bei der Anmeldung einschalten.

## Installieren

Es gibt noch keine fertige App zum Herunterladen. Zum Bauen braucht es Xcode (Swift 6), für die Limits macOS 15 oder `jq` unter `/usr/bin/jq`.

1. Repository klonen und `./build.sh` ausführen.
2. Für die Limits in `~/.claude/settings.json` ergänzen, mit dem eigenen Pfad:

   ```json
   "statusLine": {
     "type": "command",
     "command": "/Pfad/zu/claude-usage-bar/statusline.sh"
   }
   ```

Die Limits gibt Claude Code nur bei Pro, Max und Ultra weiter. Die Token-Anzeige funktioniert auch ohne diesen Schritt.

## Woher die Zahlen kommen

- **Tokens:** Protokolle von Claude Code in `~/.claude/projects`. Chats im Browser, in der Claude-App und auf dem iPhone fehlen darin.
- **Limits:** `statusline.sh` ist in `~/.claude/settings.json` als `statusLine` eingetragen und speichert die Werte in `~/Library/Application Support/ClaudeUsageBar/limits.json`. Sie erneuern sich nur, solange Claude Code läuft. Wird dieser Ordner verschoben, muss der Pfad in `settings.json` angepasst werden.

Die App liest nur lokale Dateien und sendet nichts.

## Befehle

```bash
./build.sh     # bauen, nach ~/Applications installieren, starten
swift test     # Tests
USAGE_SNAPSHOT=<Ordner> .build/release/ClaudeUsageBar   # Fenster als Bilder mit Beispieldaten
```

Inoffizielles Projekt, keine Verbindung zu Anthropic.
