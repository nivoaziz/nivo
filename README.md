# CarLyrics 🚗🎶

iPhone-App, die die **Lyrics des Songs, der gerade bei Spotify läuft, live in CarPlay** anzeigt
(iOS 26 zeigt Widgets und Live-Aktivitäten in CarPlay an). Dazu kommen ein Widget mit eigenem Text und die
Geschwindigkeit in km/h.

## Was drin ist

| Teil | Was es macht |
|---|---|
| **Live-Aktivität** | Aktuelle Lyrics-Zeile + nächste Zeile + km/h, läuft synchron zum Song (Sperrbildschirm, Dynamic Island, CarPlay) |
| **Widget „Live-Lyrics“** | Titel, Interpret, aktuelle Zeile – schaltet zeilengenau um |
| **Widget „Mein Text“** | Beliebiger eigener Text (Lieblings-Lyric, Zitat …) |
| **App** | Spotify-Login, Karaoke-Ansicht, Start/Stopp, Texteingabe |

Lyrics kommen kostenlos von [LRCLIB](https://lrclib.net) (synchronisierte LRC-Lyrics),
der aktuelle Song über die offizielle Spotify Web API.

## Einrichtung

### 1. Spotify Client-ID (kostenlos, 2 Minuten)
1. <https://developer.spotify.com/dashboard> → **Create app**
2. Redirect URI: `carlyrics://callback` · API: **Web API** anhaken
3. Die **Client ID** kopieren – sie wird später in der App eingetragen.

### 2. App aufs iPhone bringen

**Variante A – mit Mac + Xcode**
```bash
brew install xcodegen
xcodegen generate
open CarLyrics.xcodeproj
```
In Xcode bei beiden Targets (CarLyrics + CarLyricsWidget) unter *Signing & Capabilities* dein Team wählen.
Falls die Bundle-IDs schon vergeben sind: in `project.yml` `com.nivo…` und die App Group
`group.com.nivo.carlyrics` ändern (auch in `Shared/Models.swift`). Dann iPhone anschließen → ▶️.

**Variante B – ohne Mac**
Jeder Push baut über GitHub Actions eine unsignierte `CarLyrics-unsigned.ipa`
(Repo → *Actions* → letzter Lauf → *Artifacts*). Die kann man z. B. mit Sideloadly oder AltStore
mit der eigenen Apple-ID signieren und installieren.

### 3. Benutzen
1. App öffnen → Client-ID eintragen → **Mit Spotify verbinden**
2. Standort erlauben (wird für km/h und zum Weiterlaufen im Hintergrund gebraucht)
3. **Starten** tippen, Musik in Spotify abspielen
4. iPhone-Einstellungen → Allgemein → CarPlay → dein Auto → **Widgets** → „Live-Lyrics“ / „Mein Text“ hinzufügen

## Grenzen
- Widgets und Live-Aktivitäten in CarPlay gibt es erst ab **iOS 26**.
- Apple bestimmt selbst, wie oft Widgets und Live-Aktivitäten neu gezeichnet werden. Die Zeilen können also mal
  ein, zwei Sekunden hinterherhinken.
- Lyrics gibt es nur für Songs, die LRCLIB kennt. Bei manchen Songs gibt es nur nicht-synchrone Lyrics.
- Spotify-Apps im Entwicklungsmodus funktionieren nur für Accounts, die im Dashboard unter *Users Management*
  eingetragen sind (für dich selbst reicht das).
