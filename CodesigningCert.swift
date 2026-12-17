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

    /// Matches an identity line: `  1) <40 hex SHA-1> "<name>" (<optional status>)`.
    /// With the `appleID` policy every line carries a status such as `(Missing required extension)`.
    private static let identityLinePattern = try! NSRegularExpression(
        pattern: "^\\s*\\d+\\)\\s+([0-9A-Fa-f]{40})\\s+\"(.*)\"(?:\\s+\\((.*)\\))?\\s*$",
        options: [.anchorsMatchLines]
    )

    /// Statuses of identities that can never sign. Other statuses (e.g. `CSSMERR_TP_NOT_TRUSTED`
    /// for a missing intermediate certificate) are kept, as they may be fixable.
    private static let unusableStatuses = ["CSSMERR_TP_CERT_REVOKED", "CSSMERR_TP_CERT_EXPIRED"]

    static func getCerts() -> [CodesigningCert] {
        let securityResult = Process().execute("/usr/bin/security", workingDirectory: nil, arguments: ["find-identity", "-v", "-p", "appleID"])
        return parse(securityResult.output)
    }

    /// Parses the output of `security find-identity`.
    static func parse(_ findIdentityOutput: String) -> [CodesigningCert] {
        let output = findIdentityOutput as NSString

        var certs: [CodesigningCert] = []
        for match in identityLinePattern.matches(in: findIdentityOutput, options: [], range: NSRange(location: 0, length: output.length)) {
            let sha1 = output.substring(with: match.range(at: 1)).uppercased()
            let name = output.substring(with: match.range(at: 2))
            let statusRange = match.range(at: 3)
            let status = statusRange.location == NSNotFound ? "" : output.substring(with: statusRange)
            if unusableStatuses.contains(where: { status.contains($0) }) {
                continue
            }
            if !certs.contains(where: { $0.sha1 == sha1 }) {
                certs.append(CodesigningCert(sha1: sha1, name: name))
            }
        }
        return certs.sorted { $0.name == $1.name ? $0.sha1 < $1.sha1 : $0.name < $1.name }
    }
}
