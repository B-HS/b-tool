import Foundation

/// Claude Code 프로필 하나. zsh 별칭의 CLAUDE_CONFIG_DIR 경로가 계정 단위가 된다.
public struct ClaudeProfile: Hashable, Sendable {
  public var name: String
  public var configDir: String

  public init(name: String, configDir: String) {
    self.name = name
    self.configDir = configDir
  }
}

/// Claude Code 프로필별 경로 계산. 캐시·delegate 파일은 configDir에서 만든 키로 분리한다.
public enum ClaudeProfilePaths {
  public static func defaultConfigDir(homeDirectory: String) -> String {
    let home = standardizedHome(homeDirectory)
    return home == "/" ? "/.claude" : home + "/.claude"
  }

  /// 빈 값은 기본 ~/.claude로, ~/·~·$HOME·${HOME} 접두사는 홈 디렉터리로 확장하고 경로를 표준화한다.
  public static func standardizeConfigDir(_ rawValue: String, homeDirectory: String) -> String {
    let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty {
      return defaultConfigDir(homeDirectory: homeDirectory)
    }
    let home = standardizedHome(homeDirectory)
    var expanded = trimmed
    if expanded == "~" {
      expanded = home
    } else if expanded.hasPrefix("~/") {
      expanded = home + String(expanded.dropFirst())
    } else if expanded == "$HOME" || expanded == "${HOME}" {
      expanded = home
    } else if expanded.hasPrefix("$HOME/") {
      expanded = home + String(expanded.dropFirst("$HOME".count))
    } else if expanded.hasPrefix("${HOME}/") {
      expanded = home + String(expanded.dropFirst("${HOME}".count))
    }
    return standardizePath(expanded)
  }

  /// 앞 '/'를 제거하고 [A-Za-z0-9._-] 외 문자를 '-'로 바꾼 48자 이하 접두사와
  /// configDir의 FNV-1a 64비트 해시 16자리를 '-'로 이어 만든 캐시 키. 접두사가 비면 "profile".
  public static func cacheKey(forConfigDir configDir: String) -> String {
    let prefix = cacheKeyPrefix(forConfigDir: configDir)
    return prefix + "-" + fnv1a64Hex(configDir)
  }

  private static func cacheKeyPrefix(forConfigDir configDir: String) -> String {
    var key = ""
    var skippingLeadingSlashes = true
    for character in configDir {
      if skippingLeadingSlashes && character == "/" {
        continue
      }
      skippingLeadingSlashes = false
      if key.count >= 48 {
        break
      }
      if isCacheKeyCharacter(character) {
        key.append(character)
      } else {
        key.append("-")
      }
    }
    return key.isEmpty ? "profile" : key
  }

  /// FNV-1a 64비트 해시를 UTF-8 바이트로 계산해 16자리 16진수로 표현한다.
  private static func fnv1a64Hex(_ value: String) -> String {
    var hash: UInt64 = 0xcbf29ce484222325
    for byte in value.utf8 {
      hash ^= UInt64(byte)
      hash = hash &* 0x100000001b3
    }
    let hex = String(hash, radix: 16)
    return String(repeating: "0", count: max(0, 16 - hex.count)) + hex
  }

  public static func cacheDirectory(base: String, configDir: String, homeDirectory: String) -> String {
    let key = cacheKey(forConfigDir: standardizeConfigDir(configDir, homeDirectory: homeDirectory))
    return trimmingTrailingSlashes(base) + "/profiles/" + key
  }

  public static func settingsFilePath(configDir: String) -> String {
    trimmingTrailingSlashes(configDir) + "/settings.json"
  }

  public static func delegateFilePath(
    helperInstallPath: String,
    configDir: String,
    homeDirectory: String
  ) -> String {
    let key = cacheKey(forConfigDir: standardizeConfigDir(configDir, homeDirectory: homeDirectory))
    return trimmingTrailingSlashes(helperInstallPath) + ".delegate." + key
  }

  public static func legacyDelegateFilePath(helperInstallPath: String) -> String {
    trimmingTrailingSlashes(helperInstallPath) + ".delegate"
  }

  public static func isDefaultConfigDir(_ configDir: String, homeDirectory: String) -> Bool {
    standardizeConfigDir(configDir, homeDirectory: homeDirectory) == defaultConfigDir(homeDirectory: homeDirectory)
  }

  private static func isCacheKeyCharacter(_ character: Character) -> Bool {
    guard let ascii = character.asciiValue else { return false }
    switch ascii {
    case UInt8(ascii: "a")...UInt8(ascii: "z"),
         UInt8(ascii: "A")...UInt8(ascii: "Z"),
         UInt8(ascii: "0")...UInt8(ascii: "9"),
         UInt8(ascii: "."),
         UInt8(ascii: "_"),
         UInt8(ascii: "-"):
      return true
    default:
      return false
    }
  }

  private static func standardizedHome(_ homeDirectory: String) -> String {
    let trimmed = homeDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
    let base = trimmed.isEmpty ? NSHomeDirectory() : trimmed
    return standardizePath(base)
  }

  private static func standardizePath(_ path: String) -> String {
    let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return "/" }
    return URL(fileURLWithPath: trimmed).standardizedFileURL.path
  }

  private static func trimmingTrailingSlashes(_ path: String) -> String {
    var result = path
    while result.count > 1 && result.hasSuffix("/") {
      result.removeLast()
    }
    return result
  }
}

/// zsh 설정의 CLAUDE_CONFIG_DIR 별칭에서 Claude Code 프로필 목록을 만든다.
public enum ClaudeProfileDiscovery {
  public static let defaultProfileName = "claude"

  /// ZDOTDIR가 비어 있으면 ~/.zshrc, ~/.zshenv, ~/.zprofile을,
  /// 설정되어 있으면 $HOME/.zshenv와 ZDOTDIR의 zsh 파일들을 중복 제거해 돌려준다.
  public static func defaultShellConfigPaths(
    homeDirectory: String,
    environment: [String: String] = ProcessInfo.processInfo.environment
  ) -> [String] {
    let trimmed = homeDirectory.trimmingCharacters(in: .whitespacesAndNewlines)
    let base = trimmed.isEmpty ? NSHomeDirectory() : trimmed
    let home = URL(fileURLWithPath: base).standardizedFileURL.path
    let zdotdirRaw = environment["ZDOTDIR"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    var paths: [String]
    if zdotdirRaw.isEmpty {
      paths = [
        home + "/.zshrc",
        home + "/.zshenv",
        home + "/.zprofile",
      ]
    } else {
      let zdotdir = ClaudeProfilePaths.standardizeConfigDir(zdotdirRaw, homeDirectory: home)
      paths = [
        home + "/.zshenv",
        zdotdir + "/.zshenv",
        zdotdir + "/.zprofile",
        zdotdir + "/.zshrc",
        zdotdir + "/.zlogin",
      ]
    }
    var seen: Set<String> = []
    return paths.filter { seen.insert($0).inserted }
  }

  /// 읽을 수 있는 설정 파일을 순서대로 파싱해 기본 프로필을 포함한 목록을 만든다.
  /// 기본 프로필 이름은 "claude"이고, alias claude가 CLAUDE_CONFIG_DIR를 정의하면 그 경로를 쓴다.
  public static func discover(
    homeDirectory: String,
    shellConfigPaths: [String],
    readFile: (String) throws -> String? = { path in
      guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
      return String(data: data, encoding: .utf8)
    }
  ) throws -> [ClaudeProfile] {
    var aliases: [ClaudeProfile] = []
    var seenFiles: Set<String> = []
    for path in shellConfigPaths where seenFiles.insert(path).inserted {
      guard let text = try readFile(path) else { continue }
      aliases.append(contentsOf: parseAliases(in: text, homeDirectory: homeDirectory))
    }
    let defaultConfigDir: String
    if let claudeAlias = aliases.first(where: { $0.name == defaultProfileName }) {
      defaultConfigDir = claudeAlias.configDir
    } else {
      defaultConfigDir = ClaudeProfilePaths.defaultConfigDir(homeDirectory: homeDirectory)
    }
    var profiles = [ClaudeProfile(name: defaultProfileName, configDir: defaultConfigDir)]
    var seenDirs: Set<String> = [defaultConfigDir]
    for alias in aliases where alias.name != defaultProfileName {
      if seenDirs.insert(alias.configDir).inserted {
        profiles.append(alias)
      }
    }
    return profiles
  }

  /// `alias <name>=...CLAUDE_CONFIG_DIR=... claude...` 형태의 줄만 프로필로 인식한다.
  public static func parseAliases(in text: String, homeDirectory: String) -> [ClaudeProfile] {
    var profiles: [ClaudeProfile] = []
    for rawLine in text.components(separatedBy: .newlines) {
      let line = rawLine.trimmingCharacters(in: .whitespaces)
      guard !line.isEmpty, !line.hasPrefix("#") else { continue }
      if let profile = parseAlias(line: line, homeDirectory: homeDirectory) {
        profiles.append(profile)
      }
    }
    return profiles
  }

  private static func parseAlias(line: String, homeDirectory: String) -> ClaudeProfile? {
    guard line.hasPrefix("alias") else { return nil }
    let afterKeyword = line.dropFirst("alias".count)
    guard let first = afterKeyword.first, first.isWhitespace else { return nil }
    let body = afterKeyword.trimmingCharacters(in: .whitespaces)
    guard let equalsIndex = body.firstIndex(of: "=") else { return nil }
    let name = String(body[..<equalsIndex]).trimmingCharacters(in: .whitespaces)
    guard isValidAliasName(name) else { return nil }
    let rawValue = body[body.index(after: equalsIndex)...].trimmingCharacters(in: .whitespaces)
    guard !rawValue.isEmpty else { return nil }
    let value = unquoteAliasValue(rawValue)
    guard let configDir = extractConfigDir(from: value, homeDirectory: homeDirectory) else { return nil }
    return ClaudeProfile(name: name, configDir: configDir)
  }

  private static func isValidAliasName(_ name: String) -> Bool {
    guard !name.isEmpty else { return false }
    let forbidden: Set<Character> = ["=", "'", "\"", "$", "/", "\\", ";", "#", "`"]
    return name.allSatisfy { !forbidden.contains($0) && !$0.isWhitespace }
  }

  /// 별칭 값에서 바깥 작은따옴표·큰따옴표를 벗긴다. 큰따옴표 안의 백슬래시 이스케이프를 처리한다.
  private static func unquoteAliasValue(_ raw: String) -> String {
    let trimmed = raw.trimmingCharacters(in: .whitespaces)
    if trimmed.hasPrefix("'") {
      let rest = trimmed.dropFirst()
      if let end = rest.firstIndex(of: "'") {
        return String(rest[..<end])
      }
      return String(rest)
    }
    if trimmed.hasPrefix("\"") {
      var result = ""
      var escaped = false
      for character in trimmed.dropFirst() {
        if escaped {
          result.append(character)
          escaped = false
        } else if character == "\\" {
          escaped = true
        } else if character == "\"" {
          break
        } else {
          result.append(character)
        }
      }
      return result
    }
    var result = trimmed
    if let commentRange = result.range(of: " #") {
      result = String(result[..<commentRange.lowerBound])
    }
    return result.trimmingCharacters(in: .whitespaces)
  }

  private static func extractConfigDir(from value: String, homeDirectory: String) -> String? {
    let assignment = "CLAUDE_CONFIG_DIR="
    guard let assignmentRange = value.range(of: assignment) else { return nil }
    if assignmentRange.lowerBound != value.startIndex {
      let previous = value[value.index(before: assignmentRange.lowerBound)]
      if !previous.isWhitespace && previous != "'" && previous != "\"" {
        return nil
      }
    }
    let afterAssignment = value[assignmentRange.upperBound...]
    let parsed = readShellToken(afterAssignment)
    let rawDir = parsed.token.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !rawDir.isEmpty else { return nil }
    guard invokesClaude(parsed.remainder) else { return nil }
    return ClaudeProfilePaths.standardizeConfigDir(rawDir, homeDirectory: homeDirectory)
  }

  private static func readShellToken(_ text: Substring) -> (token: String, remainder: String) {
    guard let first = text.first else { return ("", "") }
    if first == "\"" || first == "'" {
      let quote = first
      var token = ""
      var index = text.index(after: text.startIndex)
      var escaped = false
      while index < text.endIndex {
        let character = text[index]
        if quote == "\"" && escaped {
          token.append(character)
          escaped = false
        } else if quote == "\"" && character == "\\" {
          escaped = true
        } else if character == quote {
          let remainder = String(text[text.index(after: index)...])
          return (token, remainder)
        } else {
          token.append(character)
        }
        index = text.index(after: index)
      }
      return (token, "")
    }
    var token = ""
    var remainderStart = text.endIndex
    var index = text.startIndex
    while index < text.endIndex {
      let character = text[index]
      if character.isWhitespace || character == ";" {
        remainderStart = index
        break
      }
      token.append(character)
      index = text.index(after: index)
    }
    let remainder = remainderStart < text.endIndex ? String(text[remainderStart...]) : ""
    return (token, remainder)
  }

  /// CLAUDE_CONFIG_DIR 할당 뒤의 명령에서 claude 실행을 찾는다.
  private static func invokesClaude(_ remainder: String) -> Bool {
    let trimmed = remainder.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return false }
    let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ";|&"))
    for rawToken in trimmed.components(separatedBy: separators) {
      let token = rawToken.trimmingCharacters(in: CharacterSet(charactersIn: "'\""))
      if token == "claude" || token.hasSuffix("/claude") {
        return true
      }
    }
    return false
  }
}
