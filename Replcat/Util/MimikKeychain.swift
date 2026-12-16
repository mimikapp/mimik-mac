//
//  ReplcatKeychain.swift
//  Replcat
//

import Foundation
import Security

enum ReplcatKeychain {
  private static let service = "Replcat.translationAI"

  private static func baseQuery(account: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
    ]
  }

  @discardableResult
  static func set(_ value: String, account: String) -> Bool {
    deleteItem(account: account)

    guard !value.isEmpty else { return true }

    var addQuery = baseQuery(account: account)
    addQuery[kSecValueData as String] = Data(value.utf8)
    addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly

    let status = SecItemAdd(addQuery as CFDictionary, nil)
    switch status {
    case errSecSuccess:
      return true
    case errSecDuplicateItem:
      return updateItem(account: account, value: value)
    default:
      return false
    }
  }

  static func get(account: String) -> String? {
    var query = baseQuery(account: account)
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    guard status == errSecSuccess, let data = item as? Data else { return nil }
    return String(data: data, encoding: .utf8)
  }

  private static func deleteItem(account: String) {
    SecItemDelete(baseQuery(account: account) as CFDictionary)
    // Best-effort cleanup of older builds that used the data-protection keychain flag.
    var legacy = baseQuery(account: account)
    legacy[kSecUseDataProtectionKeychain as String] = true
    SecItemDelete(legacy as CFDictionary)
  }

  private static func updateItem(account: String, value: String) -> Bool {
    let query = baseQuery(account: account)
    let attributes: [String: Any] = [
      kSecValueData as String: Data(value.utf8),
      kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
    ]
    return SecItemUpdate(query as CFDictionary, attributes as CFDictionary) == errSecSuccess
  }
}