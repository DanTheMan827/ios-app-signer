//
//  CodesigningCert.swift
//  AppSigner
//

import Foundation

/// A codesigning identity reported by `security find-identity`.
///
/// `sha1` is what gets passed to `codesign -s`; `name` is only for display.
/// `codesign` can fail to resolve an identity by a name that contains non-ASCII
/// characters ("unknown exception"), and names are not unique.
struct CodesigningCert {
    let sha1: String
    let name: String

    /// Matches a usable identity line: `  1) <40 hex SHA-1> "<name>"`.
    /// Lines with a trailing status such as `(CSSMERR_TP_CERT_REVOKED)` do not match.
    private static let identityLinePattern = try! NSRegularExpression(
        pattern: "^\\s*\\d+\\)\\s+([0-9A-Fa-f]{40})\\s+\"(.*)\"\\s*$",
        options: [.anchorsMatchLines]
    )

    static func getCerts() -> [CodesigningCert] {
        let securityResult = Process().execute("/usr/bin/security", workingDirectory: nil, arguments: ["find-identity", "-v", "-p", "appleID"])
        let output = securityResult.output as NSString

        var certs: [CodesigningCert] = []
        for match in identityLinePattern.matches(in: securityResult.output, options: [], range: NSRange(location: 0, length: output.length)) {
            let sha1 = output.substring(with: match.range(at: 1)).uppercased()
            let name = output.substring(with: match.range(at: 2))
            if !certs.contains(where: { $0.sha1 == sha1 }) {
                certs.append(CodesigningCert(sha1: sha1, name: name))
            }
        }
        return certs.sorted { $0.name == $1.name ? $0.sha1 < $1.sha1 : $0.name < $1.name }
    }
}
