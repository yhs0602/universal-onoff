import Foundation
import UVCSettingsBridge

@MainActor
protocol UniversalControlSettingsAccess {
    func readEnabled() throws -> Bool
    func writeEnabled(_ enabled: Bool) throws
}

struct SettingsFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

@MainActor
struct UniversalControlSettings: UniversalControlSettingsAccess {
    private func checked(_ result: Int32) throws -> Bool {
        guard result >= 0 else {
            let detail = String(cString: UVCLastError())
            throw SettingsFailure(message: detail.isEmpty ? "설정 변경을 확인하지 못했습니다." : detail)
        }
        return result == 1
    }
    func readEnabled() throws -> Bool { try checked(UVCReadEnabled()) }
    func writeEnabled(_ enabled: Bool) throws { _ = try checked(UVCWriteEnabled(enabled)) }
}
