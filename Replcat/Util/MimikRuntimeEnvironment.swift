//
//  ReplcatRuntimeEnvironment.swift
//  Replcat
//

import Darwin
import Foundation

enum ReplcatRuntimeEnvironment {
  /// Xcode / lldb stops don't run a clean quit — skip noisy crash prompts while attached.
  static var shouldSuppressAutomaticCrashPrompts: Bool {
    #if DEBUG
    return true
    #else
    return isDebuggerAttached()
    #endif
  }

  static func isDebuggerAttached() -> Bool {
    var info = kinfo_proc()
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
    var size = MemoryLayout<kinfo_proc>.stride
    let result = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
    guard result == 0 else { return false }
    return (info.kp_proc.p_flag & P_TRACED) != 0
  }
}