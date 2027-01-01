import Foundation

/// UI가 직접 이미지 포맷을 알지 않아도 아이콘을 그릴 수 있게 하는 추상 아이콘 참조.
/// 새 아이콘 소스(원격 URL, 템플릿, 이모지 대체 등)를 추가할 때 렌더러만 확장하면 된다.
public enum IconSource: Hashable, Codable, Sendable {
  case symbol(String)
  case asset(String)
  case monogram(String)
}
