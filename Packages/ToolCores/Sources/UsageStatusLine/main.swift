import Foundation
import UsageCore

func numberValue(_ value: Any?) -> Double? {
  if let number = value as? NSNumber {
    return number.doubleValue
  }
  if let text = value as? String {
    return Double(text)
  }
  return nil
}

func resolveDelegatePath(configDir: String, homeDirectory: String) -> String? {
  let environment = ProcessInfo.processInfo.environment
  if let override = environment["USAGER_CLAUDE_STATUSLINE_DELEGATE"], !override.isEmpty {
    return override
  }
  let standardInstallPath = homeDirectory + "/Library/Application Support/Usager/bin/usager-statusline"
  // 레거시 delegate 파일은 기본 프로필에만 폴백한다. 비기본 프로필이 기본 프로필의 명령을 실행하면 안 된다.
  let usesLegacyDelegate = ClaudeProfilePaths.isDefaultConfigDir(configDir, homeDirectory: homeDirectory)
  var profileCandidates: [String] = []
  var legacyCandidates: [String] = []
  if let executablePath = Bundle.main.executablePath, !executablePath.isEmpty {
    profileCandidates.append(ClaudeProfilePaths.delegateFilePath(
      helperInstallPath: executablePath,
      configDir: configDir,
      homeDirectory: homeDirectory
    ))
    if usesLegacyDelegate {
      legacyCandidates.append(executablePath + ".delegate")
    }
  }
  if let argument = CommandLine.arguments.first, argument.contains("/") {
    let path = URL(fileURLWithPath: argument).standardizedFileURL.path
    profileCandidates.append(ClaudeProfilePaths.delegateFilePath(
      helperInstallPath: path,
      configDir: configDir,
      homeDirectory: homeDirectory
    ))
    if usesLegacyDelegate {
      legacyCandidates.append(path + ".delegate")
    }
  }
  profileCandidates.append(ClaudeProfilePaths.delegateFilePath(
    helperInstallPath: standardInstallPath,
    configDir: configDir,
    homeDirectory: homeDirectory
  ))
  if usesLegacyDelegate {
    legacyCandidates.append(ClaudeProfilePaths.legacyDelegateFilePath(helperInstallPath: standardInstallPath))
  }
  let fileManager = FileManager.default
  return profileCandidates.first { fileManager.fileExists(atPath: $0) }
    ?? legacyCandidates.first { fileManager.fileExists(atPath: $0) }
}

func delegateCommand(configDir: String, homeDirectory: String) -> String? {
  guard let path = resolveDelegatePath(configDir: configDir, homeDirectory: homeDirectory),
        let data = try? Data(contentsOf: URL(fileURLWithPath: path)),
        let text = String(data: data, encoding: .utf8)?
          .trimmingCharacters(in: .whitespacesAndNewlines),
        !text.isEmpty else {
    return nil
  }
  return text
}

/// 기존 statusLine 명령을 같은 stdin JSON으로 실행해 stdout을 그대로 돌려준다.
/// 실패하거나 출력이 없으면 nil을 돌려주고 헬퍼 기본 요약을 출력한다.
func runDelegate(_ command: String, input: Data) -> Data? {
  let process = Process()
  process.executableURL = URL(fileURLWithPath: "/bin/sh")
  process.arguments = ["-c", command]
  let stdinPipe = Pipe()
  let stdoutPipe = Pipe()
  process.standardInput = stdinPipe
  process.standardOutput = stdoutPipe
  process.standardError = FileHandle.standardError
  do {
    try process.run()
  } catch {
    return nil
  }
  if !input.isEmpty {
    stdinPipe.fileHandleForWriting.write(input)
  }
  try? stdinPipe.fileHandleForWriting.close()
  let output = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  return process.terminationStatus == 0 ? output : nil
}

let inputData = FileHandle.standardInput.readDataToEndOfFile()
let object: [String: Any]? = {
  guard !inputData.isEmpty,
        let rawObject = try? JSONSerialization.jsonObject(with: inputData),
        let dictionary = rawObject as? [String: Any] else {
    return nil
  }
  return dictionary
}()

let environment = ProcessInfo.processInfo.environment
let rawHome = environment["HOME"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
let homeDirectory = rawHome.isEmpty
  ? NSHomeDirectory()
  : URL(fileURLWithPath: rawHome).standardizedFileURL.path
let configDir = ClaudeProfilePaths.standardizeConfigDir(
  environment["CLAUDE_CONFIG_DIR"] ?? "",
  homeDirectory: homeDirectory
)

if let object {
  let fileManager = FileManager.default
  let cacheBase = environment["USAGER_CLAUDE_STATUSLINE_DIR"].flatMap { $0.isEmpty ? nil : $0 }
    ?? (homeDirectory + "/Library/Application Support/Usager/claude-statusline")
  let directory = ClaudeProfilePaths.cacheDirectory(
    base: cacheBase,
    configDir: configDir,
    homeDirectory: homeDirectory
  )

  let rawSessionID = (object["session_id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
  let fallbackID = rawSessionID.isEmpty ? "session" : rawSessionID
  let sanitized: [Character] = fallbackID.map { character in
    if character.isLetter || character.isNumber || character == "-" || character == "_" {
      return character
    }
    return "-"
  }
  let sessionKey = String(String(sanitized).prefix(128))

  do {
    try fileManager.createDirectory(
      atPath: directory,
      withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700]
    )
    try? fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory)

    let filePath = directory + "/" + sessionKey + ".json"
    let tempPath = directory + "/." + UUID().uuidString + ".tmp"
    let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    guard fileManager.createFile(
      atPath: tempPath,
      contents: data,
      attributes: [.posixPermissions: 0o600]
    ) else {
      throw NSError(domain: "usager-statusline", code: 1)
    }
    try? fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tempPath)
    if fileManager.fileExists(atPath: filePath) {
      _ = try fileManager.replaceItemAt(
        URL(fileURLWithPath: filePath),
        withItemAt: URL(fileURLWithPath: tempPath)
      )
    } else {
      try fileManager.moveItem(atPath: tempPath, toPath: filePath)
    }
  } catch {
    // 로컬 캐시 기록 실패는 status line 출력을 막지 않는다.
  }
}

// 기존 사용자 statusLine이 연결돼 있으면 같은 입력으로 실행해 출력을 그대로 유지한다.
if let command = delegateCommand(configDir: configDir, homeDirectory: homeDirectory),
   let output = runDelegate(command, input: inputData),
   !output.isEmpty {
  FileHandle.standardOutput.write(output)
  exit(0)
}

guard let object else {
  exit(0)
}

var parts: [String] = []
if let model = object["model"] as? [String: Any],
   let displayName = model["display_name"] as? String,
   !displayName.isEmpty {
  parts.append(displayName)
}
if let context = object["context_window"] as? [String: Any] {
  if let percent = numberValue(context["used_percentage"]) {
    parts.append("ctx \(Int(percent.rounded()))%")
  } else if let used = numberValue(context["total_input_tokens"]),
            let size = numberValue(context["context_window_size"]),
            size > 0 {
    parts.append("ctx \(Int((used / size * 100).rounded()))%")
  }
}
if let costObject = object["cost"] as? [String: Any],
   let cost = numberValue(costObject["total_cost_usd"]) {
  parts.append(cost < 1 ? String(format: "$%.4f", cost) : String(format: "$%.2f", cost))
}

if !parts.isEmpty {
  print(parts.joined(separator: " · "))
}
