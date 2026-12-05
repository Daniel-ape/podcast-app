import Foundation

/// Koppling till databasen (Supabase).
/// Fyll i från Supabase: Project Settings → API → Project URL och anon public key.
/// Nyckeln är offentlig och får ligga här; säkerheten sköts av reglerna i databasen.
enum Config {
    static let supabaseURL = "https://hcxidbytynwzjyzycvps.supabase.co"
    static let supabaseKey = "sb_publishable_fRERoC8qrckTg2DGNn1i0w_2wT7vmrp"
}
