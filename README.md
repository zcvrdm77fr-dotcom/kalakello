# FastFishing 2.0 iPhonelle

[Lataa FastFishing.ipa](https://github.com/zcvrdm77fr-dotcom/kalakello/releases/latest/download/FastFishing.ipa) · [Julkaisut ja SHA256](https://github.com/zcvrdm77fr-dotcom/kalakello/releases) · [Verkkopalvelu](https://fastfishin.com/)

Sovellus vaatii iOS 17:n tai uudemman. GitHubin IPA on allekirjoittamaton. Valitse se omassa asennusohjelmassasi, esimerkiksi iloaderissa, ja allekirjoita omalla Apple-tililläsi. Säilytä sama Apple-tili ja sama sovellustunniste kuin edellisessä asennuksessa. Varmuuskopioi iPhone ja päivitä vanhan päälle. Sovelluksen poistaminen voi hävittää paikallisen saaliskirjan.

## Käyttö

- **Keli** näyttää neljän lajin pisteet, tuulen, puuskat, sateen, paineen, auringon ja kuun. Valitse paikka ja laji. Rajaa lähtöaika ja reissun kesto liukusäädinkuvakkeesta. Tallenna suosikkipaikkoja ja vertaa paikkavalikosta jopa neljän paikan kalakeliä. Avaa viikon päivä, valitse tunti ja katso viehevinkki. Reissun jakaminen sisältää paikan nimen.
- **Kartta** sisältää 1 610 kalapaikkaa ja 423 veneenlaskupistettä. Valitse näkyvät tasot. Siirrä ristikko kartalle ja valitse Merkitse tai Mittaa. Etäisyys on linnuntietä. Paikat ovat suuntaa antavia. Tarkista käyttöoikeudet ja luvat erikseen. Karttaa ei ole tarkoitettu navigointiin.
- **Kirja** tallentaa omat saaliit kuvineen paikallisesti. Rajaa lajin ja vuoden mukaan tai etsi paikkaa, viehettä ja muistiinpanoja. Avaa merkintä muokataksesi sitä. Tekstijaosta jätetään sijainti pois.
- **Virta** näyttää julkisia saaliita. Kirjautuminen, julkaisu, Kalakisa ja Jarijahti käyttävät FastFishinin verkkopalvelua sovelluksen sisäisessä selaimessa. Saaliskirjaa ei synkronoida tai julkaista automaattisesti.
- **Lisää** sisältää palvelut ja muistutukset. Valitse pisteraja ja ennakko (15–120 min). Ilmoitukset ovat paikallisia. Sovellus ajastaa niitä kolmen parhaan lähekkäin menemättömän jakson perusteella seuraaville 48 tunnille. Avaa sovellus päivittäin. Ennuste päivittyy käytössä noin 15 minuutin välein ja vetämällä alas. Yhteyden katketessa enintään kuusi tuntia vanha ennuste merkitään erikseen.

Kalakelipisteet vertailevat olosuhteita. Ne eivät ennusta saaliin todennäköisyyttä tai vesillä liikkumisen turvallisuutta.

## Lähteet

- [Open-Meteo](https://open-meteo.com/) toimittaa ennusteen. Apple Maps tarjoaa pohjakartan ja paikkahaun.
- Kalapaikat © [OpenStreetMap-tekijät](https://www.openstreetmap.org/copyright), ODbL.
- Veneenlaskupisteet © [Jyväskylän yliopisto / LIPAS](https://www.lipas.fi/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). FastFishinin 24.12.2026 aineistosta sovelluksen muotoon muunnetut 423 pistettä edustavat 421 kohdetta. Piste voi osoittaa satamaan. Tarkista luiskan sijainti ja maksut etukäteen.
- [Kalastusrajoitukset](https://www.kalastusrajoitukset.fi/)

## Kehitys

SwiftUI, MapKit ja SwiftData. Sovellustunniste on fi.kalakello.app. Xcode-projekti luodaan XcodeGenillä. Swift-paketin testit kattavat laskentaytimen.

~~~sh
swift test
brew install xcodegen
xcodegen generate
open FastFishing.xcodeproj
~~~

Valitse Xcodessa Kalakello-skeema ja oma allekirjoitustiimi. GitHub Actionsin iPhone-työnkulku testaa ytimen ja rakentaa arm64-laitesovelluksen. Onnistuneesta main-haaran koonnista julkaistaan IPA ja SHA256.txt. TestFlight on erillinen käsin käynnistettävä työnkulku ja vaatii omat Apple-tunnisteet.
