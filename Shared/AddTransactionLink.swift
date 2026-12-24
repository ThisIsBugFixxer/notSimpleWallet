import Foundation

/// The link the widget opens: notsimplewallet://add-transaction?wallet=<id>
nonisolated enum AddTransactionLink {
    private static let scheme = "notsimplewallet"
    static let host = "add-transaction"

    static func url(walletID: UUID?) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.queryItems = walletID.map {
            [URLQueryItem(name: "wallet", value: $0.uuidString)]
        }
        return components.url
    }

    static func matches(_ url: URL) -> Bool {
        url.scheme == scheme && url.host() == host
    }

    static func walletID(from url: URL) -> UUID? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == "wallet" }?
            .value
            .flatMap(UUID.init(uuidString:))
    }
}
