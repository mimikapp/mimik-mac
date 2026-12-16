//
//  ReplcatPlatformType.swift
//  Replcat
//
//  Created by Fayaz Mohammad on 19/11/25.
//
import AppKit

struct ReplcatPlatformType: Hashable {
  let id: String
  let name: String
  let icon: String
  
  var getImage: NSImage? {
    return NSImage(named: icon)
  }
}
