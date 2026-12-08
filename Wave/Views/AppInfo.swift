import SwiftUI

/// All information om appen, visas inne i appen (ingen webbläsare)
enum AppInfo {
    static let about: [(String, String)] = [
        ("Vad är Athena?", "Athena är en app för poddar och ljudböcker. Upptäck nya poddar, följ dem du gillar, lyssna på ljudböcker och fortsätt alltid där du slutade. Appen är gratis, du behöver inget konto och det finns ingen reklam."),
        ("Det här kan du göra", "• Hem visar nya avsnitt från poddarna du följer, det du har börjat lyssna på och vad som är populärt i Athena.\n• Podcast och Ljudböcker har sök, utvalda, topplistor, det senaste och kategorier.\n• Bibliotek samlar din kö, sparade avsnitt, nedladdningar och historik.\n• Spelaren har hastighet, sovtimer, hoppa fram och tillbaka, kö och delning.\n• Ladda ner avsnitt och lyssna utan internet.\n• Exportera poddarna du följer som en OPML-fil och ta med dem till en annan app."),
        ("Så fungerar det", "Athena har en katalog med poddar och ljudböcker som väljs ut av oss. Avsnitten spelas direkt från poddarnas och ljudböckernas egna flöden (RSS), så de kommer alltid från upphovsmännen själva. Nya avsnitt hämtas när du öppnar appen eller drar nedåt för att uppdatera."),
        ("Ljudböcker", "Ljudböckerna visas i kapitelordning från början. Många ljudböcker kommer från LibriVox, där frivilliga läser in böcker som är fria att lyssna på (public domain)."),
        ("Upphovsrätt", "Poddarna och ljudböckerna tillhör sina upphovsmän. Athena lagrar inga ljudfiler, utan spelar dem från upphovsmännens egna flöden. Omslagen visas i mindre storlek via bildtjänsten wsrv.nl så att de laddar snabbare. Vill du att en podd eller ljudbok ska tas bort ur Athena, kontakta oss så gör vi det."),
        ("Tack", "Athena är byggt med Swift och SwiftUI på iPhone och Kotlin och Jetpack Compose på Android. Katalogen ligger hos Supabase.")
    ]
    static let privacy: [(String, String)] = [
        ("Kort sagt", "Athena samlar inte in några personuppgifter. Allt du gör i appen stannar på din telefon."),
        ("Inget konto", "Du behöver inget konto för att använda Athena. Appen frågar inte efter e-post, telefonnummer eller annat som kan identifiera dig. Namnet du kan skriva in visas bara i din egen app."),
        ("Det som sparas på telefonen", "Vilka poddar och ljudböcker du följer, var du är i ett avsnitt, din kö, sparade och nedladdade avsnitt, din historik och dina inställningar sparas bara på din egen telefon. Inget av det skickas till oss. Tar du bort appen, eller väljer Återställ appen i inställningarna, försvinner allt."),
        ("Ingen reklam och ingen spårning", "Appen har ingen reklam och inga verktyg för statistik, analys eller spårning. Vi vet inte vem som använder appen eller vad du lyssnar på."),
        ("Vad appen hämtar från internet", "Appen hämtar listan över poddar och ljudböcker från vår katalog hos Supabase, avsnitten från poddarnas egna flöden och omslagen via bildtjänsten wsrv.nl. Som vid all trafik på internet kan dessa tjänster se din telefons IP-adress när den hämtar något, men vi samlar inte in den och använder den inte till något."),
        ("Admin", "Bara de som sköter katalogen loggar in, med ett adminkonto. Deras e-postadress används enbart för inloggningen."),
        ("Barn", "Athena samlar inte in uppgifter om någon, och därför inte heller om barn."),
        ("Ändringar", "Ändras policyn uppdaterar vi den här texten i appen. Senast uppdaterad 8 december 2026.")
    ]
    static let terms: [(String, String)] = [
        ("Användning", "Athena är gratis att använda för att lyssna på poddar och ljudböcker för eget bruk."),
        ("Innehållet", "Poddarna och ljudböckerna görs av andra och tillhör sina upphovsmän. Vi ansvarar inte för vad som sägs i dem. Om något innehåll är olämpligt eller inte borde finnas i Athena, kontakta oss så tittar vi på det."),
        ("Tillgänglighet", "Vi försöker hålla appen och katalogen igång, men kan inte lova att allt alltid fungerar. Ett flöde kan till exempel sluta fungera om upphovsmannen tar bort det."),
        ("Ändringar", "Appen och de här villkoren kan ändras. Senast uppdaterade 8 december 2026.")
    ]
    static let contact: [(String, String)] = [
        ("Hör av dig", "Har du hittat ett fel, har en idé eller vill tipsa om en podd eller ljudbok som borde finnas i Athena? Vill du som upphovsman att något tas bort? Hör av dig så svarar vi så snart vi kan."),
        ("Så når du oss", "Skriv till oss på projektets sida på GitHub, under Issues:\ngithub.com/Daniel-ape/podcast-app/issues\n\nDu kan kopiera adressen med knappen nedan."),
        ("Hemsida", "daniel-ape.github.io/podcast-app")
    ]
    static let contactAddress = "https://github.com/Daniel-ape/podcast-app/issues"
}

/// En sida med rubriker och text, t.ex. integritetspolicyn. Har samma bakåtknapp som inställningarna.
struct InfoPage: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let sections: [(String, String)]
    var copyText: String? = nil
    @State private var copied = false

    var body: some View {
        List {
            ForEach(Array(sections.enumerated()), id: \.offset) { _, s in
                Section(I18n.t(s.0)) {
                    Tx(s.1).font(.subheadline).textSelection(.enabled)
                }
                .listRowBackground(Theme.card)
            }
            if let copyText {
                Section {
                    Button {
                        UIPasteboard.general.string = copyText
                        copied = true
                    } label: {
                        Label(copied ? "Kopierad" : "Kopiera adressen", systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                }
                .listRowBackground(Theme.card)
            }
        }
        .tint(Theme.accent)
        .scrollContentBackground(.hidden)
        .background(ScreenBackground())
        .navigationTitle(I18n.t(title))
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: { Image(systemName: "chevron.left").fontWeight(.semibold) }
                    .accessibilityLabel("Tillbaka")
            }
        }
    }
}
