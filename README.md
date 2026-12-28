# FastFishing 2.1 iPhonelle

[Lataa FastFishing.ipa](https://github.com/zcvrdm77fr-dotcom/kalakello/releases/latest/download/FastFishing.ipa) · [Julkaisut ja SHA256](https://github.com/zcvrdm77fr-dotcom/kalakello/releases) · [Verkkopalvelu](https://fastfishin.com/)

Sovellus vaatii iOS 17:n tai uudemman. GitHubin IPA on allekirjoittamaton. Valitse se omassa asennusohjelmassasi, esimerkiksi iloaderissa, ja allekirjoita omalla Apple-tililläsi. Säilytä sama Apple-tili ja sama sovellustunniste kuin edellisessä asennuksessa. Varmuuskopioi iPhone ja päivitä vanhan päälle. Sovelluksen poistaminen voi hävittää paikallisen saaliskirjan.

## Etusivun neljä toimintoa

- **Syvyydet** avaa MapKit-kartan. Valitse Meri tai Järvet. Napauta kohtaa tai siirrä ristikkoa. Merellä syvyydet ovat arvioita, järvellä näytetään aineiston syvyysväli. Malli ei yhdistä käyriä puuttuvien ruutujen tai maan yli. Kartta vaatii verkkoyhteyden. Käytettävissä myös Kartta-välilehden tasovalikosta.
- **Kalakisa** käyttää nykyistä kilpailupalvelua SwiftUI-näkymistä. Kirjaudu Saalisvirran tunnuksella erikseen. Luo kisa, ajasta se tarvittaessa, jaa kutsu tai liitä kaverin kutsulinkki. Lähetä saalis käsin, tuo oman kirjan mitat tai valitse sopiva Saalisvirran julkaisu. Tulokset päivittyvät avoimessa kisassa 30 sekunnin välein. Omista kirjauksista ei lähetetä sijaintia tai muistiinpanoja.
- **Jarijahti** on IPA:an pakattu offline-peli. Pelin mukana tulevat pelimoottori, piirtokoodi, hahmo, kauppa ja viisi paikkaa. Paikallinen WebKit-pelinäkymä ei lataa palvelimelta sisältöä. Ennätykset ja tallennukset säilyvät tässä sovelluksessa. Laitepelin tuloksia ei lähetetä verkkoon.
- **Pilkki** näyttää talvikalastuksen 12 tuntia ja parhaan kahden tunnin jakson viidelle lajille. Reikäkartassa voi tallentaa reiän, lähtöpaikan, mitatun syvyyden ja muistiinpanot. Kalakuvake lisää saaliin valitun reiän sijainnilla. Pilkkipisteet eivät mittaa jään kantavuutta.

## Käyttö

- **Keli** näyttää neljän lajin pisteet, tuulen, puuskat, sateen, paineen, auringon ja kuun. Valitse paikka ja laji. Rajaa lähtöaika ja reissun kesto liukusäädinkuvakkeesta. Tallenna suosikkipaikkoja ja vertaa paikkavalikosta jopa neljän paikan kalakeliä. Avaa viikon päivä, valitse tunti ja katso viehevinkki. Reissun jakaminen sisältää paikan nimen.
- **Kartta** sisältää 1 610 kalapaikkaa ja 423 veneenlaskupistettä. Valitse näkyvät tasot. Siirrä ristikko kartalle ja valitse Merkitse tai Mittaa. Etäisyys on linnuntietä. Paikat ovat suuntaa antavia. Tarkista käyttöoikeudet ja luvat erikseen. Karttaa ei ole tarkoitettu navigointiin.
- **Kirja** tallentaa omat saaliit kuvineen paikallisesti. Rajaa lajin ja vuoden mukaan tai etsi paikkaa, viehettä ja muistiinpanoja. Avaa merkintä muokataksesi sitä. Tekstijaosta jätetään sijainti pois.
- **Virta** näyttää julkisia saaliita. Saalisvirtaan julkaiseminen ja sen tilinhallinta käyttävät sovelluksen sisäistä verkkonäkymää. Saaliskirjaa ei synkronoida tai julkaista automaattisesti.
- **Lisää** sisältää palvelut ja muistutukset. Valitse pisteraja ja ennakko (15–120 min). Ilmoitukset ovat paikallisia. Sovellus ajastaa niitä kolmen parhaan lähekkäin menemättömän jakson perusteella seuraaville 48 tunnille. Avaa sovellus päivittäin. Ennuste päivittyy käytössä noin 15 minuutin välein ja vetämällä alas. Yhteyden katketessa enintään kuusi tuntia vanha ennuste merkitään erikseen.

Kalakelipisteet vertailevat olosuhteita. Ne eivät ennusta saaliin todennäköisyyttä tai vesillä liikkumisen turvallisuutta.

## Lähteet

- [EMODnet Bathymetry](https://emodnet.ec.europa.eu/en/bathymetry) / Euroopan unioni, DTM 2024 ja WMS. Syvyyskäyrät on laskettu korkeusmallista. [Suomen ympäristökeskus](https://ckan.ymparisto.fi/dataset/jarvien-ja-jokien-syvyysaineisto), järvien ja jokien syvyysaineisto. [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- Jarijahti on sovitettu [FastFishingin omasta pelistä](https://github.com/zcvrdm77fr-dotcom/fastifish/tree/66c908b3ec94ff4ae9d215541e029727bcdd7afc/peli). Laitetallennus, äänitehosteet ja verkkoyhteydet on mukautettu iOS-versioon. Lilita One- ja Nunito-kirjasinten lisenssit ovat pelitiedoston lopussa.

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
