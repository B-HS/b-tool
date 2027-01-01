import Foundation

public enum CredentialValidation {
  public static func validate(
    account: ProviderAccount,
    credentials: AccountCredentials,
    descriptor: ProviderDescriptor
  ) throws {
    for field in descriptor.credentialFields where field.isRequired {
      guard descriptor.isVisible(field, in: account) else { continue }
      let hasValue: Bool
      if field.isSecret {
        hasValue = !(credentials[field.id] ?? "").isEmpty
      } else {
        hasValue = !descriptor.resolvedOption(field.id, in: account).isEmpty
      }
      if !hasValue {
        throw UsageProviderError.configuration(String(localized: "필수 항목이 비어 있습니다: \(field.title)"))
      }
    }
  }
}
