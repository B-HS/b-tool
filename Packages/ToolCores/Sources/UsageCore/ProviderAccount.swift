import Foundation

/// 사용자가 등록한 계정 하나. 비밀값은 담지 않고 비밀 아닌 옵션만 보관한다.
public struct ProviderAccount: Identifiable, Hashable, Codable, Sendable {
  public var id: AccountID
  public var providerID: ProviderID
  public var label: String
  public var options: [String: String]
  public var isEnabled: Bool
  public var createdAt: Date

  public init(
    id: AccountID = AccountID(),
    providerID: ProviderID,
    label: String,
    options: [String: String] = [:],
    isEnabled: Bool = true,
    createdAt: Date = Date()
  ) {
    self.id = id
    self.providerID = providerID
    self.label = label
    self.options = options
    self.isEnabled = isEnabled
    self.createdAt = createdAt
  }
}

/// Provider fetch에 넘기는 비밀값 묶음. 로그·설명 출력에서 값이 드러나지 않게 가린다.
public struct AccountCredentials: Equatable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
  private var values: [String: String]

  public init(_ values: [String: String] = [:]) {
    self.values = values.filter { !$0.value.isEmpty }
  }

  public subscript(key: String) -> String? {
    get { values[key] }
    set {
      if let newValue, !newValue.isEmpty {
        values[key] = newValue
      } else {
        values.removeValue(forKey: key)
      }
    }
  }

  public var keys: [String] {
    values.keys.sorted()
  }

  public var isEmpty: Bool {
    values.isEmpty
  }

  public func value(for key: String) -> String? {
    values[key]
  }

  public func merging(_ other: AccountCredentials) -> AccountCredentials {
    var merged = values
    for key in other.keys {
      merged[key] = other[key]
    }
    return AccountCredentials(merged)
  }

  public var description: String {
    "AccountCredentials(keys: \(keys))"
  }

  public var debugDescription: String {
    description
  }
}
