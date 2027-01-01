import Foundation

/// Provider의 정적 메타데이터. UsageProvider와 UI가 이 값만으로 표시와 계정 폼을 구성한다.
public struct ProviderDescriptor: Identifiable, Hashable, Sendable {
  public let id: ProviderID
  public let displayName: String
  public let summary: String
  public let icon: IconSource
  public let tint: RGBAColor
  public let credentialFields: [CredentialFieldSpec]
  public let documentationURL: URL?

  public init(
    id: ProviderID,
    displayName: String,
    summary: String,
    icon: IconSource,
    tint: RGBAColor,
    credentialFields: [CredentialFieldSpec],
    documentationURL: URL? = nil
  ) {
    self.id = id
    self.displayName = displayName
    self.summary = summary
    self.icon = icon
    self.tint = tint
    self.credentialFields = credentialFields
    self.documentationURL = documentationURL
  }

  public var secretFieldIDs: [String] {
    credentialFields.filter(\.isSecret).map(\.id)
  }

  public var optionFieldIDs: [String] {
    credentialFields.filter(\.isOptionField).map(\.id)
  }
}
