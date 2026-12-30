import Foundation

protocol SwitchService: AnyObject {
    func snapshot() async -> SwitchSnapshot
    @discardableResult
    func set(_ on: Bool) async throws -> SwitchSnapshot
}
