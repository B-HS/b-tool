import Foundation

public struct FieldChoice: Hashable, Sendable {
  public let value: String
  public let title: String

  public init(value: String, title: String) {
    self.value = value
    self.title = title
  }
}

public enum FieldInputKind: Hashable, Sendable {
  case secret
  case text
  case filePath
  case choice([FieldChoice])
}

/// 다른 옵션 필드의 값에 따라 필드 표시 여부를 정한다.
public struct FieldCondition: Hashable, Sendable {
  public let fieldID: String
  public let allowedValues: [String]

  public init(fieldID: String, allowedValues: [String]) {
    self.fieldID = fieldID
    self.allowedValues = allowedValues
  }

  public func isSatisfied(options: [String: String], defaultValue: String?) -> Bool {
    let raw = options[fieldID]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let actual = raw.isEmpty ? (defaultValue ?? "") : raw
    return allowedValues.contains(actual)
  }
}

/// Provider가 계정 UI에 요구하는 입력 필드 설명. UI는 이 스키마로 폼을 동적으로 만든다.
public struct CredentialFieldSpec: Identifiable, Hashable, Sendable {
  public let id: String
  public let title: String
  public let kind: FieldInputKind
  public let isRequired: Bool
  public let placeholder: String?
  public let help: String?
  public let defaultValue: String?
  public let visibleWhen: FieldCondition?

  public init(
    id: String,
    title: String,
    kind: FieldInputKind,
    isRequired: Bool = true,
    placeholder: String? = nil,
    help: String? = nil,
    defaultValue: String? = nil,
    visibleWhen: FieldCondition? = nil
  ) {
    self.id = id
    self.title = title
    self.kind = kind
    self.isRequired = isRequired
    self.placeholder = placeholder
    self.help = help
    self.defaultValue = defaultValue
    self.visibleWhen = visibleWhen
  }

  public var isSecret: Bool {
    if case .secret = kind { return true }
    return false
  }

  public var isOptionField: Bool {
    !isSecret
  }

  public var choices: [FieldChoice] {
    if case .choice(let choices) = kind { return choices }
    return []
  }
}

public extension ProviderDescriptor {
  func field(id: String) -> CredentialFieldSpec? {
    credentialFields.first { $0.id == id }
  }

  func defaultValue(forField id: String) -> String? {
    field(id: id)?.defaultValue
  }

  func resolvedOption(_ id: String, in account: ProviderAccount) -> String {
    let raw = account.options[id]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if !raw.isEmpty { return raw }
    return defaultValue(forField: id) ?? ""
  }

  func isVisible(_ field: CredentialFieldSpec, in account: ProviderAccount) -> Bool {
    guard let condition = field.visibleWhen else { return true }
    return condition.isSatisfied(
      options: account.options,
      defaultValue: defaultValue(forField: condition.fieldID)
    )
  }

  func visibleFields(for account: ProviderAccount) -> [CredentialFieldSpec] {
    credentialFields.filter { isVisible($0, in: account) }
  }
}
