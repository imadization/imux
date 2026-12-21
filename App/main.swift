// imux starts here, so it can check that no other copy is running before the app loads the
// time log. Two copies with one bundle id share that log and would overwrite each other's
// time. See SingleCopy.

/// Held for as long as imux runs; macOS lets go of them when imux quits or crashes.
let instanceLocks = SingleCopy.claimOrExit()

ImuxApp.main()
