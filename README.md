# TapTouch

Macht ein ausgemustertes **Logitech Tap** (erste Generation, das mit
USB-Anschluss) am Mac zu einem Eingabegerät mit eigener Oberfläche:
Touchpad, Bildschirmtastatur, ein Bedienfeld im Stil des Kontrollzentrums
und eine Seite für Kurzbefehle. Auf Wunsch arbeitet es auch als normaler
Touch-Bildschirm.

macOS zeigt auf dem Tap zwar ein Bild, setzt Berührungen aber nicht in
Eingaben um. TapTouch liest die Finger-Daten des Touch-Controllers direkt
und erzeugt daraus Zeigerbewegungen, Klicks und Tastendrücke.

> **In English:** TapTouch turns a first-generation Logitech Tap (the USB
> one) into a touch input device for the Mac, with its own on-screen
> surface: touchpad, keyboard, a Control-Center-like panel and a page of
> Shortcuts. macOS shows a picture on the Tap but ignores its touch
> controller; TapTouch reads it directly. The app speaks German and
> English, following the system language; this guide is in German.
> Requires an Apple silicon Mac with macOS 27.

TapTouch ist ein privates Projekt und steht in keiner Verbindung zu
Logitech oder Apple.

## Voraussetzungen

- **Logitech Tap der ersten Generation**, per USB am Mac. Das neuere
  Tap IP (Netzwerkanschluss) wird nicht unterstützt. Erkannt wird der
  Touch-Controller mit der USB-Kennung `222A:0001` (ILITEK).
- **Mac mit Apple-Chip und macOS 27** oder neuer.
- **DisplayLink Manager** vom Hersteller Synaptics, mit der Freigabe
  „Bildschirmaufnahme“. Ohne ihn zeigt das Tap kein Bild.
- **Ein zweiter Bildschirm** (der eingebaute zählt): Touchpad, Tastatur,
  Steuerung und Kurzbefehle bedienen den Mac auf den übrigen Bildschirmen.
  Ist das Tap der einzige Bildschirm, bleibt nur die Ansicht „Desktop“.
- Zwei Freigaben für TapTouch in Systemeinstellungen → Datenschutz &
  Sicherheit: **Eingabeüberwachung** (Finger lesen) und
  **Bedienungshilfen** (Zeiger und Tasten steuern).
- Nur zum Selbstbauen: Xcode 27 oder die passenden Command Line Tools.

Die Ansicht „Kurzbefehle“ braucht außerdem mindestens einen Kurzbefehl in
der Kurzbefehle-App.

## Installation

### Fertige App

1. Unter [Releases](https://github.com/benalexhh/TapTouch/releases) `TapTouch-<Version>.zip` laden,
   entpacken und `TapTouch.app` in den Ordner „Programme“ legen.
2. Die App öffnen. macOS lehnt das beim ersten Mal ab, weil die App nicht
   von Apple beglaubigt ist. Dann in Systemeinstellungen → Datenschutz &
   Sicherheit nach unten blättern und bei TapTouch „Dennoch öffnen“ wählen.
3. Die beiden Freigaben erteilen, nach denen macOS fragt
   (Eingabeüberwachung, Bedienungshilfen), und die App einmal neu starten.

In der Menüleiste erscheint das TapTouch-Symbol; dort stehen Status und
Einstellungen.

Die fertige App ist nur ad hoc signiert. macOS bindet die Freigaben an
genau diese Fassung: Nach jedem Update müssen beide Freigaben entfernt und
neu erteilt werden. Wer das vermeiden will, baut selbst.

### Selbst bauen

```sh
scripts/make-signing-cert.sh   # einmalig: lokales Signier-Zertifikat
scripts/install-app.sh         # baut, legt die App nach /Applications und startet sie
```

`scripts/build-app.sh` baut nur, nach `build/TapTouch.app`.

Das lokale Zertifikat sorgt dafür, dass die Freigaben einen Neubau
überstehen (siehe „Sicherheitshinweis zur Signatur“). Ohne es signiert das
Skript ad hoc, wie bei der fertigen App.

Tests: `swift test`. Die Datei für ein Release baut
`scripts/build-release.sh`.

## Bedienung

| Berührung | Wirkung |
|---|---|
| Tippen | Klick |
| Zweimal tippen | Doppelklick |
| Ziehen mit einem Finger | Ziehen mit gedrückter Maustaste |
| Lange drücken, oder mit zwei Fingern tippen | Rechtsklick |
| Zwei Finger bewegen | Scrollen |

Das Menü in der Menüleiste zeigt den Status und schaltet Touch, den
Zeiger-Rücksprung und den Start bei der Anmeldung.

## Oberfläche

Auf dem Tap liegt eine eigene Oberfläche mit einer Leiste zum Umschalten:

| Ansicht | Inhalt |
|---|---|
| Touchpad | bedient den Zeiger auf den übrigen Bildschirmen |
| Tastatur | Bildschirmtastatur in der Belegung des Systems |
| Steuerung | Lautstärke, Helligkeit, Wiedergabe und frei belegbare Kacheln |
| Kurzbefehle | ausgewählte Kurzbefehle der Kurzbefehle-App als Kacheln |
| Desktop | Oberfläche tritt zurück, das Tap zeigt den Schreibtisch und ist ein normaler Touch-Bildschirm; der Knopf unten rechts führt zurück |

Touchpad:

| Berührung | Wirkung |
|---|---|
| Ein Finger bewegen | Zeiger bewegen, mit Beschleunigung |
| Tippen, zweimal tippen | Klick, Doppelklick |
| Tippen, gleich wieder aufsetzen und bewegen | Ziehen |
| Zwei Finger tippen | Rechtsklick |
| Zwei Finger bewegen | Scrollen |

Die Oberfläche ist im Liquid-Glass-Stil von macOS gehalten: Leiste und
Zurück-Knopf sind echtes Glas, dahinter liegt weichgezeichnet der echte
Schreibtisch des Tap-Bildschirms mit seinem Hintergrundbild. Sie folgt den Systemeinstellungen
(hell und dunkel, „Transparenz reduzieren“, „Kontrast erhöhen“).

Die Oberfläche nimmt dem Hauptbildschirm nie den Fokus. Solange sie zu
sehen ist, wird der echte Mauszeiger vom Tap ferngehalten. Am schärfsten
ist sie, wenn das Tap in den Systemeinstellungen auf 1280 × 800 steht.

## Tastatur

Die Ansicht „Tastatur“ ist eine Bildschirmtastatur. Ihre Tasten verhalten
sich wie die einer angeschlossenen Tastatur und tippen in die App, die am
Hauptbildschirm den Fokus hat. Die Beschriftung kommt aus der im System
aktiven Tastaturbelegung und wechselt mit ihr.

- Mehrere Finger gleichzeitig: Jeder Finger drückt seine eigene Taste.
- ⇧ ⌘ ⌥ ctrl: halten und mit einem anderen Finger tippen, oder einmal
  antippen, dann gilt die Taste für den nächsten Tastendruck (farbig
  markiert). Nochmal antippen hebt es auf. Gehalten gelten sie systemweit,
  also auch für Klicks mit der Maus.
- ⇪ rastet ein (grüner Punkt) und gilt nur für diese Tastatur.
- Gehaltene Tasten wiederholen sich im Tempo der Systemeinstellung.
- `^` und `´` sind in der deutschen Belegung tote Tasten, wie auf der
  echten Tastatur: `^` und dann `e` ergibt `ê`, `^` und dann Leertaste `^`.
- Solange eine Taste gedrückt ist, reagiert die Leiste nicht; in dieser
  Ansicht zählt außerdem nur die sichtbare Kapsel als Leiste.

Stürzt die App ab, während ein Finger eine Sondertaste hält, kann diese
gedrückt bleiben, bis die echte Taste einmal gedrückt wird.

## Steuerung

Die Ansicht „Steuerung“ ist ein Bedienfeld im Stil des Kontrollzentrums.
Oben: Stumm, Lautstärke, Helligkeit dunkler und heller, Wiedergabe
zurück, Start/Pause, vor. Darunter bis zu 15 frei belegbare Kacheln.

Die Kacheln stehen in
`~/Library/Application Support/TapTouch/steuerung.json`. Die App legt die
Datei beim ersten Start mit einer Startbelegung an. Änderungen wirken
sofort nach dem Speichern. Im Menü: „Steuerung bearbeiten“ und „Steuerung
neu laden“; dort stehen auch Probleme der Datei und der letzte Fehlschlag.

Programme und Tastenkürzel lassen sich auch ohne Datei hinzufügen: Menü →
„Einstellungen …“ → „Steuerung“. Dort kann man Kacheln außerdem entfernen
und durch Ziehen umsortieren; der Stift an einer Tastenkürzel-Kachel
ändert Name, Symbol und Kürzel. Die App schreibt die Datei dann neu; jeder Eintrag behält
dabei seine Felder und seine Schreibweise, nur Einrückung und
Zeilenumbrüche werden vereinheitlicht. Hat die Datei ein Problem, ändert
das Fenster nichts, bis es behoben ist.

```json
{ "kacheln": [
    { "aktion": "app", "wert": "com.apple.Safari" },
    { "symbol": "camera.viewfinder", "aktion": "tasten", "wert": "cmd+shift+3" },
    { "titel": "Dunkelmodus", "symbol": "moon", "aktion": "kurzbefehl", "wert": "Dunkelmodus umschalten" },
    { "titel": "Wetter", "symbol": "cloud.sun", "aktion": "adresse", "wert": "https://wetter.com" }
] }
```

| `aktion` | `wert` |
|---|---|
| `app` | Kennung der App, z. B. `com.apple.Safari` |
| `tasten` | Tastenkürzel, z. B. `cmd+shift+5`, `ctrl+up`, `f11`; Zeichen gelten in der aktiven Tastaturbelegung |
| `kurzbefehl` | Name eines Kurzbefehls aus der Kurzbefehle-App |
| `adresse` | eine Adresse, die macOS öffnen kann |

`titel` ist optional. Ein eingetragener Titel gilt wörtlich. Ohne Titel
benennt sich die Kachel selbst: ein Programm mit seinem Namen in der
Systemsprache, ein bekanntes Tastenkürzel mit einem eingebauten Namen
(„Bildschirmfoto“ / “Screenshot”), jedes andere als Kürzel (`⌃⌘W`), ein
Kurzbefehl mit seinem Namen, eine Web-Adresse mit ihrem Rechnernamen.
Dateien aus Version 1.0 enthalten deutsche Titel; wer die Namen der
Sprache folgen lassen will, löscht dort `titel`.

`symbol` ist optional und nennt ein Symbol aus Apples Symbolsatz (SF
Symbols); App-Kacheln zeigen von selbst das Symbol der App. Für Dinge ohne
eigenen Schalter (Fokus, Dunkelmodus, Bluetooth, Hausgeräte) legst du in
der Kurzbefehle-App einen Kurzbefehl an und nennst ihn in einer Kachel.

### Programm-Seiten

Eine Programm-Kachel kann eine eigene Seite mit Tastenkürzeln haben.
Dazu bekommt ihr Eintrag eine Liste `kacheln`:

```json
{ "aktion": "app", "wert": "com.google.Chrome", "kacheln": [
    { "titel": "10 s zurück", "symbol": "gobackward.10", "wert": "j" },
    { "titel": "10 s vor", "symbol": "goforward.10", "wert": "l" },
    { "titel": "Neuer Tab", "symbol": "plus.square", "wert": "cmd+t" }
] },
{ "aktion": "app", "wert": "com.apple.finder", "kacheln": [
    { "titel": "Neues Fenster", "symbol": "macwindow.badge.plus", "wert": "cmd+n" },
    { "titel": "Gehe zu Ordner", "symbol": "folder", "wert": "cmd+shift+g" }
] }
```

Tippen auf die Kachel holt das Programm nach vorn und zeigt seine Seite:
oben links „Zurück“, danach bis zu 14 Kürzel in der Reihenfolge der
Datei. Die obere Zeile (Lautstärke, Helligkeit, Wiedergabe) bleibt. Die
Seite bleibt offen, bis „Zurück“ getippt wird. Auf einer Programm-Seite
gibt es nur Tastenkürzel; `aktion` darf dort fehlen.

#### Tastenkürzel im Fenster

Im Fenster (Menü → „Einstellungen …“ → „Steuerung“) legt „Tastenkürzel
hinzufügen …“ eine Kachel an: unter der Liste für die Hauptseite, bei
einem ausgewählten Programm für dessen Seite. „Aufnehmen“ übernimmt die
Tasten, die du drückst. Kürzel, die macOS selbst abfängt (⌘Leertaste,
Mission Control, die Bildschirmfotos, Bildschirm sperren), kommen im
Fenster nie an; die stellst du mit den vier Schaltern ⌃ ⌥ ⇧ ⌘ und der
Tastenauswahl ein. Dasselbe Feld steht im Bearbeiten-Dialog jeder
Tastenkürzel-Kachel.

#### Menübefehle

Statt eines Tastenkürzels kann eine Kachel einen Befehl aus der Menüleiste
des Programms auslösen. Am einfachsten im Fenster: Menü → „Einstellungen …“
→ „Steuerung“, das Programm auswählen, „Menübefehl hinzufügen …“. Dort
wählst du erst das Menü, dann den Befehl, dazu Name und Symbol. Das
Programm muss dafür laufen. In derselben Ansicht lassen sich die Kacheln
der Seite umsortieren, umbenennen und entfernen.

In der Datei sieht das so aus:

```json
{ "titel": "Stumm", "symbol": "speaker.slash", "aktion": "menü",
  "wert": ["Tab", "Website stummschalten"], "auch": ["Stummschaltung der Website aufheben"] },
{ "aktion": "menü", "wert": ["Datei", "Neuer Tab"], "tasten": "cmd+t" }
```

`wert` nennt Menü und Befehl (bei einem Untermenü drei Namen), genau so,
wie das Programm sie zeigt. Die Kachel löst diesen Befehl direkt aus,
auch wenn er kein Tastenkürzel hat. Ist er gerade ausgegraut, blinkt sie
rot. Findet sie ihn nicht mehr, etwa weil das Programm auf eine andere
Sprache gestellt wurde, schickt sie das Kürzel aus `tasten`, falls eines
eingetragen ist. `auch` nennt weitere Namen für Befehle, die je nach
Zustand anders heißen („einblenden“ / „ausblenden“).

#### Kacheln für einzelne Webseiten

Gehört eine Kachel zu einer Webseite (bei YouTube spulen `j` und `l`, in
der Adressleiste sind es nur Buchstaben), nennt sie die Webseite mit
`seite`, in der Datei oder im Fenster im Feld „Webseite“:

```json
{ "titel": "10 s zurück", "symbol": "gobackward.10", "wert": "j", "seite": "youtube.com" }
```

Eine solche Kachel ist nur zu sehen, solange der aktive Tab zu dieser
Webseite gehört (`youtube.com` passt auch auf `music.youtube.com`). Sie
erscheint und verschwindet von selbst, innerhalb etwa einer Sekunde nach
dem Wechsel. Kacheln ohne `seite` stehen immer vorn und behalten ihren
Platz; die der Webseite folgen dahinter.

So lassen sich für viele Webseiten eigene Kacheln anlegen: Die Grenze von
14 gilt für das, was zugleich zu sehen ist, also die Kacheln ohne `seite`
plus die einer Webseite.

Beim Tippen prüft die Kachel noch einmal frisch. Ist die Webseite nicht
mehr offen, schickt sie nichts. Steht der Cursor in der Adressleiste,
schickt ein Kürzel ohne ⌘ oder ⌃ nichts und die Kachel blinkt rot.

Ist `seite` kein lesbarer Rechnername, fehlt die Kachel ganz und das
Problem steht im Menü; sonst wäre sie überall zu sehen.

Das geht mit Chrome und Safari. In anderen Programmen bleiben Kacheln mit
`seite` verborgen. Grenze: Steht der Cursor in einem Eingabefeld der
Webseite selbst (etwa dem Suchfeld von YouTube), erkennt TapTouch das
nicht.

Die Kachel zeigt das Symbol der Webseite klein oben rechts. TapTouch
holt es einmal direkt von dieser Webseite (nur über https, ohne Cookies)
und legt es unter `~/Library/Application Support/TapTouch/Seiten-Symbole/`
ab. Wer es auffrischen will, löscht die Datei dort.

Eine Kürzel-Kachel schickt ihre Tasten nur, wenn ihr Programm vorn ist.
Ist es das nicht, holt sie es zuerst nach vorn und wartet höchstens
3 Sekunden. Geprüft wird das vorderste Programm: Liegt darüber ein
Eingabefeld von Spotlight oder einem Starter, landet die Taste dort.

Hat ein Menübefehl kein Tastenkürzel, lässt sich in den
Systemeinstellungen unter Tastatur → Tastaturkurzbefehle →
App-Kurzbefehle eines vergeben und hier eintragen.

Eine Kachel löst nur aus, wenn der Finger auf ihr aufsetzt und abhebt,
höchstens 0,8 Sekunden aufliegt und kein zweiter Finger im Kachel-Raster
liegt. Schlägt eine Aktion fehl, blinkt die Kachel rot. Ist die Datei
fehlerhaft, bleibt die bisherige Belegung aktiv.

Kacheln lassen sich am Tap umordnen: eine Kachel länger als 0,8 Sekunden
mit einem Finger halten, bis sie sich abhebt, an die neue Stelle ziehen
und loslassen. Ein zweiter Finger bricht ab. Hat die Datei ein Problem,
lässt sich nichts verschieben.

## Kurzbefehle

Die Ansicht „Kurzbefehle“ zeigt Kurzbefehle aus der Kurzbefehle-App als Kacheln,
bis zu 20. Ein Tipp startet den Kurzbefehl; solange er läuft, pulsiert das
Symbol, bei einem Fehlschlag blinkt die Kachel rot.

Welche Kurzbefehle zu sehen sind, legst du unter Menü → „Einstellungen …“
→ „Kurzbefehle“ fest: je Kurzbefehl ein Schalter, die eingeblendeten lassen sich
durch Ziehen umsortieren. Neue Kurzbefehle sind zunächst ausgeblendet.
Umbenennen und Löschen in der Kurzbefehle-App kommt nach wenigen Sekunden
auf dem Tap an. Auch hier lassen sich Kacheln durch langes Halten und
Ziehen umordnen.

## Bekannte Grenzen

- Die Ansicht „Kurzbefehle“ zeigt für alle dasselbe Symbol; die Symbole und Farben
  der Kurzbefehle-App gibt macOS nicht heraus. Es gibt kein Blättern.

- Nur in der Ansicht „Desktop“: macOS hat nur einen Mauszeiger, eine Berührung
  holt ihn auf das Tap. Mit „Zeiger springt zurück“ kehrt er danach zurück.
  Ein Tipp aktiviert dort die angetippte App; der Tastatur-Fokus wandert mit.
- Solange der Mac gesperrt ist, löst das Tap nichts aus, auch nicht die
  Tastatur. Entsperren geht nur mit der eingebauten Tastatur oder Touch ID.
- Solange TapTouch läuft, kann kein anderes Programm den Touch-Controller
  mitlesen (die App öffnet ihn exklusiv).
- Nach einem Neustart oder Einschalten des Mac meldet sich das Tap unter
  Umständen nicht am USB an: Der Bildschirm bleibt schwarz, auch
  DisplayLink sieht kein Gerät. Dann das USB-C-Kabel am Mac abziehen und
  wieder anstecken. Das Netzteil des Tap zu ziehen hilft nicht. TapTouch
  kann das nicht beheben; ein Programm darf einen USB-Anschluss nicht neu
  anstoßen.
- Kein Pinch-Zoom, kein Hochformat, keine anderen Touch-Bildschirme.
- Ist der Tap-Bildschirm gespiegelt, ist Touch aus.

## Sicherheitshinweis zur Signatur

Die App wird mit einem selbstsignierten Zertifikat aus einem eigenen
Schlüsselbund signiert (`~/Library/Keychains/TapTouchSigning.keychain-db`).
Dessen Passwort steht im Skript und ist kein Geheimnis. macOS bindet die
Freigabe „Bedienungshilfen“ an diese Signatur. Ein anderes Programm, das
bereits unter deinem Benutzer läuft, könnte sich damit als TapTouch
signieren und die Freigabe erben. Für einen privat genutzten Mac ist das
vertretbar; auf einem geteilten oder verwalteten Mac nicht.

Stürzt die App ab oder wird sie hart beendet (`kill -9`), während ein
Finger zieht, kann die Maustaste bis zum nächsten echten Klick gedrückt
bleiben. Normales Beenden, `kill` und Ctrl+C lassen die Taste los.

## Aufbau

- `Sources/TapTouchCore`: die Logik ohne Hardware (Paket-Parser, Gesten,
  Touchpad, Tastatur, Steuerung, Auswahl der Kurzbefehle), vollständig
  getestet mit `swift test`.
- `Sources/TapTouch`: die App (Touch-Controller lesen, Bildschirm finden,
  Eingaben senden, Oberfläche, Einstellungsfenster, Menü).
- `scripts`: Bauen, Signieren, Release.

## Lizenz

MIT, siehe [LICENSE](LICENSE).
