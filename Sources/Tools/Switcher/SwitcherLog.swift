import Foundation
import os

enum SwitcherLog {
    static let app = Logger(subsystem: "com.bhs.btool", category: "app")
    static let hotkey = Logger(subsystem: "com.bhs.btool", category: "hotkey")
    static let windows = Logger(subsystem: "com.bhs.btool", category: "windows")
    static let capture = Logger(subsystem: "com.bhs.btool", category: "capture")
    static let overlay = Logger(subsystem: "com.bhs.btool", category: "overlay")
    static let permissions = Logger(subsystem: "com.bhs.btool", category: "permissions")
}
