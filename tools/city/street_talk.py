#!/usr/bin/env python3
"""Leute in den Gassen: schreibt assets/street_talk.json. Dort stehen je Szene die Rollen und Gespräche; gelesen von
county_alleys.gd und tools/voices/make_figures_en.py.

Rolle: Titel, Stimme, Oberteile, Hosen, Kopf, Tätigkeiten, [x an der Wand, z von der Wand weg, Blickrichtung in Grad
(0 = von der Wand weg)], Sitz. Gespräch: Liste aus [wer, Satz].
"""
import json, os
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WORK = ["olive_tee", "white_tee", "flannel_shirt", "denim_jacket"]
OLD = ["flannel_shirt", "brown_leather_jacket", "grey_hoodie", "olive_tee"]
STREET = ["black_hoodie", "grey_hoodie", "track_jacket", "denim_jacket", "leather_jacket"]
NICE = ["white_shirt", "flannel_shirt", "denim_jacket", "white_tee", "burgundy_tee", "crew_tee"]
HAT = ["", "", "beanie", "black_cap", "red_cap"]


def role(title, voice, shirts, acts, at, seat="", pants=("dark_jeans", "light_jeans", "cargo_pants"), head=HAT, **more):
    return dict(title=title, voice=voice, shirts=list(shirts), acts=list(acts), at=list(at), seat=seat, pants=list(pants), head=list(head), **more)


S = {}
def scene(key, themes, weight, roles, talk, when="", **more):
    S[key] = dict(themes=themes.split(), weight=weight, roles=roles, talk=talk, when=when, **more)

# ------------------------------------------------------------------ Pausen und Raucher
scene("pause_bau", "baustelle werkstatt lager hinterhof", 10, [
    role("Maurer", "mann_1", WORK, ["Raucht", "Raucht", "Macht Pause"], (-0.7, 0.55, 20), "kiste", head=["", "beanie"], shoes="work_boots"),
    role("Elektriker", "mann_2", WORK, ["Trinkt Kaffee", "Macht Pause", "Trinkt Kaffee"], (0.75, 0.6, -25), "kiste", shoes="work_boots"),
    role("Lehrling", "mann_1", ["white_tee", "grey_hoodie"], ["Raucht", "Schaut aufs Handy"], (0.2, 1.9, 175), head=["red_cap", ""], shoes="work_boots", maybe=.6)],
    [[[0, "Zehn Minuten Pause, hat er gesagt."], [1, "Das war vor einer Stunde."], [0, "Dann läuft es doch."]],
     [[1, "Ich habe das blaue Kabel an das blaue Kabel gemacht."], [0, "Und?"], [1, "Jetzt geht im Nachbarhaus der Aufzug auf."]],
     [[0, "Die Wand ist schief."], [1, "Das Haus ist schief. Die Wand ist gerade."], [0, "Schreib das so in die Rechnung."]],
     [[0, "Was ist da drauf?"], [1, "Käse."], [0, "Und auf dem anderen?"], [1, "Hoffnung."]],
     [[0, "Mein Rücken ist zwanzig Jahre älter als ich."], [1, "Deiner redet wenigstens noch mit dir."]]])
scene("raucher_kellner", "hinterhof muell lager markt sauber", 9, [
    role("Kellner", "mann_2", ["white_shirt"], ["Raucht", "Raucht", "Schaut aufs Handy"], (-0.1, 0.42, 0), pants=["suit_pants"], head=[""], shoes="dress_shoes")],
    [[[0, "Tisch vier will das Schnitzel ohne Schnitzel."]], [[0, "Eine noch, dann kündige ich. Sag ich seit neun Jahren."]],
     [[0, "Der Koch weint wieder. Diesmal nicht wegen der Zwiebeln."]], [[0, "Wenn der Chef fragt: Ich bringe den Müll raus."]]])
scene("raucher_paar", "sauber hinterhof bunt raeder", 7, [
    role("Bürokraft", "frau_1", ["white_shirt", "burgundy_tee"], ["Raucht", "Hört zu"], (-0.5, 0.5, 60), pants=["suit_pants", "dark_jeans"], head=[""]),
    role("Kollege", "mann_1", ["county_blazer", "white_shirt"], ["Raucht", "Trinkt Kaffee"], (0.55, 0.55, -60), pants=["suit_pants"], head=[""])],
    [[[0, "Ich höre am Montag auf."], [1, "Mit dem Rauchen?"], [0, "Mit den Montagen."]],
     [[1, "Hast du die Mail vom Chef gelesen?"], [0, "Nur den Betreff. Der hat gereicht."]],
     [[0, "Im Drucker steckt wieder ein Butterbrot."], [1, "Belegt?"], [0, "Mit der Quartalsabrechnung."]],
     [[1, "Dieter hat heute gelächelt."], [0, "Ruf jemanden an."]]])
scene("koeche", "hinterhof markt muell lager", 7, [
    role("Koch", "bande_2", ["white_shirt", "white_tee"], ["Macht Pause", "Raucht"], (-0.6, 0.5, 30), "kiste", head=["", "beanie"]),
    role("Küchenhilfe", "frau_2", ["white_tee"], ["Trinkt Wasser", "Dehnt sich"], (0.7, 0.8, -40), head=["beanie", ""])],
    [[[0, "Der Gast sagt, die Suppe ist zu heiß."], [1, "Und dann?"], [0, "Zu kalt. Ich habe gewartet, bis er weint."]],
     [[1, "Wie lange hält sich eigentlich Kartoffelsalat?"], [0, "Länger als deine letzte Beziehung."]],
     [[0, "Heute gibt es Resteessen."], [1, "Das hatten wir gestern."], [0, "Ja. Die Reste davon."]]])
# ------------------------------------------------------------------ Obdachlose, jeder mit eigener Laune
def homeless(key, title, voice, acts, lines, thanks, seat="pappe", weight=5, hat=("beanie", "", "bucket_hat"), **more):
    scene("obdach_" + key, "obdach verlassen muell bunt trinker hinterhof", weight, [
        role(title, voice, OLD, acts, (0, 0.62, 90) if seat == "matte" else (0, 0.55, 0), seat, head=list(hat), beard=True, beg=thanks, **more)], [[[0, s]] for s in lines])
homeless("nett", "Obdachloser", "prophet", ["Sitzt da", "Sitzt da", "Trinkt Kaffee"], ["Schönen Tag dir! Doch, ehrlich.", "Du hast heute was Gutes vor. Ich sehe so was.", "Hast du vielleicht ein bisschen Kleingeld?"],
         ["Danke dir! Heute gibt es Suppe.", "Mensch, danke. Pass auf dich auf.", "Du bist einer von den Guten."])
homeless("muerrisch", "Obdachloser", "bande_1", ["Sitzt da", "Raucht"], ["Du stehst mir in der Sonne.", "Das ist mein Wohnzimmer. Schuhe aus!", "Noch so ein Tourist."], ["Na also. Geht doch.", "Fünf? Wegen der Inflation nehme ich auch zehn.", "Hm. Danke. Und jetzt aus der Sonne."])
homeless("weise", "Straßenphilosoph", "prophet", ["Liest", "Sitzt da"], ["Wer nichts hat, dem kann keiner die Haustür eintreten.", "Ich hatte drei Autos. Jetzt habe ich Ruhe.", "Die Stadt schläft nie. Ich auch nicht. Es zieht."],
         ["Geben macht reicher. Frag mich nicht, wie.", "Ein Rat dafür: Traue keinem Mann mit zwei Uhren.", "Danke. Die Bosse dieser Stadt sind auch nur müde Männer."])
homeless("wirr", "Obdachlose", "granny", ["Sitzt da", "Wühlt im Müll"], ["Die Tauben haben heute Betriebsversammlung.", "Pssst! Der Hydrant hört mit.", "Ich war mal Ministerin für Knöpfe."], ["Ein Schein! Der Hydrant wird neidisch sein.", "Ich ernenne dich zum Staatssekretär.", "Fünf Euro? Dollar? Muscheln? Ich nehme alles."])
homeless("schlaeft", "Obdachloser", "drunk", ["Schläft"], ["Noch fünf Minuten …", "Mama, ich will heute nicht zur Schule …"], ["Mmh … danke, Chef …", "… lassen Sie es auf dem Kopfkissen …"], "matte", 5)
homeless("musik", "Straßenmusiker ohne Instrument", "drunk", ["Singt", "Singt", "Trinkt Wasser"], ["Dumdidum. Den Rest habe ich verpfändet.", "Das war mein größter Hit. Hat nur nie einer gehört.", "Musikwünsche? Ich kann nur den einen."], ["Der nächste Refrain ist für dich!", "Danke! Ich spare auf eine Gitarre. Oder ein Brötchen."])
homeless("stolz", "Ehemaliger Koch", "mann_1", ["Sitzt da", "Liest"], ["Ich will kein Mitleid. Kleingeld geht aber.", "Früher habe ich für Minister gekocht. Die haben auch nicht bezahlt.", "Morgen habe ich ein Vorstellungsgespräch. Wirklich."], ["Das zahle ich zurück. Ich schreibe es auf.", "Danke. Ich merke mir dein Gesicht."])
scene("obdach_gruppe", "obdach verlassen trinker", 6, [
    role("Obdachloser", "prophet", OLD, ["Wärmt sich", "Sitzt da"], (-0.8, 0.8, 40), "kiste", beard=True, beg=["Teilen wir durch drei!"]),
    role("Obdachlose", "granny", OLD, ["Wärmt sich", "Trinkt Kaffee"], (0.8, 0.8, -40), "kiste", beg=["Danke, Schatz."]),
    role("Obdachloser", "drunk", OLD, ["Wärmt sich"], (0.1, 2.2, 180), beard=True)],
    [[[0, "Heute Nacht wird es kalt."], [1, "Das hast du im Juli auch gesagt."], [0, "Irgendwann stimmt es."]],
     [[1, "Wer hat meinen zweiten Handschuh?"], [2, "Du hattest nie einen zweiten."], [1, "Dann will ich ihn erst recht."]],
     [[2, "Wenn ich im Lotto gewinne, kaufe ich die ganze Gasse."], [0, "Und dann?"], [2, "Dann verlange ich Miete von dir."]]], prop="tonne")
# ------------------------------------------------------------------ Trinker
scene("trinker", "trinker verlassen bunt obdach hinterhof", 9, [
    role("Trinker", "drunk", OLD, ["Trinkt Bier", "Trinkt Bier", "Schwankt"], (-0.75, 0.55, 25), "kiste", beard=True),
    role("Trinker", "bande_1", OLD, ["Trinkt Bier", "Lacht"], (0.7, 0.55, -25), "kiste"),
    role("Trinker", "drunk", OLD, ["Schwankt", "Trinkt Bier"], (0.0, 1.9, 180), maybe=.6)],
    [[[0, "Ich trinke nur, wenn ich allein bin. Oder nicht allein."], [1, "Und sonst?"], [0, "Sonst auch."]],
     [[1, "Das ist mein letztes Bier."], [0, "Für heute?"], [1, "Für diese Minute."]],
     [[0, "Ich kann jederzeit aufhören."], [1, "Womit?"], [0, "Hab ich vergessen."]],
     [[1, "Wetten, ich kann auf einem Bein stehen?"], [0, "Du sitzt."], [1, "Dann habe ich schon gewonnen."]],
     [[0, "Prost auf Gerd."], [1, "Ist der gestorben?"], [0, "Nein. Umgezogen."]]])
scene("trinker_solo", "trinker verlassen muell", 6, [
    role("Betrunkener", "drunk", OLD, ["Schwankt", "Trinkt Bier", "Redet mit der Wand"], (0, 0.7, 180))],
    [[[0, "Und du sagst auch nichts dazu, was, Wand?"]], [[0, "Diese Gasse war gestern noch breiter."]], [[0, "Ich bin nicht betrunken. Der Boden ist müde."]], [[0, "Entschuldigung, wohnen Sie hier? Wohne ICH hier?"]]])
# ------------------------------------------------------------------ Unterwelt im Kleinen
scene("deal", "bunt verlassen muell lager hinterhof trinker", 8, [
    role("Mann mit Kapuze", "bande_3", ["black_hoodie"], ["Schaut sich um", "Verhandelt"], (-0.4, 0.6, 70), head=["black_cap", ""], shady=True, loot=1),
    role("Kunde", "thief", ["grey_hoodie", "track_jacket"], ["Verhandelt", "Schaut sich um"], (0.5, 0.7, -70), shady=True)],
    [[[0, "Hast du das Geld?"], [1, "Nimmst du Karte?"], [0, "Seh ich aus wie ein Supermarkt?"]],
     [[1, "Ist das auch gute Ware?"], [0, "Bio. Mein Vetter hat einen Balkon."]],
     [[0, "Nicht so laut."], [1, "Ich hab doch gar nichts gesagt."], [0, "Du atmest auffällig."]],
     [[1, "Das sind zwei Gramm weniger."], [0, "Das ist Luftfeuchtigkeit."]]], "", stay=8)
scene("paket", "lager werkstatt verlassen muell", 6, [
    role("Hehler", "bande_1", ["leather_jacket", "track_jacket"], ["Verhandelt", "Schaut sich um"], (-0.6, 0.8, 80), shady=True, loot=2),
    role("Lieferant", "bande_2", STREET, ["Verhandelt"], (0.6, 0.8, -80), shady=True),
    role("Aufpasser", "bande_3", STREET, ["Schaut sich um", "Raucht"], (0.2, 2.4, 0), shady=True, maybe=.5)],
    [[[0, "Vom Laster gefallen, ja?"], [1, "Mehrmals. Aus dem dritten Stock."]],
     [[1, "Zwanzig Fernseher."], [0, "Das sind Mikrowellen."], [1, "Mit kleinem Programm."]],
     [[0, "Keine Namen!"], [1, "Klar, Manfred."], [0, "Ich hasse dich."]]], stay=8)
scene("clique", "bunt trinker verlassen raeder werkstatt", 9, [
    role("Typ aus dem Block", "bande_2", STREET, ["Hängt ab", "Raucht"], (-0.9, 0.42, 25), shoes="white_sneakers"),
    role("Typ aus dem Block", "bande_3", STREET, ["Hängt ab", "Schaut aufs Handy"], (0.1, 0.45, 0), "kiste", shoes="red_sneakers"),
    role("Typ aus dem Block", "bande_1", STREET, ["Hängt ab", "Lacht"], (0.95, 1.3, -120), maybe=.7)],
    [[[0, "Das ist unsere Ecke."], [1, "Die gehört der Stadt."], [0, "Sag das nicht so laut."]],
     [[1, "Ich wurde heute respektiert."], [0, "Von wem?"], [1, "Von einer automatischen Tür."]],
     [[0, "Wer hat meine Chips gegessen?"], [1, "Welche Chips?"], [0, "Du hast Krümel im Gesicht, Bruder."]],
     [[0, "Morgen drehen wir ein Musikvideo."], [1, "Haben wir ein Lied?"], [0, "Wir haben ein Auto. Fast."]],
     [[1, "Meine Mutter ruft an."], [0, "Geh ran."], [1, "Hallo Mama. Ja. Ja, die Jacke hab ich an."]]])
scene("sprayer", "bunt verlassen lager raeder", 8, [
    role("Sprayer", "nerd", ["black_hoodie", "grey_hoodie"], ["Sprüht"], (-0.2, 0.75, 180), head=["beanie", "black_cap"], shady=True),
    role("Steht Schmiere", "frau_2", STREET, ["Schaut sich um"], (1.3, 1.4, 60), shady=True, maybe=.7)],
    [[[0, "Das wird ein Fuchs."], [1, "Das ist eine Kartoffel mit Ohren."]], [[1, "Beeil dich."], [0, "Kunst braucht Zeit."], [1, "Kunst braucht Beine, wenn die Streife kommt."]],
     [[0, "Schreibt man Freiheit mit einem oder zwei T?"], [1, "Mal einfach einen Vogel."]]])
# ------------------------------------------------------------------ Ganz normale Leute
scene("nachbarn", "sauber garten hinterhof kinder raeder markt", 12, [
    role("Nachbarin", "frau_1", NICE, ["Unterhält sich", "Hört zu"], (-0.55, 1.0, 80), head=[""]),
    role("Nachbar", "mann_2", NICE, ["Unterhält sich", "Hört zu"], (0.55, 1.0, -80), head=["", "bucket_hat"]),
    role("Nachbarin", "frau_2", NICE, ["Hört zu"], (0.1, 2.0, 180), head=[""], maybe=.4)],
    [[[0, "Die im dritten Stock haben jetzt eine Trommel."], [1, "Ich weiß."], [0, "Und die Trommel hat Kinder."]],
     [[1, "Haben Sie meine Katze gesehen?"], [0, "Welche?"], [1, "Die, die mich ignoriert."], [0, "Also alle."]],
     [[0, "Früher konnte man hier parken."], [1, "Früher hatte hier keiner ein Auto."], [0, "Eben."]],
     [[1, "Schönes Wetter."], [0, "Kommt noch was."], [1, "Kommt immer was."]],
     [[0, "Bei Lehmanns brennt nachts immer Licht."], [1, "Vielleicht lesen die."], [0, "Lehmanns? Lesen?"]],
     [[1, "Ich habe Ihr Paket angenommen."], [0, "Welches?"], [1, "Das, in dem kein Kuchen mehr ist."]]])
scene("paar", "sauber garten bunt raeder", 6, [
    role("Verliebte", "frau_2", NICE, ["Lächelt", "Hört zu"], (-0.35, 0.8, 85), head=[""]),
    role("Verliebter", "mann_1", NICE, ["Lächelt", "Unterhält sich"], (0.35, 0.8, -85), head=[""])],
    [[[1, "Du bist wie ein Sonnenaufgang."], [0, "Zu früh und zu hell?"], [1, "Genau."]], [[0, "Woran denkst du?"], [1, "An dich."], [0, "Und wirklich?"], [1, "An Döner."]],
     [[1, "Ich schreibe dir ein Gedicht."], [0, "Bitte nicht wieder eins über den Bus."]]])
scene("streit", "hinterhof kinder bunt muell", 5, [
    role("Wütende Frau", "frau_1", NICE, ["Schimpft"], (-0.6, 1.0, 85), head=[""]),
    role("Mann mit schlechtem Gewissen", "mann_2", NICE, ["Hört zu", "Schaut auf den Boden"], (0.6, 1.0, -85), head=[""])],
    [[[0, "Du hast meine Pflanze verkauft?"], [1, "Sie war am Sterben."], [0, "Das war ein Kaktus!"]], [[0, "Wo warst du gestern?"], [1, "Hier."], [0, "Ich war hier!"], [1, "Dann … woanders."]],
     [[0, "Drei Stunden, Klaus!"], [1, "Der Baumarkt war so schön."]]])
scene("katzenfrau", "garten sauber kinder hinterhof", 5, [
    role("Katzenfreundin", "granny", ["brown_leather_jacket", "burgundy_tee"], ["Füttert die Katzen", "Lächelt"], (0, 0.9, 200), head=["bucket_hat", ""])],
    [[[0, "Komm, Bürgermeister. Es gibt Leber."]], [[0, "Die da heißt Finanzamt. Die nimmt immer alles."]], [[0, "Nicht drängeln! Der Reihe nach, wie beim Arzt."]]])
scene("leser", "sauber garten raeder", 6, [role("Leser", "mann_2", NICE, ["Liest"], (0, 0.5, 0), "kiste", head=["", "beanie"])],
    [[[0, "Der Mörder ist der Gärtner. Steht hinten drauf."]], [[0, "Hier ist es ruhiger als in der Bücherei. Meistens."]]])
scene("telefon", "sauber hinterhof raeder markt lager", 8, [role("Telefoniert", "mann_1", NICE + ["county_blazer"], ["Telefoniert", "Telefoniert", "Geht auf und ab"], (0, 0.9, 30), head=[""])],
    [[[0, "Nein. Nein. Ja. Nein. Was war die Frage?"]], [[0, "Ich bin in fünf Minuten da. Ich gehe jetzt los. Morgen."]], [[0, "Verkaufen! Alles! Auch den Goldfisch!"]], [[0, "Ich stehe im Funkloch. Doch, ich höre dich gut."]]])
scene("telefon_f", "sauber hinterhof kinder garten", 6, [role("Telefoniert", "frau_2", NICE, ["Telefoniert"], (0, 0.8, -20), head=[""])],
    [[[0, "Und dann hat er mir einen Schraubenzieher geschenkt. Zum Jahrestag!"]], [[0, "Ich leg jetzt auf. Du auch. Du zuerst."]], [[0, "Er heißt Torsten. Ich weiß. Aber er kann nichts dafür."]]])
scene("fahrrad", "raeder werkstatt hinterhof sauber", 7, [
    role("Fahrradbastler", "mann_2", WORK, ["Schraubt am Rad"], (-0.4, 0.95, 150), head=HAT), role("Schaut zu", "frau_1", NICE, ["Hört zu", "Trinkt Kaffee"], (0.8, 1.3, -120), head=[""], maybe=.7)],
    [[[1, "Gehört das Rad dir?"], [0, "Das Vorderrad."]], [[0, "Fertig. Vier Teile sind übrig."], [1, "Ist das gut?"], [0, "Es ist leichter geworden."]], [[1, "Quietscht es noch?"], [0, "Nein. Jetzt schreit es."]]])
scene("haendler", "markt lager garten", 6, [
    role("Markthändler", "bande_1", ["flannel_shirt", "olive_tee"], ["Sortiert Kisten", "Preist an"], (-0.5, 0.7, 40), head=["bucket_hat", "red_cap"]), role("Kundin", "granny", ["burgundy_tee", "brown_leather_jacket"], ["Prüft das Gemüse"], (0.6, 1.2, -100), head=[""])],
    [[[0, "Frische Tomaten! Gestern noch grün!"], [1, "Und vorgestern?"], [0, "Gurken."]], [[1, "Der Apfel hat ein Loch."], [0, "Das ist die Belüftung."]], [[1, "Was kosten die Eier?"], [0, "Die Hühner Überwindung."]]])
scene("sport", "raeder sauber kinder garten", 5, [role("Sportlerin", "frau_2", ["white_tee", "red_track_jacket"], ["Dehnt sich", "Dehnt sich", "Trinkt Wasser"], (0, 0.9, 0), pants=["track_pants"], shoes="white_sneakers", head=[""])],
    [[[0, "Noch vier Kilometer. Oder ich nehme den Bus."]], [[0, "Mein Trainer sagt, Schmerz ist nur Gefühl. Mein Trainer ist eine App."]]])
scene("rentner", "sauber garten kinder hinterhof", 7, [
    role("Rentner", "schorsch", ["flannel_shirt", "brown_leather_jacket"], ["Schaut der Gasse zu"], (-0.45, 0.5, 5), "bank", head=["bucket_hat", "fedora"]), role("Rentner", "egon", ["flannel_shirt", "white_shirt"], ["Schaut der Gasse zu", "Liest"], (0.45, 0.5, -5), "", head=["bucket_hat", ""], sit=True)],
    [[[0, "Da geht wieder einer."], [1, "Wohin?"], [0, "Vorbei."]], [[1, "Mein Knie sagt Regen."], [0, "Meins sagt gar nichts mehr."]], [[0, "Wir hatten ja nichts."], [1, "Doch. Rücken."]], [[1, "Kennst du den?"], [0, "Nein."], [1, "Dann ist er verdächtig."]]])
scene("tourist", "sauber bunt markt garten", 5, [
    role("Tourist", "mann_1", ["hawaiian_shirt", "white_tee"], ["Macht Fotos", "Schaut in den Stadtplan"], (-0.4, 1.3, 170), head=["bucket_hat"]), role("Touristin", "frau_1", ["white_tee"], ["Schaut in den Stadtplan", "Hört zu"], (0.5, 1.4, -160), head=["bucket_hat"], maybe=.8)],
    [[[1, "Laut Plan stehen wir in einem Fluss."], [0, "Dann ist er tief."]], [[0, "Typisch! Eine echte Mülltonne!"], [1, "Mach eins mit mir davor."]], [[1, "Im Reiseführer steht: urig."], [0, "Ich dachte, das heißt sauber."]]])
scene("muellmann", "muell hinterhof lager sauber", 5, [role("Müllwerker", "bande_1", ["olive_tee", "flannel_shirt"], ["Räumt auf", "Räumt auf", "Macht Pause"], (0, 0.8, 170), pants=["cargo_pants"], shoes="work_boots", head=["red_cap", "beanie"])],
    [[[0, "Gelber Sack in der braunen Tonne. Da kriegst du Tränen."]], [[0, "Was die Leute wegwerfen! Gestern ein ganzes Klavier. In Scheiben."]]])
scene("karten", "trinker sauber hinterhof kinder", 6, [
    role("Kartenspieler", "bande_2", NICE, ["Spielt Karten"], (-0.6, 0.8, 85), "kiste"), role("Kartenspieler", "mann_1", NICE, ["Spielt Karten"], (0.6, 0.8, -85), "kiste")],
    [[[0, "Ich habe vier Asse."], [1, "Ich auch."], [0, "Dann mischen wir wohl neu."]], [[1, "Wir spielen Skat."], [0, "Zu zweit?"], [1, "Der dritte zahlt nie."]], [[0, "Du schaust in meine Karten!"], [1, "Du hältst sie falsch herum."]]], prop="kiste")
scene("umzug", "lager sauber hinterhof raeder", 4, [
    role("Umzugshelfer", "bande_1", WORK, ["Sucht den Schlüssel", "Macht Pause"], (-0.6, 0.9, 60), pants=["cargo_pants"]), role("Umzugshelfer", "mann_2", WORK, ["Macht Pause", "Trinkt Wasser"], (0.7, 0.9, -60), "karton", pants=["cargo_pants"])],
    [[[0, "Welcher Stock?"], [1, "Der fünfte."], [0, "Aufzug?"], [1, "Du bist der Aufzug."]], [[1, "In der Kiste klappert was."], [0, "Vorher nicht."], [1, "Eben."]]], prop="karton")
scene("wartet", "sauber bunt lager verlassen kinder", 6, [role("Wartet auf jemanden", "frau_1", STREET + NICE, ["Schaut aufs Handy", "Schaut sich um", "Raucht"], (0, 0.42, 0), head=["", "beanie"])],
    [[[0, "Er wollte um drei hier sein. Um drei gestern."]], [[0, "Wenn du vom Dating-Portal bist: Du siehst anders aus."]], [[0, "Ich stehe hier nur. Das ist erlaubt."]]])
scene("musiker", "bunt sauber markt trinker", 5, [role("Trommler auf Eimern", "drunk", ["hawaiian_shirt", "olive_tee"], ["Trommelt"], (0, 0.7, 0), "kiste", head=["bucket_hat", "beanie"], beg=["Yeah! Danke!", "Das war der Applaus, den ich gebraucht habe."])],
    [[[0, "Takt habe ich. Eimer auch. Fehlt nur Publikum."]], [[0, "Der nächste Song heißt: Eimer Nummer zwei."]]])
# ------------------------------------------------------------------ Spaziergänger
for key, title, voice, shirts, lines in [("bummler", "Spaziergänger", "mann_2", NICE, ["Hier war ich noch nie. Glaube ich.", "Abkürzung! Hoffentlich."]), ("bummlerin", "Spaziergängerin", "frau_2", NICE, ["Hübsch hier. Bis auf alles.", "Hier riecht es nach Waschmittel und Ärger."]),
                                   ("oma", "Oma mit Einkauf", "granny", ["burgundy_tee", "brown_leather_jacket"], ["Durch die Gasse bin ich schneller. Und keiner grüßt.", "Junger Mann, Rücken gerade!"])]:
    scene("geht_" + key, " ".join(["sauber muell werkstatt bunt markt baustelle raeder garten verlassen obdach trinker kinder hinterhof lager"]), 7, [role(title, voice, shirts, ["Geht spazieren"], (0, 1.4, 0), head=["", "", "bucket_hat"], walk=1.15 if key == "oma" else 1.4)], [[[0, s]] for s in lines])
scene("geht_paar", "sauber garten kinder markt raeder hinterhof bunt", 6, [
    role("Spaziergänger", "mann_1", NICE, ["Geht spazieren"], (-0.4, 1.3, 0), head=[""], walk=1.25), role("Spaziergängerin", "frau_1", NICE, ["Geht spazieren"], (0.5, 1.4, 0), head=[""], walk=1.25, follow=True)],
    [[[1, "Du hast gesagt, das ist eine Abkürzung."], [0, "Es ist eine. Nur länger."]], [[0, "Links oder rechts?"], [1, "Ja."]]])
# ------------------------------------------------------------------ Ereignisse der offenen Welt (county_events.gd)
def event(key, roles, talk, prop=""):
    scene("ev_" + key, "", 0, roles, talk, event=True, prop=prop)
event("ueberfall", [role("Räuber", "bande_3", ["black_hoodie", "leather_jacket"], ["Bedroht"], (-0.5, 1.0, 85), head=["black_cap", "beanie"], criminal=True,
                         says={"weg": ["Misch dich nicht ein, sonst bist du dran!", "Weitergehen! Hier gibt es nichts zu sehen!"], "waffe": ["Waffe? Ich bin raus!", "Okay, okay! Ich geh ja schon!"]}),
                    role("Opfer", "frau_1", NICE, ["Hat Angst"], (0.5, 0.8, -85), head=[""], says={"danke": ["Danke! Ohne dich wäre mein Handy weg.", "Du kamst genau richtig! Hier, nimm das.", "Mein Held! Ich zittere immer noch."]})],
      [[[0, "Geld her, aber zackig!"], [1, "Ich habe nur Pfandflaschen!"]], [[1, "Hilfe! Überfall!"], [0, "Schrei leiser!"]]])
event("handtasche", [role("Handtaschendieb", "thief", ["grey_hoodie", "track_jacket"], ["Flieht mit der Handtasche"], (-1.0, 1.6, 90), head=["black_cap"], criminal=True, says={"erwischt": ["Au! Behalt die blöde Tasche!", "Da ist sowieso nur Hustenbonbon drin!"]}),
                     role("Rentnerin", "granny", ["burgundy_tee", "brown_leather_jacket"], ["Ruft um Hilfe"], (0.6, 1.0, 0), head=["", "bucket_hat"], says={"danke": ["Meine Tasche! Du guter Junge. Hier, für ein Eis.", "Danke! Da war mein Gebiss drin!"], "schade": ["Er ist weg. Und mit ihm meine Hustenbonbons."]})],
      [[[1, "Haltet den Dieb! Meine Handtasche!"]]])
event("schlaegerei", [role("Streithahn", "drunk", OLD, ["Prügelt sich"], (-0.45, 1.3, 90), beard=True, says={"schluss": ["Na gut. Er hat angefangen.", "Worum ging es eigentlich?"], "klappe": ["Halt dich da raus!"]}),
                      role("Streithahn", "bande_1", OLD, ["Prügelt sich"], (0.45, 1.3, -90), says={"schluss": ["Komm, wir trinken eins.", "Der hat meinen Stuhl beleidigt!"]})],
      [[[0, "Das ist MEINE Pfandflasche!"], [1, "Die hat mir zugezwinkert!"]], [[1, "Sag das noch mal!"], [0, "Ich hab's vergessen!"]]])
event("verletzt", [role("Verletzter Kurier", "mann_1", ["olive_tee", "white_tee"], ["Verletzt am Boden"], (0, 0.8, 90), says={"danke": ["Danke … mein Rad hat gewonnen, ich nicht.", "Du hast mir das Leben gerettet. Oder zumindest das Knie."], "anruf": ["Danke für den Anruf. Ich zähle solange die Tauben."]})],
      [[[0, "Hallo? Kann mir jemand helfen?"]], [[0, "Ich glaube, mein Bein zeigt in die falsche Richtung."]]])
event("geldsack", [role("Glückspilz", "influencer", STREET, ["Sammelt Geld ein"], (-0.8, 1.6, 200), says={}), role("Glückspilz", "nerd", NICE, ["Sammelt Geld ein"], (0.9, 1.4, 170), says={}, maybe=.7)],
      [[[0, "Da ist ein Geldsack vom Laster gefallen! Das ist kein Diebstahl, das ist Physik!"]], [[0, "Einer für mich, noch einer für mich …"]]])
event("haendler", [role("Mann mit langem Mantel", "prophet", ["leather_jacket", "county_blazer"], ["Schaut sich um", "Verhandelt"], (0, 0.6, 0), head=["fedora"], says={"kauf": ["Du hast mich nie gesehen.", "Gute Wahl. Keine Rückgabe."]})],
      [[[0, "Psst. Du siehst aus wie jemand mit Geschmack."]], [[0, "Nur heute, nur hier, nur mit Bargeld."]]])
event("wettlauf", [role("Läuferin", "frau_2", ["red_track_jacket", "white_tee"], ["Dehnt sich"], (0, 1.2, 0), pants=["track_pants"], shoes="red_sneakers", head=["", "red_cap"], says={"los": ["Auf die Plätze, fertig, los!"], "sieg": ["Schneller geworden? Nein? Ich schon.", "Danke fürs Mitlaufen. Und für das Geld."], "pleite": ["Respekt! Hier ist dein Gewinn.", "Du hast doch Räder unter den Schuhen!"]})],
      [[[0, "Wer zuerst am Ziel ist! Traust du dich?"]], [[0, "Fünfzig Dollar, dass du mich nicht kriegst."]]])
event("katze", [role("Katzenbesitzer", "mann_2", NICE, ["Sucht die Katze"], (0, 1.2, 0), says={"danke": ["Horst! Da bist du ja! Danke, danke, danke!", "Er tut so, als wäre nichts gewesen. Danke dir!"], "bitte": ["Meine Katze Horst ist weg! Er hockt bestimmt hier in einer der Gassen."]})],
      [[[0, "Hoooorst! Leberwurst!"]], [[0, "Hast du eine Katze gesehen? Guckt beleidigt, heißt Horst."]]])
# ------------------------------------------------------------------ Gesprächspartner in Neben- und Beziehungsquests (county_quests.gd)
def witness(key, title, voice, shirts, *lines):
    scene("st_" + key, "", 0, [role(title, voice, shirts, ["Wartet"], (0, 0.8, 0), head=[""])], [[[0, s]] for s in lines], event=True)
witness("zeuge", "Zeuge", "mann_2", NICE, "Zwei Typen, ein Sack, und es roch wunderbar. Die sind da rüber, in die nächste Gasse.")
witness("bastler", "Bastler", "mann_1", WORK, "Der Siebzehner? Den habe ich beim Rad reparieren liegen lassen. Zwei Gassen weiter.")
witness("traeumer", "Spaziergänger", "prophet", NICE, "Ein Knopf, ja. Er hat mich angesehen. Er liegt noch da hinten.")
witness("orakel", "Frau mit den Tauben", "granny", OLD, "Der Mond? Den hat die große Taube. Sie lässt immer alles am selben Ort fallen.")
witness("kundin", "Betrogene Kundin", "frau_1", NICE, "Der Diamant ist beim Abwaschen aufgegangen! Die stehen gleich um die Ecke und verkaufen weiter.")
witness("bekannter", "Alter Bekannter", "bande_1", ["leather_jacket"], "Ach, schickt man jetzt Boten? Na gut. Dann reden meine Freunde mit dir.")
witness("finder", "Finder", "mann_2", NICE, "Das Ding hat mir Glück gebracht, aber es gehört mir nicht. Es liegt dort, wo die Wäsche hängt.")
witness("gekraenkt", "Gekränkte Person", "frau_2", NICE, "Nach all den Jahren … Sag, es ist vergeben. Aber die Blumen will ich trotzdem sehen.")
S["ev_schlaeger"] = dict(themes=[], weight=0, event=True, prop="", when="", talk=[], roles=[
    role("Schläger", v, ["black_hoodie", "leather_jacket", "track_jacket"], ["Lauert"], at, head=["black_cap", "beanie"], criminal=True, says={"los": t}) for v, at, t in
    (("bande_1", (-0.9, 1.2, 20), ["Falsche Gasse, Freundchen."]), ("bande_2", (0.8, 1.0, -20), ["Den kaufen wir uns!"]), ("bande_3", (0.0, 2.0, 0), ["Jetzt gibt es Ärger!"]))])
# ------------------------------------------------------------------ Unterstadt (county_undercity.gd): Händler, Ring, Leute
def under(key, title, voice, shirts, acts, gruss, kauf=(), head=("",), **more):
    S["un_" + key] = dict(themes=[], weight=0, event=True, prop="", when="", talk=[], roles=[role(title, voice, shirts, acts, (0, 0, 0), head=list(head), says={"gruss": list(gruss), "kauf": list(kauf)}, **more)])
under("waffen", "Händler für Lautes", "bande_1", ["leather_jacket"], ["Preist an", "Schaut sich um"], ["Hier unten fragt keiner nach dem Papier.", "Alles geprüft. Von jemandem, den es nicht mehr gibt.", "Willkommen in der Unterstadt. Fass nichts an, was tickt."], ["Du warst nie hier. Ich auch nicht.", "Feine Wahl. Nicht ans Ohr halten."], ("beanie",))
under("stoffe", "Schneiderin der Nacht", "frau_2", ["burgundy_tee"], ["Preist an", "Hört zu"], ["Neue Kleider, neues Gesicht, neues Glück.", "Das trägt oben keiner. Noch nicht."], ["Steht dir. Und falls nicht: Es ist dunkel hier."])
under("krimskrams", "Krämer", "granny", ["brown_leather_jacket"], ["Sortiert Kisten", "Preist an"], ["Verbände, Dietriche, gute Ratschläge. Zwei davon kosten Geld.", "Alles vom Dachboden. Von verschiedenen Dachböden."], ["Pass gut darauf auf, Schätzchen."], ("bucket_hat",))
under("ringrichter", "Ringrichter", "bande_2", ["white_shirt"], ["Preist an", "Schaut sich um"], ["Fäuste hoch, Einsatz auf den Tisch! Drei Kämpfe, dreimal mehr Geld!", "Waffen bleiben draußen. Zähne auch, meistens."], ["Der Kampf beginnt!", "Ruhe da hinten! Neues Frischfleisch für den Ring!", "Runde zwei! Legt eure Wetten nach!", "Runde drei! Jetzt wird es hässlich.", "Aus! Der Neue steht noch!"], ("fedora",))
under("schmuggler", "Schmuggler", "schorsch", ["olive_tee"], ["Raucht", "Schaut sich um"], ["Das Boot fährt, wenn ich pfeife. Willst du was verdienen?", "Eine Lieferung nach oben. Schnell und ohne Fragen."], ["Vier Minuten. Und nicht schütteln!", "Beste Ware vom Kanal. Riecht nur ein bisschen."], ("beanie",), beard=True)
for i, (t, v, sh, acts, lines) in enumerate([("Nachtschwärmer", "mann_1", STREET, ["Trinkt Bier", "Hört zu"], ["Oben ist es Tag? Hier unten ist es immer halb drei."]), ("Stammgast", "drunk", OLD, ["Schwankt", "Trinkt Bier"], ["Ich habe auf den Kleinen gesetzt. Der Kleine liegt schon."]),
        ("Kartenleserin", "frau_1", NICE, ["Spielt Karten"], ["Deine Zukunft? Treppe rauf, dann links."]), ("Kistenträger", "bande_3", WORK, ["Räumt auf"], ["Vorsicht, die Kiste lebt."]), ("Musiker", "prophet", ["hawaiian_shirt"], ["Singt"], ["Dieses Lied kennt oben keiner. Zu Recht."])]):
    under("gast%d" % (i + 1), t, v, sh, acts, lines)
for i, (t, v) in enumerate([("Schläfer-Schorsch", "bande_1"), ("Die Abrissbirne", "bande_2"), ("Iwan ohne Hals", "bande_3")]):
    under("boxer%d" % (i + 1), t, v, ["white_tee", "black_tee", "olive_tee"], ["Lauert"], [["Ich mach dich platt wie einen Fladen!"], ["Zahnarzt ist um die Ecke!"], ["Iwan. Hauen."]][i], pants=("track_pants",), criminal=True)
# ------------------------------------------------------------------ Anfang des Spiels (county_intro.gd)
under("fremder", "Mann im Mantel", "fremder", ["black_hoodie"], ["Wartet"], ["Guten Abend, die Herren.", "Tausend Dollar. Für den, der gleich noch steht."], ["Beeindruckend. Ich behalte dich im Auge."], ("fedora",))
under("penner", "Straßenpenner", "drunk", OLD, ["Wartet"], ["Das Geld gehört mir, Kumpel!"], ["Bleib liegen!"], ("beanie",))
json.dump(S, open(os.path.join(ROOT, "assets", "street_talk.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
print(len(S), "Szenen,", sum(len(s["talk"]) for s in S.values()), "Gespräche,", len({(s["roles"][q[0]]["voice"], q[1]) for s in S.values() for t in s["talk"] for q in t}), "Sätze")
